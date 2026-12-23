-- BE674.03 wiring: freight.calculate reachability may be satisfied by a stored CJ getAvailableLogistics
-- result (supplier_enrichment.logistics_available.<market> with >=1 method) in addition to the existing
-- shipping_country_codes lines. Consumes authentic CJ-confirmed reachability (BE674.01) WITHOUT writing the
-- shipping_country_codes column. Origin stays SERVER-FORCED to CN; everything else unchanged from mig_556.
CREATE OR REPLACE FUNCTION public.fn_cj_execute_dispatch(p_method text, p_user_id uuid, p_market text, p_pid text DEFAULT NULL::text, p_vid text DEFAULT NULL::text, p_external_url text DEFAULT NULL::text, p_source_id text DEFAULT NULL::text, p_extra jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_base text; v_key text; v_token text; v_req bigint; v_payload jsonb; v_claims text; v_sub text;
  v_m text := lower(btrim(coalesce(p_method,'')));
  v_allowed text[] := ARRAY['setting.get','product.query','stock.query_by_vid','sourcing.create','sourcing.query_list','product.list','freight.calculate','logistic.available_logistics'];
  v_end text; v_start text; v_qty_txt text; v_qty int; v_sup_pid text; v_ship jsonb; v_sku text; v_logi jsonb;
  v_b_keyword text; v_b_page text; v_b_size text; v_b_start text; v_b_end text; v_b_qty text;
BEGIN
  v_claims := current_setting('request.jwt.claims', true);
  IF v_claims IS NOT NULL AND btrim(v_claims) <> '' THEN
    v_sub := (v_claims::jsonb)->>'sub';
    IF v_sub IS NOT NULL AND v_sub <> p_user_id::text THEN RAISE EXCEPTION 'cj_dispatch_caller_subject_mismatch' USING ERRCODE='42501'; END IF;
  END IF;
  IF p_user_id IS NULL OR NOT public.fn_is_founder_uid(p_user_id) THEN RAISE EXCEPTION 'cj_dispatch_founder_only' USING ERRCODE='42501'; END IF;
  IF v_m <> ALL(v_allowed) THEN RAISE EXCEPTION 'cj_dispatch_method_not_allowed' USING ERRCODE='22023'; END IF;

  IF v_m = 'freight.calculate' THEN
    v_end := upper(btrim(coalesce(p_market,'')));
    IF v_end !~ '^[A-Z]{2}$' THEN RAISE EXCEPTION 'cj_freight_bad_destination_market' USING ERRCODE='22023'; END IF;
    IF coalesce(btrim(p_vid),'') = '' THEN RAISE EXCEPTION 'cj_freight_vid_required' USING ERRCODE='22023'; END IF;
    v_qty_txt := btrim(coalesce(p_extra->>'quantity','1'));
    IF v_qty_txt !~ '^[0-9]+$' THEN RAISE EXCEPTION 'cj_freight_bad_quantity' USING ERRCODE='22023'; END IF;
    v_qty := v_qty_txt::int;
    IF v_qty < 1 OR v_qty > 1000 THEN RAISE EXCEPTION 'cj_freight_bad_quantity_range' USING ERRCODE='22023'; END IF;
    SELECT csp.source_product_id, coalesce(csp.shipping_country_codes,'[]'::jsonb),
           csp.supplier_enrichment->'logistics_available'->v_end
      INTO v_sup_pid, v_ship, v_logi
      FROM public.commerce_supplier_products csp
     WHERE csp.source = 'cjdropshipping'
       AND ( (p_source_id IS NOT NULL AND btrim(p_source_id) <> '' AND csp.source_product_id = p_source_id)
             OR (p_pid IS NOT NULL AND btrim(p_pid) <> '' AND csp.source_product_id = p_pid) )
       AND EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(csp.supplier_enrichment->'variant_catalog','[]'::jsonb)) ve WHERE ve->>'vid' = p_vid)
     ORDER BY csp.last_seen_at DESC NULLS LAST LIMIT 1;
    IF v_sup_pid IS NULL THEN RAISE EXCEPTION 'cj_freight_no_verified_supplier_product_for_vid' USING ERRCODE='22023'; END IF;
    IF v_ship ? v_end THEN v_start := v_end;
    ELSIF v_ship ? ('CN_'||v_end) THEN v_start := 'CN';
    ELSIF v_logi IS NOT NULL AND coalesce((v_logi->>'method_count')::int,0) > 0 THEN v_start := 'CN';
    ELSE RAISE EXCEPTION 'cj_freight_no_verified_shipping_line_to_destination' USING ERRCODE='22023'; END IF;
    p_extra := jsonb_build_object('startCountryCode', v_start, 'endCountryCode', v_end,
      'products', jsonb_build_array(jsonb_build_object('quantity', v_qty, 'vid', p_vid)),
      'freight_origin_basis', CASE WHEN v_ship ? v_end OR v_ship ? ('CN_'||v_end) THEN 'stored_shipping_country_codes' ELSE 'cj_getavailablelogistics_confirmed_reachability' END,
      'freight_bound_source_product_id', v_sup_pid );
  ELSIF v_m = 'logistic.available_logistics' THEN
    v_end := upper(btrim(coalesce(p_market,'')));
    IF v_end !~ '^[A-Z]{2}$' THEN RAISE EXCEPTION 'cj_logistics_bad_destination_market' USING ERRCODE='22023'; END IF;
    IF coalesce(btrim(p_vid),'') = '' THEN RAISE EXCEPTION 'cj_logistics_vid_required' USING ERRCODE='22023'; END IF;
    SELECT csp.source_product_id, ve->>'sku' INTO v_sup_pid, v_sku
      FROM public.commerce_supplier_products csp
      CROSS JOIN LATERAL jsonb_array_elements(coalesce(csp.supplier_enrichment->'variant_catalog','[]'::jsonb)) ve
     WHERE csp.source = 'cjdropshipping'
       AND ( (p_source_id IS NOT NULL AND btrim(p_source_id) <> '' AND csp.source_product_id = p_source_id)
             OR (p_pid IS NOT NULL AND btrim(p_pid) <> '' AND csp.source_product_id = p_pid) )
       AND ve->>'vid' = p_vid
     ORDER BY csp.last_seen_at DESC NULLS LAST LIMIT 1;
    IF v_sup_pid IS NULL OR coalesce(btrim(v_sku),'') = '' THEN RAISE EXCEPTION 'cj_logistics_no_verified_variant_sku_for_vid' USING ERRCODE='22023'; END IF;
    v_start := 'CN';
    p_extra := jsonb_build_object('sku', v_sku, 'startCountryCode', v_start, 'destCountryCode', v_end, 'endCountryCode', v_end,
      'products', jsonb_build_array(jsonb_build_object('quantity', 1, 'vid', p_vid)),
      'logistics_discovery_basis', 'getAvailableLogistics_reachability', 'logistics_bound_source_product_id', v_sup_pid );
  END IF;

  SELECT url, secret INTO v_base, v_key FROM public.server_integration_config WHERE key='edge_gateway';
  IF coalesce(btrim(v_base),'')='' OR coalesce(btrim(v_key),'')='' THEN RAISE EXCEPTION 'edge_gateway_unconfigured' USING ERRCODE='22023'; END IF;

  v_b_keyword := coalesce(p_extra->>'keyWord', p_extra->>'productNameEn');
  v_b_page    := coalesce(p_extra->>'page',    p_extra->>'pageNum');
  v_b_size    := coalesce(p_extra->>'size',    p_extra->>'pageSize');
  v_b_start   := p_extra->>'startCountryCode';
  v_b_end     := p_extra->>'endCountryCode';
  v_b_qty     := CASE WHEN v_m IN ('freight.calculate','logistic.available_logistics') THEN (p_extra->'products'->0->>'quantity') ELSE p_extra->>'quantity' END;

  v_token := replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
  INSERT INTO public.kalodata_invoke_nonce(token, user_id, market, method, bound_pid, bound_vid, bound_external_url, bound_source_id,
      bound_keyword, bound_page, bound_size, bound_start_country, bound_end_country, bound_quantity)
    VALUES (v_token, p_user_id, upper(btrim(coalesce(p_market,''))), v_m, p_pid, p_vid, p_external_url, p_source_id,
      v_b_keyword, v_b_page, v_b_size, v_b_start, v_b_end, v_b_qty);
  v_payload := jsonb_strip_nulls(coalesce(p_extra,'{}'::jsonb) || jsonb_build_object('method', v_m, 'market', upper(btrim(coalesce(p_market,''))),
      'pid', p_pid, 'vid', p_vid, 'external_url', p_external_url, 'source_id', p_source_id));
  SELECT net.http_post(url := rtrim(v_base,'/')||'/functions/v1/cj-execute', body := v_payload,
      headers := jsonb_build_object('Content-Type','application/json','apikey',v_key,'Authorization','Bearer '||v_key,'x-pulse-nonce',v_token),
      timeout_milliseconds := 60000) INTO v_req;
  RETURN jsonb_build_object('ok',true,'net_request_id',v_req,'method',v_m,'market',upper(btrim(coalesce(p_market,''))),'contract','pulse_cj_execute_dispatch_v7_freight_consumes_logistics');
END; $function$;
