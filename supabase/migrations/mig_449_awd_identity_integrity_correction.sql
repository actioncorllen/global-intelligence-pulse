-- mig_449 — AWD.01 identity-integrity correction (§1 taxonomy + §2 legacy-state conflict).
-- Applied to prod via Supabase MCP as migration "awd01_identity_integrity_correction" (2026-12-12).
--
-- §1 TAXONOMY FIX: mig_447 wrongly mapped a BOUND supplier resolution to INDEPENDENTLY_VERIFIED_EXACT.
-- Package 5 + provenance show the three bound resolutions are SUPPLIER-NATIVE (provenance.origin
-- SUPPLIER_FIRST_EXACT_BINDING / FOUNDER_SUPPLIER_RESEARCH_PROJECTION; opportunity identity_basis=platform_id =
-- candidate:pid:cjdropshipping:* — the CJ product IS the record; "NOT market-first concrete evidence"). A bound
-- supplier alone is NOT independent market->supplier verification. fn_awd_identity_class now distinguishes the
-- six required classes and emits SUPPLIER_NATIVE_VERIFIED (is_independently_verified_exact=false) for them;
-- INDEPENDENTLY_VERIFIED_EXACT requires genuine independent market-side authoritative identity (none exist today).
--
-- §2 LEGACY-STATE CONFLICT FIX: the only acceptance authority that gates on identity is
-- fn_product_decision_customer, which computes the exact_identity gate (p_identity_ok passed to
-- fn_high_potential_eligibility) as identity_basis NOT IN ('','name','title','heuristic','inferred','guess','unknown').
-- 'normalized_name' (category-level) was NOT excluded, so a category product (humidifier) passed the exact_identity
-- gate. (No scoring/profitability/publication path reads the legacy CONCRETE_IDENTITY_RESOLVED token — only a
-- selftest did — so this inline expression is the single canonical boundary; corrected here without adding a
-- second identity authority.) Fix: add 'normalized_name' to the exclusion list via a server-side surgical
-- replace of the live function definition (no hand-copy of the 9.3KB keystone; the target substring is unique).

-- ---------- §2: surgical correction of the exact_identity gate's canonical boundary ----------
DO $mig$
DECLARE v_src text; v_new text;
BEGIN
  SELECT pg_get_functiondef(p.oid) INTO v_src
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.proname='fn_product_decision_customer';
  IF v_src IS NULL THEN RAISE EXCEPTION 'fn_product_decision_customer not found'; END IF;

  v_new := replace(v_src,
    $old$NOT IN ('','name','title','heuristic','inferred','guess','unknown')$old$,
    $new$NOT IN ('','name','title','heuristic','inferred','guess','unknown','normalized_name','canonical_url')$new$);

  IF v_new = v_src THEN
    RAISE EXCEPTION 'exact_identity exclusion list not found — aborting (no change made)';
  END IF;
  EXECUTE v_new;
END
$mig$;

-- ---------- §1: corrected canonical identity classifier (six classes) ----------
create or replace function public.fn_awd_identity_class(p_tenant uuid, p_product_id uuid, p_market text)
returns jsonb language plpgsql stable security definer set search_path = public as $fn$
declare
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_sr  public.commerce_concrete_supplier_resolution%rowtype;
  v_prov_source text; v_origin text; v_has_auth_id boolean := false;
  v_branded boolean := false; v_supplier_native boolean := false; v_opp_identity text;
  v_class text; v_indep_exact boolean := false; v_basis text; v_note text;
begin
  select coalesce((extended->>'branded')::boolean,false) or coalesce(product_identity ilike 'branded:%',false),
         product_identity
    into v_branded, v_opp_identity
    from public.commerce_products where id = p_product_id;

  select * into v_sr from public.commerce_concrete_supplier_resolution
   where opportunity_product_id = p_product_id and market = v_mkt and (tenant_id = p_tenant or tenant_id is null)
   order by created_at desc limit 1;
  if v_sr.opportunity_product_id is null then
    select * into v_sr from public.commerce_concrete_supplier_resolution
     where opportunity_product_id = p_product_id and market = v_mkt order by created_at desc limit 1;
  end if;

  if v_sr.concrete_identity is not null then
    v_prov_source := v_sr.concrete_identity #>> '{evidence_sources,source}';
    v_has_auth_id := (v_sr.concrete_identity::text ~* '"(gtin|upc|ean|mpn|barcode|model_number|manufacturer_part_number|mpn_value)"[[:space:]]*:[[:space:]]*"[^"]+"');
  end if;
  v_origin := v_sr.provenance->>'origin';
  -- supplier-native = identity originates from the supplier (supplier-first), NOT independent market evidence
  v_supplier_native := (v_origin in ('SUPPLIER_FIRST_EXACT_BINDING','FOUNDER_SUPPLIER_RESEARCH_PROJECTION'))
                       or coalesce(v_sr.provenance->>'note','') ~* 'supplier-first|NOT market-first'
                       or coalesce(v_opp_identity,'') ~* '^(candidate:pid:|founder-research:)';

  if v_branded then
    v_class := 'BRANDED_EXCLUDED'; v_basis := 'branded';
    v_note := 'Branded/IP product — excluded from generic-only discovery.';
  elsif v_sr.opportunity_product_id is null or coalesce(v_sr.concrete_state,'NO_CONCRETE_EVIDENCE') in ('NO_CONCRETE_EVIDENCE','') then
    v_class := 'CATEGORY_RESEARCH'; v_basis := 'none';
    v_note := 'Category-level research only: no concrete product resolution. Category demand is not exact-product demand.';
  elsif v_sr.bound is true and coalesce(btrim(v_sr.selected_supplier_product_id),'') <> '' and v_supplier_native then
    v_class := 'SUPPLIER_NATIVE_VERIFIED'; v_basis := 'supplier_first_binding:'||coalesce(v_origin,'supplier_native');
    v_note := 'Bound to a supplier via SUPPLIER-FIRST/supplier-native identity ('||coalesce(v_origin,'supplier_native')
           ||'). Verified at the supplier, but NOT an independent market->supplier match; supplier-native '
           ||'verification does not satisfy independent supplier acceptance.';
  elsif (v_sr.bound is true and coalesce(btrim(v_sr.selected_supplier_product_id),'') <> '' and not v_supplier_native and v_has_auth_id)
     or (v_has_auth_id and not v_supplier_native) then
    v_class := 'INDEPENDENTLY_VERIFIED_EXACT'; v_indep_exact := true;
    v_basis := case when v_sr.bound then 'independent_market_identity+bound_supplier' else 'independent_authoritative_identifier' end;
    v_note := 'Independent market-side authoritative identity matched to a supplier product (genuine market->supplier exact).';
  elsif coalesce(v_sr.concrete_identity #>> '{match_class}','') ~* 'COMPARABLE|CATEGORY_COMPETITOR'
     or coalesce(v_sr.identity_result,'') ~* 'COMPARABLE' then
    v_class := 'COMPARABLE_PRODUCT_IDENTITY'; v_basis := 'single_comparable_product';
    v_note := 'Identity asserted by a comparable product match — NOT the exact subscriber product.';
  elsif coalesce(v_sr.concrete_state,'') = 'CONCRETE_RESOLVED' then
    v_class := 'GENERIC_PRODUCT_SPECIFICATION'; v_basis := 'marketplace_comparable_spec'||coalesce(':'||nullif(v_prov_source,''),'');
    v_note := 'Concrete product SPECIFICATION derived from comparable marketplace listings ('||coalesce(v_prov_source,'marketplace')
           ||'); identity_result='||coalesce(v_sr.identity_result,'UNKNOWN')||'. Generic category-level specification, NOT an '
           ||'independently-verified exact product; category-level demand must not be presented as exact-product demand.';
  elsif coalesce(v_sr.concrete_state,'') = 'CONCRETE_PRODUCT_AMBIGUOUS' then
    v_class := 'AMBIGUOUS'; v_basis := 'ambiguous'; v_note := 'Concrete product identity ambiguous across comparable listings.';
  else
    v_class := 'CATEGORY_RESEARCH'; v_basis := 'none'; v_note := 'Category-level research only. Category demand is not exact-product demand.';
  end if;

  return jsonb_build_object(
    'identity_class', v_class,
    'is_independently_verified_exact', v_indep_exact,
    'is_supplier_native_verified', (v_class='SUPPLIER_NATIVE_VERIFIED'),
    'is_exact_product_identity', v_indep_exact,   -- exact == independently verified exact (supplier-native is NOT exact)
    'exactness_basis', v_basis,
    'concrete_state', v_sr.concrete_state,
    'identity_result', v_sr.identity_result,
    'resolution_bound', coalesce(v_sr.bound,false),
    'supplier_native', v_supplier_native,
    'class_note', v_note,
    'taxonomy', jsonb_build_array('CATEGORY_RESEARCH','GENERIC_PRODUCT_SPECIFICATION','COMPARABLE_PRODUCT_IDENTITY','SUPPLIER_NATIVE_VERIFIED','INDEPENDENTLY_VERIFIED_EXACT','BRANDED_EXCLUDED','AMBIGUOUS'),
    'contract', 'pulse_awd_identity_class_v2');
end $fn$;
revoke all on function public.fn_awd_identity_class(uuid, uuid, text) from public;
grant execute on function public.fn_awd_identity_class(uuid, uuid, text) to authenticated, service_role;

-- Updated selftest: lens clip is SUPPLIER_NATIVE_VERIFIED (not independent exact); humidifier is category spec.
create or replace function public.fn_awd_identity_classification_selftest()
returns jsonb language plpgsql stable security definer set search_path = public as $fn$
declare
  v_founder uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  v_checks jsonb := '[]'::jsonb; v_failed int := 0; v_humid jsonb; v_lens jsonb; v_none jsonb;
begin
  v_humid := public.fn_awd_identity_class(v_founder,'cda3f71a-9947-4344-8664-13735740575f','GB');
  v_checks := v_checks || jsonb_build_object('check','HUMIDIFIER_GB_CATEGORY_SPEC_NOT_EXACT',
    'pass',(v_humid->>'identity_class'='GENERIC_PRODUCT_SPECIFICATION' and (v_humid->>'is_exact_product_identity')::boolean=false),'got',v_humid->>'identity_class');
  v_lens := public.fn_awd_identity_class(v_founder,'4f6ea36a-9b26-45f8-813f-56af57edf057','US');
  v_checks := v_checks || jsonb_build_object('check','LENS_CLIP_US_SUPPLIER_NATIVE_NOT_INDEPENDENT',
    'pass',(v_lens->>'identity_class'='SUPPLIER_NATIVE_VERIFIED' and (v_lens->>'is_independently_verified_exact')::boolean=false and (v_lens->>'is_supplier_native_verified')::boolean=true),'got',v_lens->>'identity_class');
  v_none := public.fn_awd_identity_class(v_founder,'cda3f71a-9947-4344-8664-13735740575f','FR');
  v_checks := v_checks || jsonb_build_object('check','NO_RESOLUTION_IS_CATEGORY_RESEARCH',
    'pass',((v_none->>'is_exact_product_identity')::boolean=false),'got',v_none->>'identity_class');
  select count(*) into v_failed from jsonb_array_elements(v_checks) c where (c->>'pass')::boolean is not true;
  return jsonb_build_object('suite','awd_identity_classification','contract','pulse_awd_identity_classification_selftest_v2',
    'total',jsonb_array_length(v_checks),'failed',v_failed,'all_pass',v_failed=0,'results',v_checks,'generated_at',now());
end $fn$;
revoke all on function public.fn_awd_identity_classification_selftest() from public;
grant execute on function public.fn_awd_identity_classification_selftest() to authenticated, service_role;
