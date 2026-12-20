-- mig_541_be670_secure_subscriber_wrappers.sql
-- BE670 Package H.01 §2 — Secure subscriber-facing API wrappers for the completed LEAN/EXT readers.
--
-- The LEAN/EXT readers built in Packages D–G are explicit-tenant SECURITY DEFINER functions locked to
-- service_role only (Packages E/F). The frontend (authenticated members) cannot call them directly.
-- These fn_own_* wrappers are the ONLY authenticated path. Each wrapper:
--   * derives the tenant identity from auth.uid() (never from a supplied identifier) — so a caller can
--     only ever read their OWN tenant's data; cross-tenant access through supplied ids is impossible;
--   * enforces authenticated, approved founding-member access (member.account_status = 'active');
--   * validates any selected country against the supported market universe (fn_is_supported_market);
--   * enforces product ownership/visibility (fn_discovery_product_hidden), reusing the canonical pattern;
--   * preserves the internal reader's own status/rights/release controls and expenditure locks (the
--     readers are planning-only and authorise no expenditure or commercial execution);
--   * never exposes service_role credentials (SECURITY DEFINER owned by postgres; FE calls as authenticated);
--   * wraps internal failures as a neutral temporary_failure (no internal detail leak).
-- Raw internal readers remain service_role-only; direct authenticated execution of them stays blocked.
-- No new capability, scoring, or commercial gate is introduced — these only expose existing readers.
--
-- Data tenancy confirmed: genuine product/evaluation/saved-product rows are keyed by auth_user_id
-- (auth.uid()); tenant = auth.uid() matches the data and the canonical fn_ecommerce_product_intelligence.

-- Helper note: membership gate is inlined per wrapper (EXISTS active member) to stay fail-closed.

-- 1. LEAN.01 progressive screening
CREATE OR REPLACE FUNCTION public.fn_own_progressive_screen(p_product uuid, p_country text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_c text := upper(nullif(btrim(coalesce(p_country,'')),''));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF v_c IS NULL OR NOT public.fn_is_supported_market(v_c) THEN RETURN jsonb_build_object('status','unsupported_market'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  RETURN public.fn_progressive_product_screen(v_uid, p_product, v_c) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 2. LEAN.02 lifecycle
CREATE OR REPLACE FUNCTION public.fn_own_product_lifecycle(p_product uuid, p_market text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF v_c IS NULL OR NOT public.fn_is_supported_market(v_c) THEN RETURN jsonb_build_object('status','unsupported_market'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  RETURN public.fn_product_lifecycle_state(v_uid, p_product, v_c) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 3. LEAN.03 demand & competition
CREATE OR REPLACE FUNCTION public.fn_own_market_demand_competition(p_product uuid, p_market text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF v_c IS NULL OR NOT public.fn_is_supported_market(v_c) THEN RETURN jsonb_build_object('status','unsupported_market'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  RETURN public.fn_market_demand_competition_assessment(v_uid, p_product, v_c) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 4. EXT.03 supplier risk
CREATE OR REPLACE FUNCTION public.fn_own_supplier_risk(p_product uuid, p_market text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF v_c IS NULL OR NOT public.fn_is_supported_market(v_c) THEN RETURN jsonb_build_object('status','unsupported_market'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  RETURN public.fn_supplier_risk_intelligence(v_uid, p_product, v_c) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 5. EXT.08 profitability simulator (hypothetical overrides passed through; writes nothing)
CREATE OR REPLACE FUNCTION public.fn_own_profitability_simulator(p_product uuid, p_market text, p_overrides jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF v_c IS NULL OR NOT public.fn_is_supported_market(v_c) THEN RETURN jsonb_build_object('status','unsupported_market'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  RETURN public.fn_profitability_simulator(v_uid, p_product, v_c, coalesce(p_overrides,'{}'::jsonb)) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 6. LEAN.05/06 profitability scenarios (verified wrapper; default empty assumption inputs)
CREATE OR REPLACE FUNCTION public.fn_own_profit_scenarios(p_product uuid, p_market text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF v_c IS NULL OR NOT public.fn_is_supported_market(v_c) THEN RETURN jsonb_build_object('status','unsupported_market'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  RETURN public.fn_profit_scenarios(v_uid, p_product, v_c, '{}'::jsonb, '{}'::jsonb, '[]'::jsonb, '{}'::jsonb, false, now()) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 7. EXT.04 product test budget planner (hypothetical; authorises nothing)
CREATE OR REPLACE FUNCTION public.fn_own_test_budget_planner(p_product uuid, p_market text, p_assumptions jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF v_c IS NULL OR NOT public.fn_is_supported_market(v_c) THEN RETURN jsonb_build_object('status','unsupported_market'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  RETURN public.fn_product_test_budget_planner(v_uid, p_product, v_c, coalesce(p_assumptions,'{}'::jsonb)) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 8. EXT.01 international expansion (per-market; validates supplied countries)
CREATE OR REPLACE FUNCTION public.fn_own_international_expansion(p_product uuid, p_countries text[] DEFAULT NULL, p_include_research boolean DEFAULT true, p_include_economics boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_bad text;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  IF p_countries IS NOT NULL THEN
    SELECT x INTO v_bad FROM unnest(p_countries) x WHERE NOT public.fn_is_supported_market(x) LIMIT 1;
    IF v_bad IS NOT NULL THEN RETURN jsonb_build_object('status','unsupported_market','market',v_bad); END IF;
  END IF;
  RETURN public.fn_international_expansion_intelligence(v_uid, p_product, p_countries, coalesce(p_include_research,true), coalesce(p_include_economics,false)) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 9. EXT.06 seasonal
CREATE OR REPLACE FUNCTION public.fn_own_product_seasonal(p_product uuid, p_market text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF v_c IS NULL OR NOT public.fn_is_supported_market(v_c) THEN RETURN jsonb_build_object('status','unsupported_market'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  RETURN public.fn_product_seasonal_intelligence(v_uid, p_product, v_c) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 10. LEAN.08 research next action (planning only; triggers no paid execution)
CREATE OR REPLACE FUNCTION public.fn_own_research_next_action(p_product uuid, p_market text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid(); v_c text := upper(nullif(btrim(coalesce(p_market,'')),''));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  IF v_c IS NULL OR NOT public.fn_is_supported_market(v_c) THEN RETURN jsonb_build_object('status','unsupported_market'); END IF;
  IF public.fn_discovery_product_hidden(v_uid, p_product) THEN RETURN jsonb_build_object('status','not_found'); END IF;
  RETURN public.fn_research_next_action(v_uid, p_product, v_c) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- 11. EXT.07 portfolio (own saved products only; no caller-supplied product list -> cross-tenant safe)
CREATE OR REPLACE FUNCTION public.fn_own_product_portfolio(p_budget jsonb DEFAULT NULL, p_include_economics boolean DEFAULT false, p_include_seasonal boolean DEFAULT false)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.member m WHERE m.auth_user_id=v_uid AND m.account_status='active') THEN
    RETURN jsonb_build_object('status','not_authorized','reason','active_membership_required'); END IF;
  RETURN public.fn_product_portfolio_intelligence(v_uid, NULL, p_budget, coalesce(p_include_economics,false), coalesce(p_include_seasonal,false), 25) || jsonb_build_object('authorized', true, 'subscriber_wrapper','pulse_own_v1');
EXCEPTION WHEN OTHERS THEN RETURN jsonb_build_object('status','temporary_failure'); END; $fn$;

-- Grants: authenticated members (gated inside) + service_role; never anon/PUBLIC.
DO $grants$
DECLARE s text;
BEGIN
  FOREACH s IN ARRAY ARRAY[
    'public.fn_own_progressive_screen(uuid,text)',
    'public.fn_own_product_lifecycle(uuid,text)',
    'public.fn_own_market_demand_competition(uuid,text)',
    'public.fn_own_supplier_risk(uuid,text)',
    'public.fn_own_profitability_simulator(uuid,text,jsonb)',
    'public.fn_own_profit_scenarios(uuid,text)',
    'public.fn_own_test_budget_planner(uuid,text,jsonb)',
    'public.fn_own_international_expansion(uuid,text[],boolean,boolean)',
    'public.fn_own_product_seasonal(uuid,text)',
    'public.fn_own_research_next_action(uuid,text)',
    'public.fn_own_product_portfolio(jsonb,boolean,boolean)'
  ] LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon;', s);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated, service_role;', s);
  END LOOP;
END $grants$;
