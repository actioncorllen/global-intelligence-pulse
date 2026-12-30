-- mig_583 — Harden the three real-data-dependent CJ selftests so they no longer depend on ageing/mutable
-- production rows. Each now seeds fully SYNTHETIC, clearly-identified TEST fixtures inside the function and rolls
-- them back (zero residue; no production timestamp refreshed or fabricated). They verify POSITIVE exact-match AND
-- NEGATIVE stale-evidence / ambiguous-variant / missing-attribute cases. The strict identity + 30-day freshness
-- gates are unchanged (the engine fn_cross_supplier_exact_variant_check is NOT modified). Freshness is driven by
-- supplier_enrichment->>'detail_observed_at'. Synthetic tenant T1 satisfies the commerce_products.user_id FK.

-- ============================================================================
-- 1) fn_record_supplier_identity_confirmation_selftest — synthetic fixtures
-- ============================================================================
create or replace function public.fn_record_supplier_identity_confirmation_selftest()
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare
  T1 uuid := '00000000-0000-4000-8000-000000000001';
  p_pos uuid := 'f1000000-0000-4000-8000-0000000000a1';
  p_stale uuid := 'f1000000-0000-4000-8000-0000000000a2';
  p_attr uuid := 'f1000000-0000-4000-8000-0000000000a3';
  p_val uuid := 'f1000000-0000-4000-8000-0000000000a4';
  v_results jsonb := '[]'::jsonb; v_pass int := 0; v_total int := 0; v_err text := NULL;
  r jsonb; v_after int;
  fresh timestamptz := now(); stale timestamptz := now() - interval '400 days';
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  begin
    insert into public.commerce_products(id,user_id,product_identity,identity_basis,title,category,extended,visibility,product_role,provenance) values
      (p_pos,T1,'candidate:name:selftest:recpos','normalized_name','SELFTEST Rec Pos Widget','TEST','{"market":"US"}','TENANT_PRIVATE','candidate','{"product":"TEST_FIXTURE"}'),
      (p_stale,T1,'candidate:name:selftest:recstale','normalized_name','SELFTEST Rec Stale Widget','TEST','{"market":"US"}','TENANT_PRIVATE','candidate','{"product":"TEST_FIXTURE"}'),
      (p_attr,T1,'candidate:name:selftest:recattr','normalized_name','SELFTEST Rec Attr Widget','TEST','{"market":"US","required_variant_attributes":["red"]}','TENANT_PRIVATE','candidate','{"product":"TEST_FIXTURE"}'),
      (p_val,T1,'candidate:name:selftest:recval','normalized_name','SELFTEST Rec Val Widget','TEST','{"market":"US"}','TENANT_PRIVATE','candidate','{"product":"TEST_FIXTURE"}');
    insert into public.commerce_supplier_products(source,source_product_id,title,supplier_enrichment,raw) values
      ('cjdropshipping','CJXPOS1','SELFTEST Rec Pos Widget',jsonb_build_object('detail_observed_at',fresh,'variant_catalog',jsonb_build_array(jsonb_build_object('key','default','sku','CJX-POS-A','vid','v1'))),'{}'),
      ('cjdropshipping','CJXSTALE1','SELFTEST Rec Stale Widget',jsonb_build_object('detail_observed_at',stale,'variant_catalog',jsonb_build_array(jsonb_build_object('key','default','sku','CJX-STALE-A','vid','v1'))),'{}'),
      ('cjdropshipping','CJXATTR1','SELFTEST Rec Attr Widget',jsonb_build_object('detail_observed_at',fresh,'variant_catalog',jsonb_build_array(jsonb_build_object('key','Blue S','sku','CJX-ATTR-BLUE','vid','v1'),jsonb_build_object('key','Red L','sku','CJX-ATTR-RED','vid','v2'))),'{}');

    -- negatives: authorization + input validation
    perform set_config('request.jwt.claims', '{"role":"authenticated"}', true);
    r := public.fn_record_supplier_identity_confirmation(T1,p_val,'cjdropshipping','CJXPOS1','CJX-POS-A','REF-FORBIDDEN');
    v_total:=v_total+1; if r->>'status'='forbidden' then v_pass:=v_pass+1; v_results:=v_results||jsonb_build_object('check','FORBIDDEN_WITHOUT_SERVICE','ok',true);
      else v_results:=v_results||jsonb_build_object('check','FORBIDDEN_WITHOUT_SERVICE','ok',false,'got',r); end if;
    perform set_config('request.jwt.claims', '{"role":"service_role"}', true);

    r := public.fn_record_supplier_identity_confirmation(T1,p_val,'cjdropshipping','CJXPOS1','CJX-POS-A','   ');
    v_total:=v_total+1; if r->>'status'='rejected' and r->>'reason'='missing_documented_confirmation_ref' then v_pass:=v_pass+1; v_results:=v_results||jsonb_build_object('check','MISSING_REF_REJECTED','ok',true);
      else v_results:=v_results||jsonb_build_object('check','MISSING_REF_REJECTED','ok',false,'got',r); end if;

    r := public.fn_record_supplier_identity_confirmation(T1,p_val,'cjdropshipping','CJXPOS1','BOGUS-SKU','REF-BOGUS');
    v_total:=v_total+1; if r->>'status'='rejected' and r->>'reason'='confirmed_variant_not_in_supplier_catalog' then v_pass:=v_pass+1; v_results:=v_results||jsonb_build_object('check','VARIANT_NOT_IN_CATALOG_REJECTED','ok',true);
      else v_results:=v_results||jsonb_build_object('check','VARIANT_NOT_IN_CATALOG_REJECTED','ok',false,'got',r); end if;

    r := public.fn_record_supplier_identity_confirmation(T1,p_val,'cjdropshipping','NO_SUCH_PID','CJX-POS-A','REF-NOSUP');
    v_total:=v_total+1; if r->>'status'='supplier_not_found' then v_pass:=v_pass+1; v_results:=v_results||jsonb_build_object('check','SUPPLIER_NOT_FOUND','ok',true);
      else v_results:=v_results||jsonb_build_object('check','SUPPLIER_NOT_FOUND','ok',false,'got',r); end if;

    r := public.fn_record_supplier_identity_confirmation(T1,gen_random_uuid(),'cjdropshipping','CJXPOS1','CJX-POS-A','REF-NOPROD');
    v_total:=v_total+1; if r->>'status'='product_not_found' then v_pass:=v_pass+1; v_results:=v_results||jsonb_build_object('check','PRODUCT_NOT_FOUND','ok',true);
      else v_results:=v_results||jsonb_build_object('check','PRODUCT_NOT_FOUND','ok',false,'got',r); end if;

    -- POSITIVE: fresh synthetic supplier + confirmed variant -> resolver EXACT (AUTHORITATIVE_SUPPLIER_REF)
    r := public.fn_record_supplier_identity_confirmation(T1,p_pos,'cjdropshipping','CJXPOS1','CJX-POS-A','REF-OK','cj_support','selftest');
    v_total:=v_total+1;
    if r->>'status'='recorded' and coalesce((r->'resolver_result'->>'exact')::boolean,false)=true
       and r->'resolver_result'->>'product_identity_method'='AUTHORITATIVE_SUPPLIER_REF'
       and r->'resolver_result'->>'variant_sku'='CJX-POS-A' then
      v_pass:=v_pass+1; v_results:=v_results||jsonb_build_object('check','POSITIVE_RECORDED_RESOLVER_EXACT','ok',true);
    else v_results:=v_results||jsonb_build_object('check','POSITIVE_RECORDED_RESOLVER_EXACT','ok',false,'got',r->'resolver_result'); end if;

    -- NEGATIVE stale: fresh identity recorded, but variant evidence >30d -> resolver fails closed
    r := public.fn_record_supplier_identity_confirmation(T1,p_stale,'cjdropshipping','CJXSTALE1','CJX-STALE-A','REF-STALE','cj_support','selftest');
    v_total:=v_total+1;
    if r->>'status'='recorded' and coalesce((r->'resolver_result'->>'exact')::boolean,true)=false
       and (r->'resolver_result'->'reasons') ? 'stale_variant_evidence' then
      v_pass:=v_pass+1; v_results:=v_results||jsonb_build_object('check','NEGATIVE_STALE_EVIDENCE_NOT_EXACT','ok',true);
    else v_results:=v_results||jsonb_build_object('check','NEGATIVE_STALE_EVIDENCE_NOT_EXACT','ok',false,'got',r->'resolver_result'); end if;

    -- NEGATIVE missing/incompatible attribute: required 'red' vs confirmed Blue variant -> attribute conflict
    r := public.fn_record_supplier_identity_confirmation(T1,p_attr,'cjdropshipping','CJXATTR1','CJX-ATTR-BLUE','REF-ATTR','cj_support','selftest');
    v_total:=v_total+1;
    if r->>'status'='recorded' and coalesce((r->'resolver_result'->>'exact')::boolean,true)=false
       and (r->'resolver_result'->'reasons') ? 'variant_attribute_conflict' then
      v_pass:=v_pass+1; v_results:=v_results||jsonb_build_object('check','NEGATIVE_ATTRIBUTE_CONFLICT_NOT_EXACT','ok',true);
    else v_results:=v_results||jsonb_build_object('check','NEGATIVE_ATTRIBUTE_CONFLICT_NOT_EXACT','ok',false,'got',r->'resolver_result'); end if;

    raise exception 'ROLLBACK_SELFTEST_CX02';
  exception when others then
    if sqlerrm <> 'ROLLBACK_SELFTEST_CX02' then v_err := sqlerrm; end if;
  end;

  if v_err is not null then
    return jsonb_build_object('ok',false,'suite','record_supplier_identity_confirmation','error',v_err,'note','synthetic fixtures rolled back'); end if;

  select count(*) into v_after from public.commerce_products where extended->'supplier_refs' @> '[{"confirmation_ref":"REF-OK"}]'::jsonb;
  v_total:=v_total+1; if v_after=0 then v_pass:=v_pass+1; v_results:=v_results||jsonb_build_object('check','NO_PERSIST_AFTER_ROLLBACK','ok',true);
    else v_results:=v_results||jsonb_build_object('check','NO_PERSIST_AFTER_ROLLBACK','ok',false,'leaked',v_after); end if;

  return jsonb_build_object('ok', v_pass=v_total, 'suite','record_supplier_identity_confirmation',
    'passed',v_pass,'total',v_total,'checks',v_results,
    'disclaimer','All fixtures SYNTHETIC, inserted + rolled back in-function (zero residue); no production timestamp refreshed or fabricated. Strict identity + 30-day freshness gates unchanged.');
end; $function$;

-- ============================================================================
-- 2) fn_supplier_identity_evidence_ledger_selftest — synthetic fixtures
-- ============================================================================
create or replace function public.fn_supplier_identity_evidence_ledger_selftest()
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare
  T1 uuid := '00000000-0000-4000-8000-000000000001';
  p_exact uuid := 'f2000000-0000-4000-8000-0000000000b1';
  p_noid  uuid := 'f2000000-0000-4000-8000-0000000000b2';
  p_stale uuid := 'f2000000-0000-4000-8000-0000000000b3';
  v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; v_err text := NULL;
  v_r jsonb; v_eng jsonb;
  fresh timestamptz := now(); stale timestamptz := now() - interval '400 days';
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  begin
    insert into public.commerce_products(id,user_id,product_identity,identity_basis,title,category,extended,visibility,product_role,provenance) values
      (p_exact,T1,'candidate:pid:cjdropshipping:LEDEXACT1','platform_id','SELFTEST Ledger Exact','TEST','{"market":"US","selected_variant_sku":"LED-A"}','TENANT_PRIVATE','candidate','{"product":"TEST_FIXTURE"}'),
      (p_noid, T1,'candidate:name:selftest:lednoid','normalized_name','SELFTEST Ledger NoId','TEST','{"market":"US"}','TENANT_PRIVATE','candidate','{"product":"TEST_FIXTURE"}'),
      (p_stale,T1,'candidate:pid:cjdropshipping:LEDSTALE1','platform_id','SELFTEST Ledger Stale','TEST','{"market":"US","selected_variant_sku":"LEDS-A"}','TENANT_PRIVATE','candidate','{"product":"TEST_FIXTURE"}');
    insert into public.commerce_supplier_products(source,source_product_id,title,supplier_enrichment,raw) values
      ('cjdropshipping','LEDEXACT1','SELFTEST Ledger Exact',jsonb_build_object('detail_observed_at',fresh,'variant_catalog',jsonb_build_array(jsonb_build_object('key','default','sku','LED-A','vid','v1'))),'{}'),
      ('cjdropshipping','LEDNOID1','SELFTEST Ledger NoId',jsonb_build_object('detail_observed_at',fresh,'variant_catalog',jsonb_build_array(jsonb_build_object('key','Red','sku','NOID-R','vid','v1'),jsonb_build_object('key','Blue','sku','NOID-B','vid','v2'))),'{}'),
      ('cjdropshipping','LEDSTALE1','SELFTEST Ledger Stale',jsonb_build_object('detail_observed_at',stale,'variant_catalog',jsonb_build_array(jsonb_build_object('key','default','sku','LEDS-A','vid','v1'))),'{}');

    -- POSITIVE exact: CJ-native + fresh + designated single-variant
    v_r := public.fn_supplier_identity_evidence_ledger(T1,p_exact,'cjdropshipping','LEDEXACT1','US');
    v_eng := public.fn_cross_supplier_exact_variant_check(T1,p_exact,'US','cjdropshipping','LEDEXACT1',false,30);
    v_checks := v_checks || jsonb_build_object('check','POSITIVE_EXACT_VARIANT_VERIFIED',
      'ok', (v_r->>'status'='ok' AND v_r->>'verification_state'='EXACT_VARIANT_VERIFIED'
             AND EXISTS(SELECT 1 FROM jsonb_array_elements(v_r->'supporting_evidence') s WHERE s->>'type'='CJ_NATIVE_NAMESPACE')
             AND EXISTS(SELECT 1 FROM jsonb_array_elements(v_r->'supporting_evidence') s WHERE s->>'type'='SUPPLIER_VARIANT_CATALOG')
             AND EXISTS(SELECT 1 FROM jsonb_array_elements(v_r->'supporting_evidence') s WHERE s->>'type'='DESIGNATED_EXACT_VARIANT')
             AND (v_r->>'verification_state'='EXACT_VARIANT_VERIFIED') = coalesce((v_eng->>'exact')::boolean,false)),
      'detail', v_r->>'verification_state');

    -- NEGATIVE no authoritative identity, fresh catalogue present
    v_r := public.fn_supplier_identity_evidence_ledger(T1,p_noid,'cjdropshipping','LEDNOID1','US');
    v_checks := v_checks || jsonb_build_object('check','NEGATIVE_NO_AUTH_IDENTITY_FRESH_CATALOG',
      'ok', (v_r->>'status'='ok' AND v_r->>'verification_state'='CANDIDATE_REQUIRES_VERIFICATION'
             AND v_r->>'authoritative_identity_method' IS NULL
             AND EXISTS(SELECT 1 FROM jsonb_array_elements(v_r->'missing_evidence') m WHERE m->>'type'='AUTHORITATIVE_PRODUCT_IDENTITY')
             AND EXISTS(SELECT 1 FROM jsonb_array_elements(v_r->'supporting_evidence') s WHERE s->>'type'='SUPPLIER_VARIANT_CATALOG')
             AND EXISTS(SELECT 1 FROM jsonb_array_elements(v_r->'missing_evidence') m WHERE m->>'type'='DESIGNATED_EXACT_VARIANT')),
      'detail', v_r->>'verification_state');

    -- NEGATIVE stale catalogue -> fresh-catalogue evidence is MISSING, not supporting
    v_r := public.fn_supplier_identity_evidence_ledger(T1,p_stale,'cjdropshipping','LEDSTALE1','US');
    v_checks := v_checks || jsonb_build_object('check','NEGATIVE_STALE_CATALOGUE_MISSING_FRESH',
      'ok', (v_r->>'status'='ok' AND v_r->>'verification_state'='CANDIDATE_REQUIRES_VERIFICATION'
             AND EXISTS(SELECT 1 FROM jsonb_array_elements(v_r->'missing_evidence') m WHERE m->>'type'='FRESH_VARIANT_CATALOG')
             AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(v_r->'supporting_evidence') s WHERE s->>'type'='SUPPLIER_VARIANT_CATALOG')),
      'detail', v_r->>'verification_state');

    -- honest not-found + cross-tenant
    v_r := public.fn_supplier_identity_evidence_ledger(T1,p_exact,'cjdropshipping','NO_SUCH_PID','US');
    v_checks := v_checks || jsonb_build_object('check','SUPPLIER_NOT_FOUND','ok', v_r->>'status'='supplier_not_found','detail',v_r->>'status');
    v_r := public.fn_supplier_identity_evidence_ledger(T1,'00000000-0000-0000-0000-000000000000'::uuid,'cjdropshipping','LEDEXACT1','US');
    v_checks := v_checks || jsonb_build_object('check','PRODUCT_NOT_FOUND','ok', v_r->>'status'='product_not_found','detail',v_r->>'status');
    perform set_config('request.jwt.claims', json_build_object('sub','11111111-1111-4111-8111-111111111111','role','authenticated')::text, true);
    v_r := public.fn_supplier_identity_evidence_ledger(T1,p_exact,'cjdropshipping','LEDEXACT1','US');
    v_checks := v_checks || jsonb_build_object('check','CROSS_TENANT_REJECTED','ok', v_r->>'status'='cross_tenant_rejected','detail',v_r->>'status');
    perform set_config('request.jwt.claims', '{"role":"service_role"}', true);

    raise exception 'ROLLBACK_EVLEDGER';
  exception when others then
    if sqlerrm <> 'ROLLBACK_EVLEDGER' then v_err := sqlerrm; end if;
  end;

  if v_err is not null then
    return jsonb_build_object('ok',false,'suite','supplier_identity_evidence_ledger','error',v_err,'note','synthetic fixtures rolled back'); end if;

  select count(*) filter (where (c->>'ok')::boolean), count(*) filter (where not (c->>'ok')::boolean)
    into v_pass, v_fail from jsonb_array_elements(v_checks) c;
  return jsonb_build_object('ok', v_fail=0, 'suite','supplier_identity_evidence_ledger',
    'passed',v_pass,'failed',v_fail,'total',v_pass+v_fail,'checks',v_checks,
    'contract','pulse_supplier_identity_evidence_ledger_selftest_v2',
    'disclaimer','All fixtures SYNTHETIC, inserted + rolled back in-function (zero residue); no production timestamp refreshed or fabricated. Verdict comes only from the unchanged BE246 engine.','generated_at',now());
end; $function$;

-- ============================================================================
-- 3) fn_supplier_sourcegeneric_selftest — synthetic fixtures
-- ============================================================================
create or replace function public.fn_supplier_sourcegeneric_selftest()
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare
  T1 uuid := '00000000-0000-4000-8000-000000000001';
  p_sg uuid := 'f3000000-0000-4000-8000-0000000000c1';
  v_cases jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; v_err text := NULL; b boolean;
  v_title text := 'SELFTEST Illuminated Snowman Christmas Door Hanger Warm White 3D LED';
  r jsonb; v_norm jsonb; v_keys text[]; v_fb jsonb;
begin
  perform set_config('request.jwt.claims', json_build_object('sub',T1::text,'role','authenticated')::text, true);
  begin
    insert into public.commerce_products(id,user_id,product_identity,identity_basis,title,category,extended,visibility,product_role,provenance) values
      (p_sg,T1,'candidate:pid:cjdropshipping:CJ-SG-EXACT','platform_id',v_title,'tiktok_shop_product',
       jsonb_build_object('market','GB','source_store','cjdropshipping',
         'supplier_refs',jsonb_build_array(
           jsonb_build_object('source','cjdropshipping','source_product_id','CJ-SG-EXACT','provider','cj','match_method','authoritative'),
           jsonb_build_object('source','cjdropshipping','source_product_id','CJ-SG-EXACT2','provider','cj','match_method','authoritative'))),
       'TENANT_PRIVATE','candidate','{"product":"TEST_FIXTURE"}');
    -- concrete evidence (product-native route): one COMMERCE_PRODUCT_NATIVE signal for GB
    insert into public.commerce_signals(id,user_id,product_id,signal_type,value,provenance,dedup_key) values
      (gen_random_uuid(),T1,p_sg,'COMMERCE_PRODUCT_NATIVE',
       jsonb_build_object('market','GB','source','kalodata','product_identity',v_title,'reporting_window','LAST_7_DAYS'),
       '{"source_name":"selftest"}'::jsonb,'selftest:sourcegeneric:'||p_sg::text);

    -- POSITIVE: shared-identifier exact (recorded CJ supplier_ref + matching candidate)
    r := public.fn_resolve_concrete_supplier_identity(T1,p_sg,'GB',
      jsonb_build_array(jsonb_build_object('supplier','CJDROPSHIPPING','supplier_product_id','CJ-SG-EXACT','sku','CJ-SG-SKU','title',v_title,'category','tiktok_shop_product')),false);
    b := (r->>'identity_result'='EXACT_SUPPLIER_IDENTITY_RESOLVED') and ((r->>'bound')::boolean=true) and (r->>'match_basis'='SHARED_PRODUCT_IDENTIFIER');
    v_cases := v_cases || jsonb_build_object('case','POSITIVE_SHARED_IDENTIFIER_EXACT','pass',b,'result',r->>'identity_result','basis',r->>'match_basis','concrete_state',r->>'concrete_state');
    if b then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

    -- NEGATIVE ambiguous: two recorded shared identifiers both qualify -> not bound
    r := public.fn_resolve_concrete_supplier_identity(T1,p_sg,'GB',
      jsonb_build_array(
        jsonb_build_object('supplier','CJDROPSHIPPING','supplier_product_id','CJ-SG-EXACT','sku','CJ-SG-SKU','title',v_title,'category','tiktok_shop_product'),
        jsonb_build_object('supplier','CJDROPSHIPPING','supplier_product_id','CJ-SG-EXACT2','sku','CJ-SG-SKU2','title',v_title,'category','tiktok_shop_product')),false);
    b := (r->>'identity_result'='CONCRETE_PRODUCT_AMBIGUOUS') and coalesce((r->>'bound')::boolean,false)=false;
    v_cases := v_cases || jsonb_build_object('case','NEGATIVE_AMBIGUOUS_TWO_SHARED','pass',b,'result',r->>'identity_result','bound',r->>'bound');
    if b then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

    -- NEGATIVE missing-attribute / close-comparable: non-shared candidate, noun-only match, no distinguishing -> not bound
    r := public.fn_resolve_concrete_supplier_identity(T1,p_sg,'GB',
      jsonb_build_array(jsonb_build_object('supplier','CJDROPSHIPPING','supplier_product_id','CJ-SG-NONSHARED','sku','CJ-NS-SKU','title','Snowman Door Hanger','category','tiktok_shop_product')),false);
    b := (r->>'identity_result'='NO_VALID_CJ_MATCH') and coalesce((r->>'bound')::boolean,false)=false;
    v_cases := v_cases || jsonb_build_object('case','NEGATIVE_MISSING_ATTRIBUTE_CLOSE_COMPARABLE','pass',b,'result',r->>'identity_result','bound',r->>'bound');
    if b then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

    -- provider gate default (CJ enabled; AliExpress disabled)
    b := (public.fn_supplier_provider_enabled('CJDROPSHIPPING')=true) and (public.fn_supplier_provider_enabled('ALIEXPRESS')=false) and (public.fn_supplier_provider_enabled('aliexpress')=false);
    v_cases := v_cases || jsonb_build_object('case','provider_gate_default_disabled','pass',b);
    if b then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

    -- normaliser invents no fields
    v_norm := public.fn_supplier_candidates_from_canonical('ALIEXPRESS', jsonb_build_array(jsonb_build_object('supplier_product_id','AE-NOSHIP','title','Some AliExpress Title')));
    v_keys := ARRAY(SELECT jsonb_object_keys(v_norm->0));
    b := (upper(v_norm#>>'{0,supplier}')='ALIEXPRESS') and (v_norm#>>'{0,supplier_product_id}'='AE-NOSHIP')
         and not (v_keys && ARRAY['shipping','rights','rights_state','price','supplier_cost','stock','shipping_country_codes','image_url','sku','variant','category']);
    v_cases := v_cases || jsonb_build_object('case','normaliser_no_invented_fields','pass',b,'keys',to_jsonb(v_keys));
    if b then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

    -- empty / null api response -> no candidates
    b := (public.fn_supplier_candidates_from_canonical('ALIEXPRESS', NULL)='[]'::jsonb) and (public.fn_supplier_candidates_from_canonical('ALIEXPRESS','[]'::jsonb)='[]'::jsonb);
    v_cases := v_cases || jsonb_build_object('case','failed_or_empty_api_response_no_candidates','pass',b);
    if b then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

    -- tenant isolation: foreign tenant rejected
    r := public.fn_resolve_concrete_supplier_identity('00000000-0000-0000-0000-000000000000'::uuid, p_sg, 'GB', NULL, false);
    b := (r->>'ok'='false') and (r->>'error'='product_not_found_for_tenant');
    v_cases := v_cases || jsonb_build_object('case','tenant_isolation_foreign_rejected','pass',b,'actual',r);
    if b then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

    -- market normalised
    r := public.fn_resolve_concrete_supplier_identity(T1, p_sg, 'gb',
      jsonb_build_array(jsonb_build_object('supplier','CJDROPSHIPPING','supplier_product_id','CJ-SG-EXACT','sku','CJ-SG-SKU','title',v_title,'category','tiktok_shop_product')),false);
    b := (r->>'market'='GB');
    v_cases := v_cases || jsonb_build_object('case','market_normalised_GB','pass',b,'actual_market',r->>'market');
    if b then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

    -- fallback gated off: AliExpress disabled -> no AE attempt, CJ is the only resolution source
    v_fb := public.fn_resolve_supplier_identity_multi(T1, p_sg, 'GB',
      jsonb_build_array(jsonb_build_object('supplier_product_id','CJ-SG-NONSHARED','title','Snowman Door Hanger')), false);
    b := (v_fb->>'aliexpress_fallback'='PROVIDER_DISABLED') and (v_fb->>'resolution_source'='CJDROPSHIPPING');
    v_cases := v_cases || jsonb_build_object('case','fallback_gated_off_no_aliexpress_attempt','pass',b,'fallback',v_fb->>'aliexpress_fallback','source',v_fb->>'resolution_source');
    if b then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

    raise exception 'ROLLBACK_SOURCEGENERIC';
  exception when others then
    if sqlerrm <> 'ROLLBACK_SOURCEGENERIC' then v_err := sqlerrm; end if;
  end;

  if v_err is not null then
    return jsonb_build_object('ok',false,'suite','supplier_sourcegeneric','error',v_err,'note','synthetic fixtures rolled back'); end if;

  return jsonb_build_object('ok', v_fail=0, 'suite','supplier_sourcegeneric',
    'passed',v_pass,'failed',v_fail,'total',v_pass+v_fail,'cases',v_cases,
    'contract','pulse_supplier_sourcegeneric_selftest_v2',
    'disclaimer','All fixtures SYNTHETIC, inserted + rolled back in-function (zero residue); exact via recorded shared supplier identifier, never similarity. Strict identity gates unchanged.','generated_at',now());
end; $function$;
