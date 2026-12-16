-- mig_496_dfsmax_amazon_clickstream_trends_wiring
-- DFS-MAX (2026-12-16): extend the DataForSEO spend chokepoint to the genuinely-unused
-- Amazon (Labs + Merchant), Clickstream and Trends endpoint families — FAIL-CLOSED, ADDITIVE ONLY.
--
-- This migration adds new provider codes and operation costs. It does NOT:
--   * change research_budget_config.enabled (stays FALSE => no spend possible),
--   * open any provider_call_budget,
--   * clear any display right (every new catalogue_source_rights row is display_derived_cleared=false),
--   * weaken any existing gate (allowlists/costs/metered-list are only EXTENDED).
--
-- Fail-closed invariants preserved:
--   1) New providers are added to BOTH pilot authorisers' allowlists AND to the metered list in
--      fn_provider_budget_try_consume. If a provider is metered but has no approved budget, the paid
--      call is refused ('no_budget_fail_closed'). Omitting a provider from the metered list would make
--      it fail-OPEN; all four new codes are added here.
--   2) fn_dataforseo_operation_projected_micro returns a worst-case upper bound per op. For the
--      keyword-bounded ops (AMAZON_BULK_SEARCH_VOLUME, CLICKSTREAM_BULK_SEARCH_VOLUME, TRENDS_EXPLORE)
--      the cost is computed at the keyword cap the edge executor enforces, so projected >= actual.
--   3) The combined monthly ceiling (fn_dataforseo_merchant_month_spend_micro) already sums ALL
--      dispatch rows for the tenant this month regardless of provider, so new providers auto-count.
--
-- Rights posture (Task 6): Clickstream, Amazon Labs, Amazon Merchant (and Trends) are registered as
-- SEPARATE source-rights rows, analyse_cleared=true (internal derived analytics only, consistent with
-- the existing DATAFORSEO/DATAFORSEO_MERCHANT rows), display_derived_cleared=false (NOT subscriber-facing
-- until rights are documented). Provenance: DFS-MAX 2026-12-16 review of public DataForSEO ToS + API docs
-- (derived analytics permitted; raw redistribution prohibited; upstream Amazon/Google passed through under
-- DataForSEO §7.2 indemnity and NOT licensed to us; no customer data-retention deadline).

BEGIN;

-- ---------------------------------------------------------------------------
-- 1) Projected worst-case cost per operation (IMMUTABLE, op-code only).
--    Existing Google Ads / Google Merchant ops are preserved verbatim.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_dataforseo_operation_projected_micro(p_operation_code text)
 RETURNS bigint
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $fn$
  SELECT CASE upper(btrim(coalesce(p_operation_code,'')))
    -- ===== existing Google Ads / Google Merchant ops (unchanged) =====
    WHEN 'MERCHANT_PRODUCTS'  THEN 75000   -- $0.075 worst-case per task (Merchant)
    WHEN 'SEARCH_VOLUME'      THEN 60000   -- $0.06 Google Ads Search Volume STANDARD task_post (<=1000 keywords)
    WHEN 'SEARCH_VOLUME_LIVE' THEN 90000   -- $0.09 Google Ads Search Volume /live PRIORITY endpoint
    WHEN 'SELLERS'            THEN 10000   -- $0.01 worst-case

    -- ===== DFS-MAX 2026-12-16: Amazon Labs (DataForSEO in-house DB; $0.012/task + $0.00012/item) =====
    -- Keyword-bounded (edge caps at 200 kw): 0.012 + 200*0.00012 = $0.036
    WHEN 'AMAZON_BULK_SEARCH_VOLUME'           THEN 36000
    -- Item-heavy Labs endpoints (US + EG/SA/AE only); worst-case upper bound, exceeds current per-run cap by design
    WHEN 'AMAZON_PRODUCT_COMPETITORS'          THEN 140000
    WHEN 'AMAZON_RANKED_KEYWORDS'              THEN 140000
    WHEN 'AMAZON_PRODUCT_RANK_OVERVIEW'        THEN 140000
    WHEN 'AMAZON_PRODUCT_KEYWORD_INTERSECTION' THEN 140000

    -- ===== Amazon Merchant (live crawl); Products/Sellers $0.0033, ASIN $0.005; conservative upper bound =====
    WHEN 'AMAZON_MERCHANT_PRODUCTS'            THEN 15000   -- $0.015 (depth headroom)
    WHEN 'AMAZON_MERCHANT_SELLERS'             THEN 15000
    WHEN 'AMAZON_MERCHANT_ASIN'                THEN 15000

    -- ===== Clickstream (independent panel) =====
    -- bulk: $0.012/task + $0.00012/item, edge caps at 200 kw => $0.036
    WHEN 'CLICKSTREAM_BULK_SEARCH_VOLUME'      THEN 36000
    -- global aggregate: $0.18/task flat; exceeds current per-run cap by design (explicit raise required)
    WHEN 'CLICKSTREAM_GLOBAL_SEARCH_VOLUME'    THEN 200000

    -- ===== Trends (proprietary DB); $0.0012/task (<=5 kw), edge caps at 5 kw =====
    WHEN 'TRENDS_EXPLORE'                      THEN 3000    -- $0.003 upper bound

    ELSE 100000 END::bigint;                   -- fail-safe high default for any unknown op
$fn$;

-- ---------------------------------------------------------------------------
-- 2) Provider metered-list extension (fail-closed): the four new DataForSEO
--    families MUST be metered, else they would fall through to 'no_budget_unenforced'.
--    Only the v_metered list changes; all budget logic is preserved verbatim.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_provider_budget_try_consume(p_provider text, p_user_id uuid, p_market text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $fn$
DECLARE
  v_prov text := upper(btrim(coalesce(p_provider,'')));
  v_mkt text := nullif(upper(btrim(coalesce(p_market,''))),'');
  v_metered boolean; v_id uuid; v_rem int; v_active_market boolean; v_active_any boolean;
BEGIN
  IF v_prov='' OR p_user_id IS NULL THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','missing_args'); END IF;
  v_metered := v_prov IN ('FASTMOSS','KALODATA','DATAFORSEO','DATAFORSEO_MERCHANT','DATAFORSEO_SEARCH_VOLUME','DATAFORSEO_SELLERS',
    'DATAFORSEO_AMAZON_LABS','DATAFORSEO_AMAZON_MERCHANT','DATAFORSEO_CLICKSTREAM','DATAFORSEO_TRENDS',
    'BRIGHTDATA','BRIGHTDATA_ECOMMERCE','BRIGHTDATA_SERP');
  IF v_metered AND v_mkt IS NULL THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','market_required',
      'note','metered provider budget consumption requires an explicit market'); END IF;
  UPDATE public.provider_call_budget b
     SET consumed_calls = b.consumed_calls + 1, last_consumed_at = now()
   WHERE b.id = (
     SELECT id FROM public.provider_call_budget
      WHERE provider=v_prov AND user_id=p_user_id AND active
        AND (expires_at IS NULL OR expires_at > now())
        AND consumed_calls < max_calls
        AND (v_mkt IS NULL OR market = v_mkt OR market IS NULL)
      ORDER BY (market = v_mkt) DESC NULLS LAST, created_at DESC
      LIMIT 1 FOR UPDATE)
  RETURNING b.id, (b.max_calls - b.consumed_calls) INTO v_id, v_rem;
  IF v_id IS NOT NULL THEN
    INSERT INTO public.provider_call_ledger(provider,user_id,market,budget_id,enforced,detail)
    VALUES (v_prov, p_user_id, v_mkt, v_id, true,
      jsonb_build_object('origin','budget_consume','stage','budget_consume','dispatch_proven',false,
        'source','live','remaining',v_rem,'consumed_at',now(),'contract','pulse_provider_call_ledger_v2',
        'note','budget consumption event; not proof of external execution (see per-provider audit for dispatch/outcome/points)'));
    RETURN jsonb_build_object('allowed',true,'enforced',true,'budget_id',v_id,'remaining',v_rem,'market',v_mkt); END IF;
  SELECT EXISTS(SELECT 1 FROM public.provider_call_budget
     WHERE provider=v_prov AND user_id=p_user_id AND active AND (expires_at IS NULL OR expires_at > now())
       AND (v_mkt IS NULL OR market = v_mkt OR market IS NULL)) INTO v_active_market;
  IF v_active_market THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','budget_exceeded',
      'note','active market-matched budget exhausted; refused so approved N can never become N+1 (atomic; retries+concurrency safe)'); END IF;
  SELECT EXISTS(SELECT 1 FROM public.provider_call_budget
     WHERE provider=v_prov AND user_id=p_user_id AND active AND (expires_at IS NULL OR expires_at > now())) INTO v_active_any;
  IF v_active_any THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','wrong_market_no_budget','market',v_mkt,
      'note','an active budget exists for this provider but not for the requested market; paid call refused (fail-closed)'); END IF;
  IF v_metered THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','no_budget_fail_closed',
      'note','metered provider requires an approved budget; paid call refused (fail-closed)'); END IF;
  RETURN jsonb_build_object('allowed',true,'enforced',false,'reason','no_budget_unenforced');
END; $fn$;

-- ---------------------------------------------------------------------------
-- 3) Pilot CONSUME authoriser: extend the provider allowlist only. Every other
--    gate (idempotency, emergency stop, dispatch suppression, enabled master
--    switch, market, per-run cap, monthly ceiling, atomic budget consume) is
--    preserved verbatim.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_dataforseo_pilot_consume(p_user_id uuid, p_market text, p_operation_code text, p_provider_code text, p_request jsonb, p_idempotency_key text, p_keyword text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $fn$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_op  text := upper(btrim(coalesce(p_operation_code,'')));
  v_prov text := upper(btrim(coalesce(p_provider_code,'')));
  v_proj bigint := public.fn_dataforseo_operation_projected_micro(v_op);
  c record; v_budget jsonb; d record; v_claimed text; v_month bigint;
BEGIN
  IF p_idempotency_key IS NULL THEN RETURN jsonb_build_object('authorized',false,'reason','IDEMPOTENCY_KEY_REQUIRED'); END IF;
  -- replay (exactly-once)
  SELECT * INTO d FROM public.dataforseo_merchant_dispatch WHERE idempotency_key=p_idempotency_key;
  IF FOUND THEN
    IF d.status='CONSUMED' THEN
      RETURN jsonb_build_object('authorized',true,'idempotent_replay',true,'reason','RESUME',
        'budget',jsonb_build_object('budget_id',d.budget_id),'request',p_request,'idempotency_key',p_idempotency_key,
        'operation_code',v_op,'provider_code',v_prov,'projected_cost_micro',v_proj,'status',d.status);
    ELSIF d.status IN ('SUBMITTING','SUBMITTED','INGESTED') THEN
      RETURN jsonb_build_object('authorized',false,'reason','ALREADY_SUBMITTED','idempotency_key',p_idempotency_key,
        'task_id',d.task_id,'status',d.status,'note','a paid DataForSEO task was already submitted for this key; do not resubmit');
    ELSIF d.status='CLAIMED' THEN
      RETURN jsonb_build_object('authorized',false,'reason','DUPLICATE_IN_PROGRESS','idempotency_key',p_idempotency_key);
    ELSE
      DELETE FROM public.dataforseo_merchant_dispatch WHERE idempotency_key=p_idempotency_key AND status IN ('FAILED','REFUNDED');
    END IF;
  END IF;
  -- emergency stop + tenant dispatch suppression
  IF public.fn_discovery_is_stopped() THEN RETURN jsonb_build_object('authorized',false,'reason','EMERGENCY_STOP'); END IF;
  IF public.fn_dispatch_suppressed(p_user_id) THEN RETURN jsonb_build_object('authorized',false,'reason','DISPATCH_SUPPRESSED'); END IF;
  IF v_prov NOT IN ('DATAFORSEO_MERCHANT','DATAFORSEO_SEARCH_VOLUME','DATAFORSEO_SELLERS',
      'DATAFORSEO_AMAZON_LABS','DATAFORSEO_AMAZON_MERCHANT','DATAFORSEO_CLICKSTREAM','DATAFORSEO_TRENDS') THEN
    RETURN jsonb_build_object('authorized',false,'reason','UNKNOWN_PROVIDER','provider_code',v_prov); END IF;
  -- research budget config (paid master switch + market + per-run cap)
  SELECT enabled, per_run_cap_micro, per_run_worstcase_micro, monthly_cap_micro, authorized_market INTO c
    FROM public.research_budget_config LIMIT 1;
  IF c IS NULL OR NOT coalesce(c.enabled,false) THEN
    RETURN jsonb_build_object('authorized',false,'reason','PAID_DISABLED','enforced',true,'operation_code',v_op,'would_send',p_request); END IF;
  IF c.authorized_market IS NOT NULL AND upper(c.authorized_market) <> v_mkt THEN
    RETURN jsonb_build_object('authorized',false,'reason','MARKET_NOT_AUTHORIZED','authorized_market',c.authorized_market,'requested',v_mkt); END IF;
  IF coalesce(c.per_run_cap_micro,0) <= 0 OR v_proj > coalesce(c.per_run_cap_micro,0) THEN
    RETURN jsonb_build_object('authorized',false,'reason','OVER_PER_RUN_CAP','per_run_cap_micro',c.per_run_cap_micro,'operation_projected_micro',v_proj); END IF;
  -- COMBINED month spend ceiling across all operations (shared ledger)
  v_month := public.fn_dataforseo_merchant_month_spend_micro(p_user_id);
  IF v_month + v_proj > coalesce(c.monthly_cap_micro,0) THEN
    RETURN jsonb_build_object('authorized',false,'reason','SPEND_CEILING_MONTH','month_spend_micro',v_month,
      'operation_projected_micro',v_proj,'monthly_cap_micro',c.monthly_cap_micro); END IF;
  -- claim idempotency key (race-safe)
  INSERT INTO public.dataforseo_merchant_dispatch(idempotency_key,tenant_id,market,source,keyword,status,operation_code,provider_code)
  VALUES (p_idempotency_key, p_user_id, v_mkt, lower(v_op), p_keyword, 'CLAIMED', v_op, v_prov)
  ON CONFLICT (idempotency_key) DO NOTHING RETURNING idempotency_key INTO v_claimed;
  IF v_claimed IS NULL THEN RETURN jsonb_build_object('authorized',false,'reason','DUPLICATE_IN_PROGRESS','idempotency_key',p_idempotency_key); END IF;
  -- atomic provider budget consume
  v_budget := public.fn_provider_budget_try_consume(v_prov, p_user_id, v_mkt);
  IF NOT coalesce((v_budget->>'allowed')::boolean,false) THEN
    DELETE FROM public.dataforseo_merchant_dispatch WHERE idempotency_key=p_idempotency_key AND status='CLAIMED';
    RETURN jsonb_build_object('authorized',false,'reason','CALL_BUDGET_BLOCKED','budget',v_budget,'would_send',p_request); END IF;
  UPDATE public.dataforseo_merchant_dispatch
     SET status='CONSUMED', budget_id=nullif(v_budget->>'budget_id','')::uuid, projected_cost_micro=v_proj, updated_at=now()
   WHERE idempotency_key=p_idempotency_key;
  RETURN jsonb_build_object('authorized',true,'reason','AUTHORIZED','enforced',true,'market',v_mkt,
    'operation_code',v_op,'provider_code',v_prov,'budget',v_budget,'request',p_request,'idempotency_key',p_idempotency_key,
    'month_spend_micro',v_month,'projected_cost_micro',v_proj,'monthly_cap_micro',c.monthly_cap_micro);
END; $fn$;

-- ---------------------------------------------------------------------------
-- 4) Pilot PREAUTHORIZE (free read-only probe): extend the provider allowlist only.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_dataforseo_pilot_preauthorize(p_user_id uuid, p_market text, p_operation_code text, p_provider_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $fn$
DECLARE
  v_mkt  text := upper(btrim(coalesce(p_market,'')));
  v_op   text := upper(btrim(coalesce(p_operation_code,'')));
  v_prov text := upper(btrim(coalesce(p_provider_code,'')));
  v_proj bigint := public.fn_dataforseo_operation_projected_micro(v_op);
  v_tenant uuid := coalesce(p_user_id, public.fn_global_intelligence_uid());
  c record; v_month bigint; v_has_budget boolean;
BEGIN
  -- Pure read: evaluates the same gates as fn_dataforseo_pilot_consume WITHOUT claiming the
  -- idempotency key or incrementing the provider budget. Used for the edge executor's probe
  -- path and for pre-dispatch projected-cost verification. It never authorises spend by itself.
  IF public.fn_discovery_is_stopped() THEN
    RETURN jsonb_build_object('authorized_preview',false,'reason','EMERGENCY_STOP','projected_cost_micro',v_proj); END IF;
  IF public.fn_dispatch_suppressed(v_tenant) THEN
    RETURN jsonb_build_object('authorized_preview',false,'reason','DISPATCH_SUPPRESSED','projected_cost_micro',v_proj); END IF;
  IF v_prov NOT IN ('DATAFORSEO_MERCHANT','DATAFORSEO_SEARCH_VOLUME','DATAFORSEO_SELLERS',
      'DATAFORSEO_AMAZON_LABS','DATAFORSEO_AMAZON_MERCHANT','DATAFORSEO_CLICKSTREAM','DATAFORSEO_TRENDS') THEN
    RETURN jsonb_build_object('authorized_preview',false,'reason','UNKNOWN_PROVIDER','provider_code',v_prov,'projected_cost_micro',v_proj); END IF;
  SELECT enabled, per_run_cap_micro, monthly_cap_micro, authorized_market INTO c
    FROM public.research_budget_config LIMIT 1;
  IF c IS NULL OR NOT coalesce(c.enabled,false) THEN
    RETURN jsonb_build_object('authorized_preview',false,'reason','PAID_DISABLED','enforced',true,'projected_cost_micro',v_proj); END IF;
  IF c.authorized_market IS NOT NULL AND upper(c.authorized_market) <> v_mkt THEN
    RETURN jsonb_build_object('authorized_preview',false,'reason','MARKET_NOT_AUTHORIZED','authorized_market',c.authorized_market,'requested',v_mkt,'projected_cost_micro',v_proj); END IF;
  IF coalesce(c.per_run_cap_micro,0) <= 0 OR v_proj > coalesce(c.per_run_cap_micro,0) THEN
    RETURN jsonb_build_object('authorized_preview',false,'reason','OVER_PER_RUN_CAP','per_run_cap_micro',c.per_run_cap_micro,'operation_projected_micro',v_proj); END IF;
  v_month := public.fn_dataforseo_merchant_month_spend_micro(v_tenant);
  IF v_month + v_proj > coalesce(c.monthly_cap_micro,0) THEN
    RETURN jsonb_build_object('authorized_preview',false,'reason','SPEND_CEILING_MONTH','month_spend_micro',v_month,'operation_projected_micro',v_proj,'monthly_cap_micro',c.monthly_cap_micro); END IF;
  SELECT EXISTS(SELECT 1 FROM public.provider_call_budget
     WHERE provider=v_prov AND user_id=v_tenant AND active
       AND (expires_at IS NULL OR expires_at > now())
       AND consumed_calls < max_calls
       AND (v_mkt IS NULL OR market = v_mkt OR market IS NULL)) INTO v_has_budget;
  IF NOT v_has_budget THEN
    RETURN jsonb_build_object('authorized_preview',false,'reason','CALL_BUDGET_BLOCKED','projected_cost_micro',v_proj); END IF;
  RETURN jsonb_build_object('authorized_preview',true,'reason','WOULD_AUTHORIZE','enforced',true,
    'projected_cost_micro',v_proj,'month_spend_micro',v_month,'monthly_cap_micro',c.monthly_cap_micro,'market',v_mkt);
END; $fn$;

-- ---------------------------------------------------------------------------
-- 5) Source-rights rows for the new provider families (Task 6).
--    display_derived_cleared=false => NOT subscriber-facing until rights documented.
-- ---------------------------------------------------------------------------
INSERT INTO public.catalogue_source_rights
  (source_provider, commercial_redistribution_cleared, display_cleared, analyse_cleared,
   display_derived_cleared, display_cache_images_cleared, redistribute_raw_cleared,
   reuse_creative_cleared, candidate_source_enabled, provider_display_grant, commercial_display_active,
   note, rights_evidence, updated_at)
VALUES
  ('DATAFORSEO_AMAZON_LABS', false,false,true, false,false,false, false,false,false,false,
   'DFS-MAX 2026-12-16: Amazon Labs endpoints (bulk_search_volume [16 mkts incl SG], product_competitors/ranked_keywords/rank_overview/keyword_intersection [US+EG/SA/AE]) via DataForSEO in-house DB. Internal derived analytics only; NOT subscriber-facing. Upstream Amazon marketplace IP NOT licensed (passed through under DataForSEO ToS §7.2 indemnity).',
   'DFS-MAX 2026-12-16 review of public DataForSEO ToS + API docs: derived analytics permitted; raw redistribution prohibited; upstream Amazon not licensed; no customer data-retention deadline. Separate from the DATAFORSEO (Google Ads) and DATAFORSEO_MERCHANT (Google Shopping) rows.', now()),
  ('DATAFORSEO_AMAZON_MERCHANT', false,false,true, false,false,false, false,false,false,false,
   'DFS-MAX 2026-12-16: Amazon Merchant live-crawl endpoints (products/sellers/asin). SG support UNKNOWN pending free GET /v3/merchant/amazon/locations. Internal derived analytics only; NOT subscriber-facing. Upstream Amazon marketplace IP NOT licensed (passed through under DataForSEO ToS §7.2 indemnity).',
   'DFS-MAX 2026-12-16 review of public DataForSEO ToS + API docs: live crawl of public Amazon listings; derived analytics permitted; raw redistribution prohibited; upstream not licensed. Distinct from DATAFORSEO_MERCHANT (Google Shopping/Amazon via Merchant batch API).', now()),
  ('DATAFORSEO_CLICKSTREAM', false,false,true, false,false,false, false,false,false,false,
   'DFS-MAX 2026-12-16: Clickstream endpoints (bulk_search_volume, global_search_volume) via DataForSEO independent clickstream panel. Separate demand dimension from Amazon search demand and Kalodata social attention (DO NOT sum). Internal derived analytics only; NOT subscriber-facing.',
   'DFS-MAX 2026-12-16 review of public DataForSEO ToS + API docs: independent panel-derived demand; derived analytics permitted; raw redistribution prohibited; no customer data-retention deadline.', now()),
  ('DATAFORSEO_TRENDS', false,false,true, false,false,false, false,false,false,false,
   'DFS-MAX 2026-12-16: DataForSEO Trends (explore) via proprietary trends DB. Trend-shape demand signal, distinct dimension. Internal derived analytics only; NOT subscriber-facing.',
   'DFS-MAX 2026-12-16 review of public DataForSEO ToS + API docs: proprietary trends DB; derived analytics permitted; raw redistribution prohibited.', now())
ON CONFLICT (source_provider) DO NOTHING;

-- ---------------------------------------------------------------------------
-- 6) Fail-closed wiring selftest (no spend; proves allowlist + metered + costs).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_dfs_amazon_wiring_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $fn$
DECLARE
  v_tenant uuid := public.fn_global_intelligence_uid();
  v_provs text[] := ARRAY['DATAFORSEO_AMAZON_LABS','DATAFORSEO_AMAZON_MERCHANT','DATAFORSEO_CLICKSTREAM','DATAFORSEO_TRENDS'];
  v_prov text; v_res jsonb; v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_total int := 0;
  v_ok boolean; v_reason text;
BEGIN
  -- A) Each new provider is METERED and fail-closed when it has no approved budget.
  FOREACH v_prov IN ARRAY v_provs LOOP
    v_res := public.fn_provider_budget_try_consume(v_prov, v_tenant, 'SG');
    v_ok := (coalesce((v_res->>'allowed')::boolean,true) = false)
            AND (v_res->>'reason' = 'no_budget_fail_closed');
    v_total := v_total + 1; IF v_ok THEN v_pass := v_pass + 1; END IF;
    v_checks := v_checks || jsonb_build_object('check','metered_fail_closed','provider',v_prov,'pass',v_ok,'reason',v_res->>'reason');
  END LOOP;

  -- B) Each new provider is ALLOWLISTED in preauthorize (returns PAID_DISABLED, not UNKNOWN_PROVIDER,
  --    because research_budget_config.enabled is false => allowlist passed, spend still blocked).
  FOREACH v_prov IN ARRAY v_provs LOOP
    v_res := public.fn_dataforseo_pilot_preauthorize(v_tenant, 'SG', 'AMAZON_BULK_SEARCH_VOLUME', v_prov);
    v_reason := v_res->>'reason';
    v_ok := (v_reason IN ('PAID_DISABLED','MARKET_NOT_AUTHORIZED','OVER_PER_RUN_CAP','SPEND_CEILING_MONTH','CALL_BUDGET_BLOCKED'))
            AND v_reason <> 'UNKNOWN_PROVIDER';
    v_total := v_total + 1; IF v_ok THEN v_pass := v_pass + 1; END IF;
    v_checks := v_checks || jsonb_build_object('check','preauth_allowlisted_no_spend','provider',v_prov,'pass',v_ok,'reason',v_reason);
  END LOOP;

  -- C) Keyword-bounded ops are priced <= current per-run cap; expensive ops exceed it (explicit raise required).
  v_total := v_total + 1;
  v_ok := public.fn_dataforseo_operation_projected_micro('AMAZON_BULK_SEARCH_VOLUME') = 36000
          AND public.fn_dataforseo_operation_projected_micro('CLICKSTREAM_BULK_SEARCH_VOLUME') = 36000
          AND public.fn_dataforseo_operation_projected_micro('TRENDS_EXPLORE') = 3000;
  IF v_ok THEN v_pass := v_pass + 1; END IF;
  v_checks := v_checks || jsonb_build_object('check','bounded_op_costs','pass',v_ok);

  v_total := v_total + 1;
  v_ok := public.fn_dataforseo_operation_projected_micro('CLICKSTREAM_GLOBAL_SEARCH_VOLUME') = 200000
          AND public.fn_dataforseo_operation_projected_micro('AMAZON_RANKED_KEYWORDS') = 140000;
  IF v_ok THEN v_pass := v_pass + 1; END IF;
  v_checks := v_checks || jsonb_build_object('check','expensive_op_costs','pass',v_ok);

  -- D) Unknown op still returns the fail-safe default (gate integrity).
  v_total := v_total + 1;
  v_ok := public.fn_dataforseo_operation_projected_micro('NO_SUCH_OP') = 100000;
  IF v_ok THEN v_pass := v_pass + 1; END IF;
  v_checks := v_checks || jsonb_build_object('check','unknown_op_failsafe','pass',v_ok);

  -- E) A genuinely unknown provider is still refused by the allowlist (regression guard).
  v_total := v_total + 1;
  v_res := public.fn_dataforseo_pilot_preauthorize(v_tenant, 'SG', 'AMAZON_BULK_SEARCH_VOLUME', 'CANOPY');
  v_ok := (v_res->>'reason' = 'UNKNOWN_PROVIDER');
  IF v_ok THEN v_pass := v_pass + 1; END IF;
  v_checks := v_checks || jsonb_build_object('check','unknown_provider_refused','pass',v_ok,'reason',v_res->>'reason');

  -- F) Rights rows exist and are NOT subscriber-facing.
  v_total := v_total + 1;
  SELECT (count(*) = 4) INTO v_ok FROM public.catalogue_source_rights
   WHERE source_provider = ANY(v_provs) AND display_derived_cleared = false AND commercial_display_active = false;
  IF v_ok THEN v_pass := v_pass + 1; END IF;
  v_checks := v_checks || jsonb_build_object('check','rights_rows_not_displayed','pass',v_ok);

  RETURN jsonb_build_object('suite','fn_dfs_amazon_wiring_selftest','passed',v_pass,'total',v_total,
    'green',(v_pass=v_total),'checks',v_checks,'as_of',now());
END; $fn$;

COMMIT;
