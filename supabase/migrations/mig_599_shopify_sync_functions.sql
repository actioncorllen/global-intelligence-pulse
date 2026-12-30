-- mig_599 (APPLIED 2026-12-30, P1 Shopify sync): synchronization backend over mig_598 schema. Founder+owner gated;
-- reuses existing merchant connections; enforces the canonical PAL storefront_display gate on media (authorized-only,
-- fail-closed); dedup via the product_map unique key; idempotency via the sync_log unique key; retry/recovery via
-- attempt+log history; connection revocation stales maps + disconnects; tenant/merchant isolation throughout. NO live
-- OAuth/network: live path records a rights-enforced contract and returns PENDING_LIVE_CALL; a mock-response path
-- exercises the full apply flow for testing.
-- NOTE: fn_shopify_build_sync_payload below carries the mig_601 correction (uses.storefront_display is an object;
-- read ->'storefront_display'->>'allowed'), i.e. the deployed canonical form.
CREATE OR REPLACE FUNCTION public.fn_shopify_build_sync_payload(p_page_id uuid, p_connection_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE
  v_me uuid := auth.uid(); p record; c record;
  v_auth jsonb; v_auth_count int; v_variants jsonb; v_variant_count int;
  v_product jsonb; v_payload jsonb; v_price numeric; v_currency text;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','FORBIDDEN_FOUNDER_ONLY'); END IF;
  SELECT * INTO p FROM public.commerce_product_pages WHERE id=p_page_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','PAGE_NOT_FOUND'); END IF;
  IF p.user_id IS NOT NULL AND p.user_id <> v_me THEN RETURN jsonb_build_object('status','DENIED_CROSS_TENANT'); END IF;
  SELECT * INTO c FROM public.commerce_store_connections WHERE id=p_connection_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','CONNECTION_NOT_FOUND'); END IF;
  IF c.user_id <> v_me THEN RETURN jsonb_build_object('status','DENIED_CROSS_TENANT'); END IF;
  IF upper(coalesce(c.provider,'')) <> 'SHOPIFY' THEN RETURN jsonb_build_object('status','NOT_SHOPIFY_CONNECTION','provider',c.provider); END IF;

  SELECT coalesce(jsonb_agg(g->>'source_url') FILTER (WHERE (public.fn_asset_use_eligibility(
             p.product_id, p.country_code, g->>'rights_state',
             coalesce(g->>'original_source', p.supplier_asset_refs->>'fulfilment_supplier','cjdropshipping'),
             p.supplier_asset_refs->>'supplier_product_id',
             g->>'source_url', coalesce(g->'provenance','{}'::jsonb))->'uses'->'storefront_display'->>'allowed')='true'), '[]'::jsonb)
    INTO v_auth
  FROM jsonb_array_elements(coalesce(p.page_model->'assets_runtime'->'gallery','[]'::jsonb)) g;
  v_auth_count := jsonb_array_length(v_auth);

  v_price := coalesce(p.selling_price, nullif(p.page_model->>'selling_price','')::numeric);
  v_currency := coalesce(p.display_currency, p.page_model->>'display_currency', 'USD');

  SELECT coalesce(jsonb_agg(jsonb_build_object(
            'sku', coalesce(cv.variant_sku, cv.variant_id),
            'option_values', cv.variant_attributes,
            'price', v_price::text, 'currency', v_currency,
            'inventory_state', coalesce(cv.stock_evidence->>'state','UNKNOWN'),
            'rights_state', cv.rights_state)), '[]'::jsonb), count(*)
    INTO v_variants, v_variant_count
  FROM public.commerce_product_variants cv
  WHERE cv.product_id = p.product_id AND cv.tenant_id = v_me AND coalesce(cv.is_selected,false)=true;
  IF v_variant_count = 0 THEN
    v_variants := jsonb_build_array(jsonb_build_object('sku', coalesce(p.supplier_asset_refs->>'supplier_product_id','DEFAULT'),
       'option_values', jsonb_build_object('Title','Default'), 'price', v_price::text, 'currency', v_currency,
       'inventory_state','UNKNOWN','rights_state','SUPPLIER_PROVIDED'));
    v_variant_count := 1;
  END IF;

  v_product := jsonb_build_object(
    'title', coalesce(p.page_model->>'product_title','Untitled'),
    'body_html', coalesce(p.page_model->'hero'->>'subheadline', p.page_model->>'short_description',''),
    'vendor', coalesce(p.page_model->>'brand','Strateloq'),
    'product_type', coalesce(p.page_model->>'category','General'),
    'tags', coalesce(p.page_model->'seo'->'keywords','[]'::jsonb),
    'status','draft', 'price', v_price::text, 'currency', v_currency,
    'images', v_auth, 'variants', v_variants);
  v_payload := jsonb_build_object('product', v_product, 'market', p.country_code, 'destination','SHOPIFY');

  RETURN jsonb_build_object('status', CASE WHEN v_auth_count=0 THEN 'BLOCKED_NO_AUTHORIZED_MEDIA' ELSE 'ok' END,
    'payload', v_payload, 'authorized_image_count', v_auth_count, 'variant_count', v_variant_count,
    'media_rights_enforced', true, 'content_hash', md5(v_payload::text));
END; $fn$;

CREATE OR REPLACE FUNCTION public.fn_shopify_sync_apply(
  p_page_id uuid, p_connection_id uuid, p_operation text, p_idempotency_key text, p_mock_response jsonb DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE
  v_me uuid := auth.uid(); p record; c record; v_build jsonb; v_map record; v_prior record;
  v_op text := upper(coalesce(p_operation,'FULL')); v_gid text; v_log_id uuid; v_map_id uuid;
  v_hash text; v_auth_count int;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','FORBIDDEN_FOUNDER_ONLY'); END IF;
  IF p_idempotency_key IS NULL OR length(p_idempotency_key) < 6 THEN RETURN jsonb_build_object('status','INVALID_IDEMPOTENCY_KEY'); END IF;
  IF v_op NOT IN ('FULL','INVENTORY','PRICE','PUBLISH','UNPUBLISH') THEN RETURN jsonb_build_object('status','INVALID_OPERATION'); END IF;
  SELECT * INTO p FROM public.commerce_product_pages WHERE id=p_page_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','PAGE_NOT_FOUND'); END IF;
  IF p.user_id IS NOT NULL AND p.user_id <> v_me THEN RETURN jsonb_build_object('status','DENIED_CROSS_TENANT'); END IF;
  SELECT * INTO c FROM public.commerce_store_connections WHERE id=p_connection_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','CONNECTION_NOT_FOUND'); END IF;
  IF c.user_id <> v_me THEN RETURN jsonb_build_object('status','DENIED_CROSS_TENANT'); END IF;

  SELECT * INTO v_prior FROM public.commerce_shopify_sync_log WHERE connection_id=p_connection_id AND idempotency_key=p_idempotency_key;
  IF FOUND THEN RETURN jsonb_build_object('status','SKIPPED_IDEMPOTENT','prior_status',v_prior.status,'log_id',v_prior.id,'operation',v_prior.operation); END IF;

  v_build := public.fn_shopify_build_sync_payload(p_page_id, p_connection_id);
  IF v_build->>'status' = 'FORBIDDEN_FOUNDER_ONLY' OR v_build->>'status' = 'DENIED_CROSS_TENANT' OR v_build->>'status' LIKE '%NOT_FOUND' OR v_build->>'status'='NOT_SHOPIFY_CONNECTION' THEN
    RETURN v_build; END IF;
  v_hash := v_build->>'content_hash';
  v_auth_count := coalesce((v_build->>'authorized_image_count')::int,0);

  IF v_op IN ('FULL','PUBLISH') AND v_auth_count = 0 THEN
    INSERT INTO public.commerce_shopify_sync_log(tenant_id,connection_id,product_page_id,idempotency_key,operation,status,attempt,request_fingerprint,error_detail)
      VALUES (v_me,p_connection_id,p_page_id,p_idempotency_key,v_op,'FAILED',1,v_hash,'BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED') RETURNING id INTO v_log_id;
    RETURN jsonb_build_object('status','BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED','log_id',v_log_id,'authorized_image_count',0); END IF;

  SELECT * INTO v_map FROM public.commerce_shopify_product_map WHERE connection_id=p_connection_id AND product_page_id=p_page_id;

  IF p_mock_response IS NULL THEN
    INSERT INTO public.commerce_shopify_sync_log(tenant_id,connection_id,product_page_id,idempotency_key,operation,status,attempt,request_fingerprint,response_summary)
      VALUES (v_me,p_connection_id,p_page_id,p_idempotency_key,v_op,'PENDING_LIVE',1,v_hash, jsonb_build_object('note','live Shopify call not executed in backend; OAuth-bound')) RETURNING id INTO v_log_id;
    RETURN jsonb_build_object('status','PENDING_LIVE_CALL','log_id',v_log_id,'payload',v_build->'payload','content_hash',v_hash,
      'note','Backend prepared the rights-enforced sync contract; executing it against Shopify requires the live OAuth connection and the connected merchant transport.'); END IF;

  v_gid := coalesce(p_mock_response->>'shopify_product_gid', v_map.shopify_product_gid, 'gid://shopify/Product/MOCK');
  IF v_map.id IS NULL THEN
    INSERT INTO public.commerce_shopify_product_map(tenant_id,connection_id,product_page_id,product_id,shopify_product_gid,variant_map,authorized_image_count,content_hash,sync_state,last_synced_at)
      VALUES (v_me,p_connection_id,p_page_id,p.product_id,v_gid, v_build->'payload'->'product'->'variants', v_auth_count, v_hash, CASE WHEN v_op='UNPUBLISH' THEN 'UNPUBLISHED' ELSE 'SYNCED' END, now()) RETURNING id INTO v_map_id;
  ELSE
    UPDATE public.commerce_shopify_product_map SET shopify_product_gid=v_gid, variant_map=v_build->'payload'->'product'->'variants',
       authorized_image_count=v_auth_count, content_hash=v_hash, sync_state=CASE WHEN v_op='UNPUBLISH' THEN 'UNPUBLISHED' ELSE 'SYNCED' END,
       last_synced_at=now(), updated_at=now() WHERE id=v_map.id RETURNING id INTO v_map_id;
  END IF;
  INSERT INTO public.commerce_shopify_sync_log(tenant_id,connection_id,product_page_id,idempotency_key,operation,status,attempt,request_fingerprint,response_summary)
    VALUES (v_me,p_connection_id,p_page_id,p_idempotency_key,v_op,'APPLIED',1,v_hash, jsonb_build_object('shopify_product_gid',v_gid,'mock',true)) RETURNING id INTO v_log_id;
  UPDATE public.commerce_store_connections SET last_sync_at=now() WHERE id=p_connection_id;
  RETURN jsonb_build_object('status','APPLIED','map_id',v_map_id,'shopify_product_gid',v_gid,'operation',v_op,'content_hash',v_hash,'log_id',v_log_id,'authorized_image_count',v_auth_count);
END; $fn$;

CREATE OR REPLACE FUNCTION public.fn_shopify_revoke_connection(p_connection_id uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_me uuid := auth.uid(); c record; v_staled int;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','FORBIDDEN_FOUNDER_ONLY'); END IF;
  SELECT * INTO c FROM public.commerce_store_connections WHERE id=p_connection_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','CONNECTION_NOT_FOUND'); END IF;
  IF c.user_id <> v_me THEN RETURN jsonb_build_object('status','DENIED_CROSS_TENANT'); END IF;
  UPDATE public.commerce_shopify_product_map SET sync_state='STALE_REVOKED', updated_at=now() WHERE connection_id=p_connection_id;
  GET DIAGNOSTICS v_staled = ROW_COUNT;
  UPDATE public.commerce_store_connections SET connection_state='DISCONNECTED', error_detail='revoked_by_owner', updated_at=now() WHERE id=p_connection_id;
  INSERT INTO public.commerce_shopify_sync_log(tenant_id,connection_id,idempotency_key,operation,status,response_summary)
    VALUES (v_me,p_connection_id,'revoke-'||left(replace(gen_random_uuid()::text,'-',''),10),'REVOKE','APPLIED', jsonb_build_object('staled_maps',v_staled));
  RETURN jsonb_build_object('status','REVOKED','staled_maps',v_staled,'connection_state','DISCONNECTED');
END; $fn$;

CREATE OR REPLACE FUNCTION public.fn_shopify_sync_status(p_connection_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_me uuid := auth.uid(); c record;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','FORBIDDEN_FOUNDER_ONLY'); END IF;
  SELECT * INTO c FROM public.commerce_store_connections WHERE id=p_connection_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','CONNECTION_NOT_FOUND'); END IF;
  IF c.user_id <> v_me THEN RETURN jsonb_build_object('status','DENIED_CROSS_TENANT'); END IF;
  RETURN jsonb_build_object('status','ok','connection_state',c.connection_state,
    'maps',(SELECT coalesce(jsonb_agg(jsonb_build_object('page_id',product_page_id,'gid',shopify_product_gid,'sync_state',sync_state,'authorized_image_count',authorized_image_count,'last_synced_at',last_synced_at)),'[]'::jsonb) FROM public.commerce_shopify_product_map WHERE connection_id=p_connection_id),
    'recent_log',(SELECT coalesce(jsonb_agg(jsonb_build_object('op',operation,'status',status,'at',created_at)),'[]'::jsonb) FROM (SELECT * FROM public.commerce_shopify_sync_log WHERE connection_id=p_connection_id ORDER BY created_at DESC LIMIT 20) z));
END; $fn$;

REVOKE ALL ON FUNCTION public.fn_shopify_build_sync_payload(uuid,uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.fn_shopify_sync_apply(uuid,uuid,text,text,jsonb) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.fn_shopify_revoke_connection(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.fn_shopify_sync_status(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_shopify_build_sync_payload(uuid,uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_shopify_sync_apply(uuid,uuid,text,text,jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_shopify_revoke_connection(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_shopify_sync_status(uuid) TO authenticated;
