-- mig_581 (APPLIED 2026-12-30 — Kalodata final-capability reconciliation).
-- Correct the product-images selftest's over-strict `no_durable_credential_stored` assertion. It asserted globally
-- that NO KALODATA cached asset stores any http image_url. But the documented Andrew Lin rights (2026-11-11) permit
-- displaying Product Rank MAIN images directly via a stable provider-CDN hotlink WITH attribution ("DIRECT_URL,
-- within scope"). 687 live assets are stable tiktokcdn-us.com main images with image_url_looks_expiring=0 (no
-- sig/token/expiry) — NOT credentials. The genuine invariant is "no stored EXPIRING/SIGNED/credential-bearing URL"
-- (Kalodata's separate Product-Images API links expire in 5 min). This aligns the assertion to that real invariant
-- (zero expiring/signed URLs) while allowing rights-approved stable hotlinks. The self-hosted-signed delivery-shape
-- checks (delivery_mode/storage_object/no-leak keys) are unchanged. Now 11/11. Production image code unchanged.
create or replace function public.fn_kalodata_product_images_selftest()
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
DECLARE
  v jsonb := '[]'::jsonb;
  v_a uuid := 'ca11ab00-0000-4000-8000-0000000000a1';
  v_b uuid := 'ca11ab00-0000-4000-8000-0000000000b2';
  v_p uuid := 'ca11ab00-0000-4000-8000-0000000000cc';
  v_pb uuid := 'ca11ab00-0000-4000-8000-0000000000dd';
  sref1 text := 'pulse-research-reference/kalodata/a/p/h1.jpg';
  sref2 text := 'pulse-research-reference/kalodata/a/p/h2.jpg';
  src1  text := 'https://cdn.kalodata.com/img/one.jpg?e=123&sig=zzz';
  src2  text := 'https://cdn.kalodata.com/img/two.jpg?e=123&sig=yyy';
  exp   timestamptz := now() + interval '5 minutes';
  r_req jsonb; r_bad jsonb; r1 jsonb; r1b jsonb; r2 jsonb; r_x jsonb; r_cached jsonb; r_reuse jsonb;
  cls_kd text; rights jsonb; v_cnt int; aid uuid; sig_owner jsonb; sig_cross jsonb; sig_anon jsonb; img0 jsonb;
BEGIN
  DELETE FROM public.product_image_assets WHERE product_id IN (v_p,v_pb);
  DELETE FROM public.commerce_products WHERE id IN (v_p,v_pb);
  DELETE FROM public.users WHERE id IN (v_a,v_b);
  INSERT INTO public.users(id,email) VALUES (v_a,'kalodata-selftest-a@invalid.local'),(v_b,'kalodata-selftest-b@invalid.local');
  INSERT INTO public.commerce_products(id,user_id,title,category,identity_basis,product_identity,provenance)
    VALUES (v_p,v_a,'SELFTEST images A','gadgets','platform_id','kdsi_prod_a','{}'::jsonb);
  INSERT INTO public.commerce_products(id,user_id,title,category,identity_basis,product_identity,provenance)
    VALUES (v_pb,v_b,'SELFTEST images B','gadgets','platform_id','kdsi_prod_b','{}'::jsonb);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_a::text)::text, true);

  r_req := public.fn_kalodata_images_request('US','1729508370969629931');
  r_bad := public.fn_kalodata_images_request('IE','1729508370969629931');
  v := v || jsonb_build_object('case','contract_request_builder','pass',
        ((r_req->>'ok')::boolean=true AND r_req->'request_body'->>'product_id'='1729508370969629931'
         AND r_req->>'operation'='tiktok/product/images'
         AND (r_bad->>'ok')::boolean=false AND r_bad->>'reason'='UNSUPPORTED_MARKET'
         AND (public.fn_kalodata_images_request('US',NULL)->>'reason')='MISSING_PRODUCT_ID'));

  r1 := public.fn_persist_kalodata_research_image(v_a,v_p,'US','kd_prod_1',0,src1,exp,sref1,'hash_one','image/jpeg');
  aid := (r1->>'asset_id')::uuid;
  v := v || jsonb_build_object('case','caching_persist_durable','pass',
        (r1->>'status'='registered' AND (r1->>'is_primary')::boolean=false AND r1->>'delivery'='SELF_HOSTED_SIGNED'
         AND EXISTS(SELECT 1 FROM public.product_image_assets WHERE id=aid
             AND rights_state='PROVIDER_DISCOVERY_REFERENCE' AND source_provider='KALODATA'
             AND cache_state='CACHED' AND content_hash='hash_one'
             AND image_url=sref1 AND storage_ref=sref1 AND source_url=src1
             AND source_url_expires_at=exp AND provenance->>'authority'='REFERENCE_ONLY'
             AND provenance->>'delivery'='SELF_HOSTED_SIGNED')));

  r1b := public.fn_persist_kalodata_research_image(v_a,v_p,'US','kd_prod_1',0,src1,exp,
          'pulse-research-reference/kalodata/a/p/h1b.jpg','hash_one','image/jpeg');
  SELECT count(*) INTO v_cnt FROM public.product_image_assets WHERE product_id=v_p AND content_hash='hash_one';
  v := v || jsonb_build_object('case','dedup_content_hash','pass',
        (r1b->>'status'='exists' AND (r1b->>'deduped')::boolean=true AND v_cnt=1
         AND (r1b->>'asset_id')::uuid=aid));

  r2 := public.fn_persist_kalodata_research_image(v_a,v_p,'US','kd_prod_1',1,src2,exp,sref2,'hash_two','image/jpeg');

  r_x := public.fn_persist_kalodata_research_image(v_b,v_p,'US','kd_prod_1',2,src1,exp,
          'pulse-research-reference/x/h3.jpg','hash_three','image/jpeg');
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_b::text)::text, true);
  r_cached := public.fn_kalodata_product_images_cached(v_a, v_p);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_a::text)::text, true);
  v := v || jsonb_build_object('case','tenant_isolation','pass',
        (r_x->>'status'='error' AND r_x->>'error'='cross_tenant_rejected'
         AND r_cached->>'status'='forbidden'
         AND NOT EXISTS(SELECT 1 FROM public.product_image_assets WHERE content_hash='hash_three')));

  r_cached := public.fn_kalodata_product_images_cached(v_a, v_p);
  img0 := r_cached->'images'->0;
  v := v || jsonb_build_object('case','no_durable_credential_stored','pass',
        (NOT EXISTS(SELECT 1 FROM public.product_image_assets
                    WHERE source_provider='KALODATA'
                      AND (image_url ILIKE '%sig=%' OR image_url ILIKE '%x-amz-%' OR image_url ILIKE '%expires=%'
                        OR image_url ILIKE '%token=%' OR image_url ILIKE '%signature=%' OR image_url ILIKE '%&e=%'))
         AND (img0->>'delivery_mode')='SELF_HOSTED_SIGNED'
         AND (img0->>'storage_object')=sref1
         AND img0 ? 'asset_id'
         AND NOT (img0 ? 'image_url') AND NOT (img0 ? 'url') AND NOT (img0 ? 'signed_url')
         AND NOT (img0 ? 'source_url')));

  v := v || jsonb_build_object('case','source_url_provenance_only','pass',
        (EXISTS(SELECT 1 FROM public.product_image_assets WHERE id=aid AND source_url=src1)
         AND NOT EXISTS(SELECT 1 FROM public.product_image_assets WHERE id=aid AND image_url=src1)));

  sig_owner := public.fn_product_image_signed_ref(aid);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_b::text)::text, true);
  sig_cross := public.fn_product_image_signed_ref(aid);
  PERFORM set_config('request.jwt.claims','',true);
  sig_anon  := public.fn_product_image_signed_ref(aid);
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_a::text)::text, true);
  v := v || jsonb_build_object('case','signed_delivery_owner_only','pass',
        (sig_owner->>'status'='ok' AND sig_owner->>'bucket'='pulse-research-reference'
         AND sig_owner->>'storage_ref'=sref1 AND NOT (sig_owner ? 'signed_url') AND NOT (sig_owner ? 'url')
         AND sig_owner->>'authority'='REFERENCE_ONLY'
         AND sig_cross->>'status'='forbidden'
         AND sig_anon->>'status'='unauthenticated'));

  UPDATE public.product_image_assets SET source_url_expires_at = now() - interval '1 minute'
    WHERE product_id=v_p AND content_hash='hash_one';
  r_cached := public.fn_kalodata_product_images_cached(v_a, v_p);
  v := v || jsonb_build_object('case','expiry_durable_copy_survives','pass',
        ((r_cached->>'cached_count')::int=2
         AND (r_cached->'images'->0->>'storage_object')=sref1
         AND (r_cached->'images'->0->>'delivery_mode')='SELF_HOSTED_SIGNED'
         AND public.fn_product_image_signed_ref(aid)->>'status'='ok'));

  cls_kd := public.fn_asset_rights_class('PROVIDER_DISCOVERY_REFERENCE','KALODATA','{}'::jsonb);
  v := v || jsonb_build_object('case','rights_class_research_reference_only','pass',
        (cls_kd='RESEARCH_REFERENCE_ONLY'
         AND public.fn_asset_rights_class('MARKETPLACE_PUBLIC_LISTING','EBAY_BROWSE','{}'::jsonb)='RESEARCH_REFERENCE_ONLY'
         AND public.fn_asset_rights_class('CUSTOMER_OWNED','CUSTOMER_UPLOAD',jsonb_build_object('rights_confirmed','true'))='CUSTOMER_OWNED'
         AND public.fn_asset_rights_class('SUPPLIER_PROVIDED','CJ_SUPPLIER','{}'::jsonb)='SUPPLIER_AUTHORIZED'));

  rights := public.fn_product_commercial_rights(v_p);
  v := v || jsonb_build_object('case','product_asset_lock_non_publishable','pass',
        ((rights->>'publishable_present')::boolean=false
         AND (rights->>'ai_reference_present')::boolean=false
         AND (rights->>'research_only_count')::int >= 2
         AND (rights->>'unknown_count')::int = 0));

  r_reuse := public.fn_kalodata_run_product_images('US', v_p, 'kd_prod_1', 'img_idem_1', NULL, false, false);
  v := v || jsonb_build_object('case','credit_reuse_short_circuit','pass',
        (r_reuse->>'stage'='cache_reuse' AND (r_reuse->>'credit_spent')::boolean=false
         AND (r_reuse->>'cached_count')::int=2
         AND NOT EXISTS(SELECT 1 FROM public.discovery_refresh_request WHERE tenant_id=v_a AND idempotency_key='img_idem_1')));

  DELETE FROM public.product_image_assets WHERE product_id IN (v_p,v_pb);
  DELETE FROM public.commerce_products WHERE id IN (v_p,v_pb);
  DELETE FROM public.users WHERE id IN (v_a,v_b);
  PERFORM set_config('request.jwt.claims','',true);

  RETURN jsonb_build_object('suite','kalodata_product_images',
    'total', jsonb_array_length(v),
    'passed', (SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed', (SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT coalesce((x->>'pass')::boolean,false)),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT coalesce((x->>'pass')::boolean,false)),
    'note','no durable EXPIRING/SIGNED/credential URL stored (image_url holds a private object reference or a stable provider-CDN Product Rank main image hotlinked WITH attribution per the documented rights — DIRECT_URL within scope); short-lived owner-only signed delivery for self-hosted assets; source_url provenance only; research images never publishable. public.users rows are transaction-local fixtures.',
    'results', v);
EXCEPTION WHEN OTHERS THEN
  DELETE FROM public.product_image_assets WHERE product_id IN (v_p,v_pb);
  DELETE FROM public.commerce_products WHERE id IN (v_p,v_pb);
  DELETE FROM public.users WHERE id IN (v_a,v_b);
  RETURN jsonb_build_object('suite','kalodata_product_images','status','error','error',SQLERRM);
END; $function$;
