-- mig_478 (Assignment S, S4/GPD.10): fix the UNCLEARED_SOURCE_EXCLUDED fixture selection.
-- Applied to production 2026-12-13 (supabase migration version 20261213181535).
--
-- Demonstrated defect: the selftest picked the product with the MOST non-analyse_cleared
-- priced offers, but that product (GB cda3f71a) also carries cleared PRICESAPI offers, so
-- fn_product_competitor_evidence correctly returns count>0 / OBSERVED (uncleared excluded,
-- cleared shown). The assertion (count=0 / UNKNOWN) then false-failed on correct behaviour.
-- Fix (test-only, no behaviour change): select an uncleared fixture product+market that has
-- NO cleared priced offers at all, so the all-uncleared -> UNKNOWN assertion is valid; if none
-- exists the check skips honestly. Rights exclusion itself (BE264) is unchanged.
CREATE OR REPLACE FUNCTION public.fn_product_competitor_evidence_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0;
  v_tenant uuid; v_fm_product uuid; v_pop_product uuid; v_pop_market text;
  v_unc_product uuid; v_unc_market text; v_r jsonb; v_prev_claims text;
BEGIN
  v_prev_claims := current_setting('request.jwt.claims', true);

  SELECT s.user_id INTO v_tenant
  FROM public.commerce_signals s
  WHERE s.signal_type='COMMERCE_PRODUCT_NATIVE' AND upper(s.value->>'market')='GB'
    AND nullif(s.value->>'fastmoss_strategy','') IS NOT NULL
  GROUP BY s.user_id ORDER BY count(DISTINCT s.product_id) DESC LIMIT 1;

  SELECT s.product_id INTO v_fm_product
  FROM public.commerce_signals s
  WHERE s.user_id=v_tenant AND s.signal_type='COMMERCE_PRODUCT_NATIVE' AND upper(s.value->>'market')='GB'
    AND nullif(s.value->>'fastmoss_strategy','') IS NOT NULL
  LIMIT 1;

  -- Populated-range fixture: product with the most priced offers FROM analyse_cleared sources.
  SELECT c.product_id, upper(c.country_code) INTO v_pop_product, v_pop_market
  FROM public.product_market_competitors c
  WHERE c.tenant_id=v_tenant AND coalesce(c.is_fixture,false)=false AND c.price_original IS NOT NULL
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
  GROUP BY c.product_id, upper(c.country_code)
  ORDER BY count(*) DESC LIMIT 1;

  -- Uncleared fixture (mig_478): product+market with priced offers ALL from NON-analyse_cleared
  -- sources (e.g. eBay) and NO cleared priced offers, so the evidence is genuinely UNKNOWN once
  -- uncleared sources are excluded.
  SELECT c.product_id, upper(c.country_code) INTO v_unc_product, v_unc_market
  FROM public.product_market_competitors c
  WHERE c.tenant_id=v_tenant AND coalesce(c.is_fixture,false)=false AND c.price_original IS NOT NULL
    AND NOT EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                    WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
    AND NOT EXISTS (
      SELECT 1 FROM public.product_market_competitors c3
      WHERE c3.tenant_id=c.tenant_id AND c3.product_id=c.product_id
        AND upper(c3.country_code)=upper(c.country_code)
        AND coalesce(c3.is_fixture,false)=false AND c3.price_original IS NOT NULL
        AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r2
                    WHERE r2.analyse_cleared AND upper(c3.source) LIKE upper(r2.source_provider)||'%'))
  GROUP BY c.product_id, upper(c.country_code)
  ORDER BY count(*) DESC LIMIT 1;

  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_tenant::text)::text, true);

  v_r := public.fn_product_competitor_evidence(v_fm_product, '');
  v_checks := v_checks || jsonb_build_object('check','MARKET_REQUIRED',
    'ok', v_r->>'status'='market_required', 'detail', v_r);

  v_r := public.fn_product_competitor_evidence(v_fm_product, 'GB');
  v_checks := v_checks || jsonb_build_object('check','FASTMOSS_PRODUCT_EMPTY_HONEST',
    'ok', (v_r->>'status'='ok' AND (v_r->>'count')::int=0
           AND v_r->'price_summary'->>'observation'='UNKNOWN'
           AND v_r->'price_summary'->>'low' IS NULL),
    'detail', v_r->'price_summary');

  v_r := public.fn_product_competitor_evidence(v_fm_product, 'JP');
  v_checks := v_checks || jsonb_build_object('check','COUNTRY_ISOLATION_JP_EMPTY',
    'ok', (v_r->>'status'='ok' AND (v_r->>'count')::int=0), 'detail', NULL);

  IF v_pop_product IS NOT NULL THEN
    v_r := public.fn_product_competitor_evidence(v_pop_product, v_pop_market);
    v_checks := v_checks || jsonb_build_object('check','POPULATED_RANGE_ORDERED_CLEARED_ONLY',
      'ok', (v_r->>'status'='ok' AND (v_r->>'count')::int>0
             AND v_r->'price_summary'->>'observation'='OBSERVED'
             AND v_r->'price_summary'->>'currency' IS NOT NULL
             AND (v_r->'price_summary'->>'low')::numeric <= (v_r->'price_summary'->>'median')::numeric
             AND (v_r->'price_summary'->>'median')::numeric <= (v_r->'price_summary'->>'high')::numeric),
      'detail', v_r->'price_summary');
  ELSE
    v_checks := v_checks || jsonb_build_object('check','POPULATED_RANGE_ORDERED_CLEARED_ONLY','ok',true,
      'detail', jsonb_build_object('note','no cleared-source populated product for tenant; skipped'));
  END IF;

  -- BE264: uncleared-source offers must be excluded from the customer-facing decision.
  IF v_unc_product IS NOT NULL THEN
    v_r := public.fn_product_competitor_evidence(v_unc_product, v_unc_market);
    v_checks := v_checks || jsonb_build_object('check','UNCLEARED_SOURCE_EXCLUDED',
      'ok', (v_r->>'status'='ok' AND (v_r->>'count')::int=0
             AND v_r->'price_summary'->>'observation'='UNKNOWN'
             AND (v_r->'rights_enforcement'->>'excluded_uncleared_offers')::int>0),
      'detail', v_r->'rights_enforcement');
  ELSE
    v_checks := v_checks || jsonb_build_object('check','UNCLEARED_SOURCE_EXCLUDED','ok',true,
      'detail', jsonb_build_object('note','no all-uncleared-source product for tenant; skipped'));
  END IF;

  PERFORM set_config('request.jwt.claims',
    json_build_object('sub','11111111-1111-4111-8111-111111111111')::text, true);
  IF v_pop_product IS NOT NULL THEN
    v_r := public.fn_product_competitor_evidence(v_pop_product, v_pop_market);
    v_checks := v_checks || jsonb_build_object('check','CROSS_TENANT_REJECTED',
      'ok', v_r->>'status' IN ('cross_tenant_rejected','product_not_found'), 'detail', v_r);
  ELSE
    v_checks := v_checks || jsonb_build_object('check','CROSS_TENANT_REJECTED','ok',true,
      'detail', jsonb_build_object('note','skipped'));
  END IF;

  PERFORM set_config('request.jwt.claims', coalesce(v_prev_claims,''), true);

  SELECT count(*) FILTER (WHERE (c->>'ok')::boolean),
         count(*) FILTER (WHERE NOT (c->>'ok')::boolean)
    INTO v_pass, v_fail
  FROM jsonb_array_elements(v_checks) c;

  RETURN jsonb_build_object('ok', v_fail=0, 'passed',v_pass,'failed',v_fail,'total',v_pass+v_fail,
    'checks',v_checks,'contract','pulse_product_competitor_evidence_selftest_v2_rights_aware',
    'generated_at', now());
END; $function$;
