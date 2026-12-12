-- mig_447 — AWD.01 §3 product-identity integrity: canonical classifier distinguishing
-- generic PRODUCTS from generic CATEGORIES, comparable, branded-excluded, and independently-verified exact.
-- Applied to prod via Supabase MCP as migration "awd01_identity_class" (2026-12-12).
--
-- DEMONSTRATED DEFECT (reuse-first diagnosis, $0): fn_ecommerce_product_intelligence_core maps any persisted
-- concrete_state='CONCRETE_RESOLVED' row to product_identity.state='CONCRETE_IDENTITY_RESOLVED' WITHOUT checking
-- whether the resolution is an independently-verified exact product. The cool-mist-humidifier GB row is
-- concrete_state=CONCRETE_RESOLVED but identity_result='NO_VALID_CJ_MATCH', bound=false, with concrete_identity
-- derived from comparable eBay marketplace listing titles (a generic category SPECIFICATION) — yet the reader
-- reports CONCRETE_IDENTITY_RESOLVED while the same payload flags lifecycle.disqualifiers.identity_ambiguous=true.
-- That represents category-level research as an exact product, which AWD.01 §3 forbids.
--
-- SMALLEST SAFE CORRECTION (additive; does NOT alter the existing state token or the 12KB keystone reader's
-- existing CASE, preserving all passing selftests): a canonical classifier the pipeline + reader + FE consume to
-- distinguish the five §3 classes. A generic product CAN be exact-identified (authoritative identifier or bound
-- supplier); a category specification derived from comparable listings is NOT exact. Reuses the existing
-- commerce_concrete_supplier_resolution evidence; no new provider call, no new table.

create or replace function public.fn_awd_identity_class(p_tenant uuid, p_product_id uuid, p_market text)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $fn$
declare
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_sr  public.commerce_concrete_supplier_resolution%rowtype;
  v_prov_source text;
  v_has_auth_id boolean := false;
  v_class text; v_exact boolean := false; v_basis text; v_note text;
  v_branded boolean := false;
begin
  -- branded/excluded takes precedence (generic-only policy): a branded product is never an eligible generic
  select coalesce((extended->>'branded')::boolean, false)
      or coalesce(product_identity ilike 'branded:%', false)
    into v_branded
    from public.commerce_products where id = p_product_id;

  -- latest concrete resolution for this product+market (tenant-scoped first, else central/global row)
  select * into v_sr from public.commerce_concrete_supplier_resolution
   where opportunity_product_id = p_product_id and market = v_mkt
     and (tenant_id = p_tenant or tenant_id is null)
   order by created_at desc limit 1;
  if v_sr.opportunity_product_id is null then
    select * into v_sr from public.commerce_concrete_supplier_resolution
     where opportunity_product_id = p_product_id and market = v_mkt
     order by created_at desc limit 1;
  end if;

  if v_sr.concrete_identity is not null then
    v_prov_source := v_sr.concrete_identity #>> '{evidence_sources,source}';
    -- authoritative cross-provider identifier present on the concrete identity?
    v_has_auth_id := (v_sr.concrete_identity::text ~* '"(gtin|upc|ean|mpn|barcode|model_number|manufacturer_part_number|mpn_value)"[[:space:]]*:[[:space:]]*"[^"]+"');
  end if;

  if v_branded then
    v_class := 'BRANDED_EXCLUDED'; v_exact := false; v_basis := 'branded';
    v_note := 'Branded/IP product — excluded from generic-only discovery; not an eligible generic product.';
  elsif v_sr.opportunity_product_id is null or coalesce(v_sr.concrete_state,'NO_CONCRETE_EVIDENCE') in ('NO_CONCRETE_EVIDENCE','') then
    v_class := 'CATEGORY_RESEARCH'; v_exact := false; v_basis := 'none';
    v_note := 'Category-level research only: no concrete product resolution. Category demand is not exact-product demand.';
  elsif v_sr.bound is true and coalesce(btrim(v_sr.selected_supplier_product_id),'') <> '' then
    v_class := 'INDEPENDENTLY_VERIFIED_EXACT'; v_exact := true; v_basis := 'bound_supplier';
    v_note := 'Bound to a verified supplier product (independently verified exact product).';
  elsif v_has_auth_id then
    v_class := 'INDEPENDENTLY_VERIFIED_EXACT'; v_exact := true; v_basis := 'authoritative_identifier';
    v_note := 'Concrete identity carries an authoritative identifier (GTIN/UPC/EAN/MPN/model) — an identifiable exact generic product.';
  elsif coalesce(v_sr.concrete_state,'') = 'CONCRETE_RESOLVED' then
    v_class := 'GENERIC_PRODUCT_SPECIFICATION'; v_exact := false;
    v_basis := 'marketplace_comparable_spec' || coalesce(':'||nullif(v_prov_source,''),'');
    v_note := 'Concrete product SPECIFICATION derived from comparable marketplace listings ('
           || coalesce(v_prov_source,'marketplace') || '); identity_result='
           || coalesce(v_sr.identity_result,'UNKNOWN')
           || '. Generic category-level specification, NOT an independently-verified exact product; '
           || 'category-level demand must not be presented as exact-product demand.';
  elsif coalesce(v_sr.concrete_state,'') = 'CONCRETE_PRODUCT_AMBIGUOUS' then
    v_class := 'AMBIGUOUS'; v_exact := false; v_basis := 'ambiguous';
    v_note := 'Concrete product identity ambiguous across comparable listings.';
  else
    v_class := 'CATEGORY_RESEARCH'; v_exact := false; v_basis := 'none';
    v_note := 'Category-level research only. Category demand is not exact-product demand.';
  end if;

  return jsonb_build_object(
    'identity_class', v_class,
    'is_exact_product_identity', v_exact,
    'exactness_basis', v_basis,
    'concrete_state', v_sr.concrete_state,
    'identity_result', v_sr.identity_result,
    'resolution_bound', coalesce(v_sr.bound,false),
    'class_note', v_note,
    'contract', 'pulse_awd_identity_class_v1');
end
$fn$;

revoke all on function public.fn_awd_identity_class(uuid, uuid, text) from public;
grant execute on function public.fn_awd_identity_class(uuid, uuid, text) to authenticated, service_role;

-- Selftest: the §3 taxonomy on real stored rows (no provider call).
create or replace function public.fn_awd_identity_classification_selftest()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $fn$
declare
  v_founder uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  v_checks jsonb := '[]'::jsonb; v_failed int := 0;
  v_humid jsonb; v_lens jsonb; v_none jsonb;
begin
  -- 1) cool-mist-humidifier GB: category spec from comparable listings -> NOT exact
  v_humid := public.fn_awd_identity_class(v_founder, 'cda3f71a-9947-4344-8664-13735740575f', 'GB');
  v_checks := v_checks || jsonb_build_object('check','HUMIDIFIER_GB_CATEGORY_SPEC_NOT_EXACT',
    'pass', (v_humid->>'identity_class'='GENERIC_PRODUCT_SPECIFICATION' and (v_humid->>'is_exact_product_identity')::boolean=false),
    'got', v_humid->>'identity_class');

  -- 2) lens clip US (bound exact supplier) -> INDEPENDENTLY_VERIFIED_EXACT
  v_lens := public.fn_awd_identity_class(v_founder, '4f6ea36a-9b26-45f8-813f-56af57edf057', 'US');
  v_checks := v_checks || jsonb_build_object('check','LENS_CLIP_US_BOUND_EXACT',
    'pass', (v_lens->>'identity_class'='INDEPENDENTLY_VERIFIED_EXACT' and (v_lens->>'is_exact_product_identity')::boolean=true),
    'got', v_lens->>'identity_class');

  -- 3) product with no resolution for a market -> CATEGORY_RESEARCH, not exact
  v_none := public.fn_awd_identity_class(v_founder, 'cda3f71a-9947-4344-8664-13735740575f', 'FR');
  v_checks := v_checks || jsonb_build_object('check','NO_RESOLUTION_IS_CATEGORY_RESEARCH',
    'pass', ((v_none->>'is_exact_product_identity')::boolean=false),
    'got', v_none->>'identity_class');

  select count(*) into v_failed from jsonb_array_elements(v_checks) c where (c->>'pass')::boolean is not true;
  return jsonb_build_object(
    'suite','awd_identity_classification','contract','pulse_awd_identity_classification_selftest_v1',
    'total', jsonb_array_length(v_checks), 'failed', v_failed, 'all_pass', v_failed=0,
    'results', v_checks, 'generated_at', now());
end
$fn$;

revoke all on function public.fn_awd_identity_classification_selftest() from public;
grant execute on function public.fn_awd_identity_classification_selftest() to authenticated, service_role;
