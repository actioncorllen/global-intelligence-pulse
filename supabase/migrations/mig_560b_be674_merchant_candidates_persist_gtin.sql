-- BE674 §1 (cont.): fn_dataforseo_merchant_ingest_candidates persists a VALID-format manufacturer GTIN +
-- brand from the normalized merchant item into commerce_products.extended, backward-compatible (unchanged
-- when no GTIN present). Full deployed body.
CREATE OR REPLACE FUNCTION public.fn_dataforseo_merchant_ingest_candidates(p_user_id uuid, p_market text, p_run_id uuid, p_candidate_limit integer, p_products jsonb, p_dry_run boolean DEFAULT false)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_loc int; v_ccy text; v_run uuid := p_run_id; v_member uuid;
  v_cap int := greatest(1, least(coalesce(p_candidate_limit,10), 25));
  v_promoted jsonb := '[]'::jsonb; v_skipped jsonb := '[]'::jsonb;
  v_scanned int := 0; v_qualified int := 0; v_promoted_n int := 0;
  v_new int := 0; v_branded int := 0; v_correlated int := 0; v_idempotent int := 0; v_signals int := 0;
  r record; v_name text; v_nid text; v_src text; v_gate jsonb; v_brand jsonb;
  v_family text; v_screen text; v_pid uuid; v_ing jsonb; v_existing uuid; v_fam_existing uuid;
  v_auto jsonb; v_price numeric; v_price_known boolean; v_cur text; v_pos int; v_seller text; v_img text; v_url text;
  v_dedup text; v_dispatch boolean; v_sig jsonb; v_gtin text; v_brand_name text;
BEGIN
  IF p_user_id IS NULL THEN RETURN jsonb_build_object('status','FAILED','reason','missing_user'); END IF;
  SELECT dataforseo_location_code, default_currency INTO v_loc, v_ccy
    FROM public.ecommerce_market_universe WHERE country_code=v_mkt AND coalesce(ecommerce_eligible,true);
  IF v_loc IS NULL THEN RETURN jsonb_build_object('status','UNSUPPORTED_MARKET','provider','DATAFORSEO_MERCHANT','market',v_mkt,
    'note','market not ecommerce-eligible or has no DataForSEO location code; no substitution, no contamination'); END IF;
  IF jsonb_typeof(p_products) IS DISTINCT FROM 'array' THEN
    RETURN jsonb_build_object('status','PROVIDER_UNAVAILABLE','market',v_mkt,'note','no merchant listing array supplied by adapter'); END IF;
  IF jsonb_array_length(p_products) = 0 THEN RETURN jsonb_build_object('status','SUCCESS_ZERO_CANDIDATES','market',v_mkt,'scanned',0,'promoted_count',0); END IF;
  IF v_run IS NULL AND NOT p_dry_run THEN
    SELECT id INTO v_member FROM public.member WHERE auth_user_id=p_user_id LIMIT 1;
    IF v_member IS NULL THEN RETURN jsonb_build_object('status','FAILED','reason','no_member'); END IF;
    v_run := gen_random_uuid();
    INSERT INTO public.discovery_runs (id, user_id, member_id, run_status, entry_mode, contract_version, raw_contract, created_at, completed_at)
    VALUES (v_run, p_user_id, v_member, 'completed', 'no_store_yet', 1,
      jsonb_build_object('discovery_source','dataforseo_merchant','lane','COMMERCE','provider','DATAFORSEO_MERCHANT','market',v_mkt,
        'capability','MERCHANT_LISTING_CANDIDATE_DISCOVERY','location_code',v_loc,'contract','dataforseo_merchant_discovery_v1'), now(), now());
  END IF;
  FOR r IN SELECT e FROM jsonb_array_elements(p_products) e LOOP
    EXIT WHEN v_promoted_n >= v_cap; v_scanned := v_scanned + 1;
    BEGIN
      v_name := btrim(coalesce(r.e->>'title', r.e->>'product_name',''));
      v_nid  := nullif(btrim(coalesce(r.e->>'product_id', r.e->>'data_asin', r.e->>'asin','')),'');
      v_src  := lower(nullif(btrim(coalesce(r.e->>'source','')),''));
      IF v_name='' OR v_nid IS NULL THEN v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('product_id',v_nid,'reason','missing_name_or_native_id')); CONTINUE; END IF;
      v_gate := public.fn_is_product_native_entity(v_name);
      IF (v_gate->>'verdict') <> 'ACCEPT' THEN v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('product_id',v_nid,'product_name',v_name,'reason','not_product_entity')); CONTINUE; END IF;
      v_qualified := v_qualified + 1;
      v_family := public.fn_product_family_key(v_name);
      v_brand := public.fn_is_branded_or_ip_sensitive(v_name); v_screen := v_brand->>'screening_state'; v_dispatch := NOT (v_brand->>'flagged')::boolean;
      v_price := CASE WHEN (r.e->>'price') ~ '^-?[0-9]+(\.[0-9]+)?$' THEN (r.e->>'price')::numeric
        WHEN (r.e->'price'->>'value') ~ '^-?[0-9]+(\.[0-9]+)?$' THEN (r.e->'price'->>'value')::numeric
        WHEN (r.e->>'price_value') ~ '^-?[0-9]+(\.[0-9]+)?$' THEN (r.e->>'price_value')::numeric ELSE NULL END;
      v_price_known := v_price IS NOT NULL;
      v_cur := upper(nullif(btrim(coalesce(r.e->>'currency', r.e->'price'->>'currency','')),''));
      v_pos := CASE WHEN (r.e->>'position') ~ '^[0-9]+$' THEN (r.e->>'position')::int END;
      v_seller := nullif(btrim(coalesce(r.e->>'seller', r.e->>'seller_name','')),'');
      v_img := nullif(btrim(coalesce(r.e->>'image_url', r.e->'image'->>'imageUrl', r.e->>'image','')),'');
      v_url := nullif(btrim(coalesce(r.e->>'product_url', r.e->>'url','')),'');
      v_gtin := nullif(btrim(r.e->>'gtin'),''); IF v_gtin IS NOT NULL AND v_gtin !~ '^[0-9]{8,14}$' THEN v_gtin := NULL; END IF;
      v_brand_name := nullif(btrim(r.e->>'brand'),'');
      IF p_dry_run THEN
        v_promoted := v_promoted || jsonb_build_array(jsonb_build_object('product_id',v_nid,'product_name',v_name,
          'merchant_source',v_src,'observed_price',v_price,'price_known',v_price_known,'currency',coalesce(v_cur,v_ccy),
          'listing_position',v_pos,'screening_state',v_screen,'product_family_key',v_family,
          'manufacturer_gtin', v_gtin, 'brand', v_brand_name, 'auto_dispatch_eligible',v_dispatch,'dry_run',true));
        v_promoted_n := v_promoted_n + 1; CONTINUE;
      END IF;
      SELECT id INTO v_existing FROM public.commerce_products WHERE user_id=p_user_id AND extended->>'dataforseo_merchant_product_id'=v_nid ORDER BY created_at LIMIT 1;
      SELECT id INTO v_fam_existing FROM public.commerce_products WHERE user_id=p_user_id AND extended->>'product_family_key'=v_family AND extended->>'market'=v_mkt AND (v_existing IS NULL) ORDER BY created_at LIMIT 1;
      IF v_existing IS NOT NULL THEN v_pid := v_existing; v_dedup := 'idempotent_existing'; v_idempotent := v_idempotent + 1;
      ELSIF v_fam_existing IS NOT NULL THEN v_pid := v_fam_existing; v_dedup := 'correlated_existing'; v_correlated := v_correlated + 1;
        UPDATE public.commerce_products SET extended = coalesce(extended,'{}'::jsonb) || jsonb_build_object('dataforseo_merchant_correlated_ids',
               coalesce(extended->'dataforseo_merchant_correlated_ids','[]'::jsonb) || jsonb_build_array(v_nid)) WHERE id=v_pid;
      ELSE
        v_ing := public.ingest_commerce_product(p_user_id, v_run,
          jsonb_build_object('title',v_name,'product_type','merchant_listing_product','category',coalesce(v_src,'merchant_listing'),
            'source_store','dataforseo_merchant','provenance','PLATFORM_REPORTED','is_physical_sellable','true',
            'candidate_acquisition_method','dataforseo_merchant_listing','source_family','merchant_listing','market',v_mkt),'INFERRED','candidate');
        v_pid := nullif(v_ing->>'product_id','')::uuid;
        IF v_pid IS NULL THEN v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('product_id',v_nid,'reason','promotion_'||coalesce(v_ing->>'status','failed'))); CONTINUE; END IF;
        UPDATE public.commerce_products
          SET identity_basis = CASE WHEN v_gtin IS NOT NULL THEN 'shared_identifier' ELSE 'platform_id' END,
              observed_price=coalesce(observed_price, v_price), price_currency=coalesce(price_currency, v_cur, v_ccy), product_url=coalesce(product_url, v_url),
              extended = coalesce(extended,'{}'::jsonb) || jsonb_build_object(
                'dataforseo_merchant_product_id', v_nid, 'product_family_key', v_family, 'market', v_mkt,
                'merchant_source', v_src, 'merchant_seller_name', v_seller, 'listing_position', v_pos,
                'observed_price_known', v_price_known, 'provider_product_native','DATAFORSEO_MERCHANT',
                'native_identity_kind', CASE WHEN v_src='amazon' THEN 'amazon_asin' WHEN v_src='google_shopping' THEN 'google_product_id' ELSE 'merchant_product_id' END,
                'screening_state', v_screen)
                || CASE WHEN v_gtin IS NOT NULL THEN jsonb_build_object('gtin', v_gtin, 'manufacturer_gtin', v_gtin, 'gtin_source','DATAFORSEO_MERCHANT', 'gtin_authority','EXTERNAL_RETAIL_REPORTED', 'gtin_observed_at', now()) ELSE '{}'::jsonb END
                || CASE WHEN v_brand_name IS NOT NULL THEN jsonb_build_object('brand', v_brand_name) ELSE '{}'::jsonb END
          WHERE id=v_pid;
        IF EXISTS (SELECT 1 FROM public.monday_opportunity_registry WHERE tenant_id=p_user_id AND product_id=v_pid) THEN
          UPDATE public.monday_opportunity_registry SET active=true,
            markets = CASE WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(markets) m WHERE m->>'country'=v_mkt) THEN markets ELSE markets || jsonb_build_array(jsonb_build_object('country',v_mkt,'price_query',v_name)) END
            WHERE tenant_id=p_user_id AND product_id=v_pid;
        ELSE INSERT INTO public.monday_opportunity_registry (id, tenant_id, product_id, markets, active, created_at)
          VALUES (gen_random_uuid(), p_user_id, v_pid, jsonb_build_array(jsonb_build_object('country',v_mkt,'price_query',v_name)), true, now()); END IF;
        IF v_dispatch THEN v_dedup := 'new'; v_new := v_new + 1; ELSE v_dedup := 'new_branded_review'; v_branded := v_branded + 1; END IF;
      END IF;
      IF v_img IS NOT NULL THEN BEGIN PERFORM public.fn_persist_reference_image(p_user_id, v_pid, v_mkt, 'DATAFORSEO_MERCHANT', v_nid, v_img); EXCEPTION WHEN OTHERS THEN NULL; END; END IF;
      BEGIN v_sig := public.ingest_commerce_signal(p_user_id, v_pid, v_run, 'MARKETPLACE_ACTIVITY',
          jsonb_build_object('marketplace', coalesce(upper(v_src),'MERCHANT'), 'market', v_mkt, 'native_id', v_nid, 'title', v_name,
            'price', v_price, 'price_known', v_price_known, 'currency', coalesce(v_cur, v_ccy), 'listing_position', v_pos, 'activity_type','ACTIVE_LISTING',
            'claim_safety','active merchant listing presence only; a LISTING, NOT a verified distinct seller, NOT sales/demand/orders/revenue/conversion/winner'),
          jsonb_build_array(jsonb_build_object('native_id',v_nid,'product_url', v_url, 'merchant_source', v_src, 'seller_name_observed', v_seller, 'observed_at', now())),
          'PLATFORM_REPORTED', 0.5, now(), NULL, 'dataforseo_merchant:'||v_mkt||':'||v_nid||':marketplace_activity');
        v_signals := v_signals + 1; EXCEPTION WHEN OTHERS THEN NULL; END;
      IF v_dedup = 'new' THEN BEGIN v_auto := public.fn_auto_dispatch_candidate_research(p_user_id, v_pid, v_mkt); EXCEPTION WHEN OTHERS THEN v_auto := jsonb_build_object('status','auto_dispatch_error','error',left(SQLERRM,160)); END;
      ELSE v_auto := jsonb_build_object('status','held_'||v_dedup); END IF;
      v_promoted_n := v_promoted_n + 1;
      v_promoted := v_promoted || jsonb_build_array(jsonb_build_object('dataforseo_merchant_product_id',v_nid,'product_name',v_name,'product_id',v_pid,'dedup_status',v_dedup,
        'merchant_source',v_src,'screening_state',v_screen,'observed_unit_price',v_price,'price_known',v_price_known,'currency',coalesce(v_cur,v_ccy),'listing_position',v_pos,
        'manufacturer_gtin', v_gtin, 'research_auto_dispatch', coalesce(v_auto->>'status','skipped'),'research_run_id', v_auto->>'run_id'));
    EXCEPTION WHEN OTHERS THEN v_skipped := v_skipped || jsonb_build_array(jsonb_build_object('product_id',v_nid,'reason','error:'||left(SQLERRM,140))); END;
  END LOOP;
  RETURN jsonb_build_object('status', CASE WHEN v_promoted_n>0 THEN 'SUCCESS_WITH_CANDIDATES' ELSE 'SUCCESS_ZERO_CANDIDATES' END,
    'provider','DATAFORSEO_MERCHANT','lane','COMMERCE','market',v_mkt,'run_id',v_run,
    'scanned',v_scanned,'qualified',v_qualified,'promoted_count',v_promoted_n,
    'new_dispatched',v_new,'branded_review',v_branded,'correlated',v_correlated,'idempotent',v_idempotent,'marketplace_signals',v_signals,
    'promoted',v_promoted,'skipped',v_skipped,'dry_run',p_dry_run,
    'note','DataForSEO Merchant listing -> product-native candidate. platform_id identity UNLESS a valid manufacturer GTIN is present (identity_basis=shared_identifier, extended.gtin set, authority EXTERNAL_RETAIL_REPORTED; certified exact only when a supplier independently carries the same GTIN). UNKNOWN != 0. Images REFERENCE_ONLY. Country-isolated. No paid provider call made by this function.',
    'contract','pulse_dataforseo_merchant_ingest_v2_gtin_preserving');
END; $function$;
