-- mig_603 (APPLIED 2026-12-30, P1 multi-page store): fixture selftest for fn_public_store_render + fn_store_set_policies.
-- Verifies premium multi-page composition (homepage sections, collections grouped, navigation, SEO structured data,
-- responsive contract, safe checkout, premium design system), published+authorized-media-only inclusion, exclusion of
-- unauthorized/unpublished products, tenant isolation by store owner, and merchant-configurable policies with cross-tenant
-- denial. All DML rolled back via a sentinel (zero residue). Verified: 15/15. No publish, no payment.
CREATE OR REPLACE FUNCTION public.fn_store_multipage_selftest()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE
  v jsonb := '[]'::jsonb; r jsonb; titles jsonb; grid jsonb;
  v_me uuid := auth.uid(); v_other uuid := '00000000-0000-4000-8000-00000000000e';
  v_prod uuid; store_me uuid; store_other uuid; pa uuid; pb uuid; pc uuid; pu uuid; po uuid;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT id INTO v_prod FROM public.commerce_products WHERE user_id=v_me LIMIT 1;
  IF v_prod IS NULL THEN RETURN jsonb_build_object('status','no_owned_product'); END IF;
  BEGIN
    INSERT INTO public.commerce_hosted_stores(user_id,slug,store_mode,status,is_default,brand_settings)
      VALUES (v_me,'selftest-store-'||left(replace(gen_random_uuid()::text,'-',''),10),'MULTI_PRODUCT','ACTIVE',false,
              jsonb_build_object('store_name','Selftest Store','tagline','Considered gear, honestly described')) RETURNING id INTO store_me;
    INSERT INTO public.commerce_hosted_stores(user_id,slug,store_mode,status,is_default)
      VALUES (v_other,'selftest-store-other-'||left(replace(gen_random_uuid()::text,'-',''),10),'MULTI_PRODUCT','ACTIVE',false) RETURNING id INTO store_other;

    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,supplier_asset_refs)
      VALUES (v_me,v_prod,'US','US','PULSE_STORE','TEST', jsonb_build_object('product_title','Alpha Cam','category','Dash Cams','assets_runtime',jsonb_build_object('gallery',jsonb_build_array(jsonb_build_object('source_url','https://selftest.local/a.jpg','rights_state','SUPPLIER_PROVIDED','original_source','cjdropshipping')))),'READY_FOR_REVIEW','REAL','APPROVED','PUBLISHED',91.79,'USD','USD', jsonb_build_object('fulfilment_supplier','cjdropshipping','supplier_product_id','STORE_SP_A')) RETURNING id INTO pa;
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,supplier_asset_refs)
      VALUES (v_me,v_prod,'US','US','PULSE_STORE','TEST', jsonb_build_object('product_title','Beta Audio','category','Audio','assets_runtime',jsonb_build_object('gallery',jsonb_build_array(jsonb_build_object('source_url','https://selftest.local/b.jpg','rights_state','SUPPLIER_PROVIDED','original_source','cjdropshipping')))),'READY_FOR_REVIEW','REAL','APPROVED','PUBLISHED',59.00,'USD','USD', jsonb_build_object('fulfilment_supplier','cjdropshipping','supplier_product_id','STORE_SP_B')) RETURNING id INTO pb;
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,supplier_asset_refs)
      VALUES (v_me,v_prod,'US','US','PULSE_STORE','TEST', jsonb_build_object('product_title','Gamma Unclear','category','Dash Cams','assets_runtime',jsonb_build_object('gallery',jsonb_build_array(jsonb_build_object('source_url','https://selftest.local/c.jpg','rights_state','SUPPLIER_PROVIDED','original_source','cjdropshipping')))),'READY_FOR_REVIEW','REAL','APPROVED','PUBLISHED',70.00,'USD','USD', jsonb_build_object('fulfilment_supplier','cjdropshipping','supplier_product_id','STORE_SP_C')) RETURNING id INTO pc;
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,supplier_asset_refs)
      VALUES (v_me,v_prod,'US','US','PULSE_STORE','TEST', jsonb_build_object('product_title','Delta Draft','category','Audio','assets_runtime',jsonb_build_object('gallery',jsonb_build_array(jsonb_build_object('source_url','https://selftest.local/d.jpg','rights_state','SUPPLIER_PROVIDED','original_source','cjdropshipping')))),'READY_FOR_REVIEW','REAL','DRAFT','UNPUBLISHED',40.00,'USD','USD', jsonb_build_object('fulfilment_supplier','cjdropshipping','supplier_product_id','STORE_SP_D')) RETURNING id INTO pu;
    INSERT INTO public.commerce_product_pages(user_id,product_id,market,country_code,destination,decision_classification,page_model,status,source_kind,review_state,publication_state,selling_price,display_currency,source_currency,supplier_asset_refs)
      VALUES (v_other,v_prod,'US','US','PULSE_STORE','TEST', jsonb_build_object('product_title','Omega Other','category','Dash Cams','assets_runtime',jsonb_build_object('gallery',jsonb_build_array(jsonb_build_object('source_url','https://selftest.local/o.jpg','rights_state','SUPPLIER_PROVIDED','original_source','cjdropshipping')))),'READY_FOR_REVIEW','REAL','APPROVED','PUBLISHED',99.00,'USD','USD', jsonb_build_object('fulfilment_supplier','cjdropshipping','supplier_product_id','STORE_SP_O')) RETURNING id INTO po;

    INSERT INTO public.commerce_store_projects(user_id,product_page_id,project_state,slug,source_kind) VALUES
      (v_me,pa,'PUBLISHED','alpha-cam','REAL'),(v_me,pb,'PUBLISHED','beta-audio','REAL'),(v_me,pc,'PUBLISHED','gamma-unclear','REAL');
    INSERT INTO public.commerce_supplier_image_rights(source,supplier_product_id,image_ref,decision,permission_scope,provenance,verified_at,is_synthetic,tenant_id) VALUES
      ('CJ','STORE_SP_A','https://selftest.local/a.jpg','DISPLAY_AUTHORISED', jsonb_build_object('storefront',true),jsonb_build_object('selftest',true),now(),true,v_me),
      ('CJ','STORE_SP_B','https://selftest.local/b.jpg','DISPLAY_AUTHORISED', jsonb_build_object('storefront',true),jsonb_build_object('selftest',true),now(),true,v_me),
      ('CJ','STORE_SP_D','https://selftest.local/d.jpg','DISPLAY_AUTHORISED', jsonb_build_object('storefront',true),jsonb_build_object('selftest',true),now(),true,v_me),
      ('CJ','STORE_SP_O','https://selftest.local/o.jpg','DISPLAY_AUTHORISED', jsonb_build_object('storefront',true),jsonb_build_object('selftest',true),now(),true,v_other);
    -- STORE_SP_C deliberately has NO clearance (Gamma excluded). STORE_SP_D cleared but its page is UNPUBLISHED (excluded).

    r := public.fn_public_store_render(NULL, store_me);
    titles := (SELECT coalesce(jsonb_agg(pr->>'title'),'[]'::jsonb) FROM jsonb_array_elements(r->'pages'->'product_refs') pr);
    SELECT g INTO grid FROM jsonb_array_elements(r->'pages'->'home'->'sections') g WHERE g->>'type'='PRODUCT_GRID';

    v := v || jsonb_build_object('case','render_ok','pass', r->>'status'='OK','got',r->>'status');
    v := v || jsonb_build_object('case','published_authorized_products_only','pass', (r->'counts'->>'products')::int=2,'got',r->'counts'->>'products');
    v := v || jsonb_build_object('case','collections_grouped','pass', (r->'counts'->>'collections')::int=2,'got',r->'counts'->>'collections');
    v := v || jsonb_build_object('case','homepage_five_sections','pass', jsonb_array_length(r->'pages'->'home'->'sections')=5 AND r->'pages'->'home'->'sections'->0->>'type'='HERO_EDITORIAL','got',jsonb_array_length(r->'pages'->'home'->'sections'));
    v := v || jsonb_build_object('case','product_grid_two_products','pass', grid IS NOT NULL AND jsonb_array_length(grid->'products')=2,'got', jsonb_array_length(grid->'products'));
    v := v || jsonb_build_object('case','navigation_two_collections','pass', jsonb_array_length(r->'navigation'->'primary')=2,'got', jsonb_array_length(r->'navigation'->'primary'));
    v := v || jsonb_build_object('case','seo_structured_data','pass',
        EXISTS (SELECT 1 FROM jsonb_array_elements(r->'seo'->'structured_data') sd WHERE sd->>'@type'='Organization')
        AND EXISTS (SELECT 1 FROM jsonb_array_elements(r->'seo'->'structured_data') sd WHERE sd->>'@type'='ItemList'),'got','checked');
    v := v || jsonb_build_object('case','responsive_contract','pass', (r->'responsive'->'breakpoints'->>'md')::int=768,'got',r->'responsive'->'breakpoints'->>'md');
    v := v || jsonb_build_object('case','checkout_safe_state','pass', r->'cart'->'checkout'->>'state'='CHECKOUT_NOT_CONFIGURED' AND (r->'cart'->'checkout'->>'safe')::boolean,'got',r->'cart'->'checkout'->>'state');
    v := v || jsonb_build_object('case','premium_design_system','pass', r->'design_system'->>'benchmark_profile' IS NOT NULL AND r->'design_system'->'palette'->>'ink' IS NOT NULL,'got',r->'design_system'->>'benchmark_profile');
    v := v || jsonb_build_object('case','tenant_isolation_other_store_excluded','pass', NOT (titles ? 'Omega Other'),'got',titles);
    v := v || jsonb_build_object('case','unauthorized_and_unpublished_excluded','pass', NOT (titles ? 'Gamma Unclear') AND NOT (titles ? 'Delta Draft'),'got',titles);
    r := public.fn_store_set_policies(store_me, jsonb_build_object('shipping','3-5 business days','returns','30-day returns','privacy','We respect your data','contact','hello@example.test'));
    v := v || jsonb_build_object('case','set_policies_ok','pass', r->>'status'='ok','got',r->>'status');
    r := public.fn_public_store_render(NULL, store_me);
    v := v || jsonb_build_object('case','policies_configurable_render','pass', r->'policies'->>'shipping'='3-5 business days','got',r->'policies'->>'shipping');
    r := public.fn_store_set_policies(store_other, jsonb_build_object('shipping','x'));
    v := v || jsonb_build_object('case','set_policies_cross_tenant_denied','pass', r->>'status'='DENIED_CROSS_TENANT','got',r->>'status');

    RAISE EXCEPTION 'STORE_MULTIPAGE_SELFTEST_ROLLBACK';
  EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'STORE_MULTIPAGE_SELFTEST_ROLLBACK' THEN
      RETURN jsonb_build_object('suite','store_multipage','status','error','detail',SQLERRM,'partial', v); END IF;
  END;
  RETURN jsonb_build_object('suite','store_multipage','total', jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'residue_rolled_back', true, 'results', v);
END; $fn$;
REVOKE ALL ON FUNCTION public.fn_store_multipage_selftest() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_store_multipage_selftest() TO authenticated;
