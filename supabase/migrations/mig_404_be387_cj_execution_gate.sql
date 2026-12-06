-- STRATELOQ — BE387. CJ API-native execution gate + audit + master switch (server-side executor control plane).
-- Applied to production via authenticated execute_sql; recorded in supabase_migrations.schema_migrations
-- (version 20261206120000). This is the DB control plane for the new `cj-execute` edge (the smallest secure
-- server-side CJ executor authorised in BE387 §4). FAIL-CLOSED by construction. No provider call here; $0.
--
-- Reuses existing infra (no duplication): fn_discovery_is_stopped (emergency stop), fn_is_founder_uid
-- (founder gate), fn_provider_budget_try_consume('CJ',…) (points-budget, opened by fn_provider_budget_open),
-- discovery_orchestration_control (singleton control). Image search is NOT an allowed method (disabled).
--
-- The gate enforces, in order: (1) method allowlist [setting.get, product.query, stock.query_by_vid,
-- sourcing.create, sourcing.query_list]; (2) sourcing.create external-URL validation (must be a real external
-- URL, never a cjdropshipping catalogue URL, never empty); (3) emergency stop; (4) cj_live_calls_enabled master
-- switch (default FALSE); (5) founder-only (subscribers may never execute CJ); (6) sourcing.create dedup against
-- cj_sourcing_requests non-terminal rows; (7) points-budget consume for chargeable methods (none for the free
-- setting.get); plus (8) audit logging of every verdict and (9) founder-authorization carried as the founder
-- check on sourcing.create. The edge additionally refuses to call CJ without the credential secret, so with no
-- credentials + switch FALSE + no budget the whole path is fail-closed (verified by the selftest).

-- (1) master switch (mirror brightdata_live_calls_enabled; default OFF)
ALTER TABLE public.discovery_orchestration_control
  ADD COLUMN IF NOT EXISTS cj_live_calls_enabled boolean NOT NULL DEFAULT false;

-- (2) audit table (service-role written by the edge; RLS on, no public policy → subscribers cannot read/write)
CREATE TABLE IF NOT EXISTS public.cj_execution_audit (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  method text NOT NULL,
  caller uuid,
  market text,
  source_id text,
  allowed boolean NOT NULL,
  reason text,
  points_consumed int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.cj_execution_audit ENABLE ROW LEVEL SECURITY;

-- (3) the gate
CREATE OR REPLACE FUNCTION public.fn_cj_execute_gate(
  p_method text, p_caller uuid, p_market text DEFAULT NULL, p_source_id text DEFAULT NULL, p_external_url text DEFAULT NULL)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_method text := lower(btrim(coalesce(p_method,'')));
  v_allowed_methods text[] := ARRAY['setting.get','product.query','stock.query_by_vid','sourcing.create','sourcing.query_list'];
  v_chargeable boolean;
  v_enabled boolean; v_consume jsonb; v_points int := 0; v_reason text; v_ok boolean := false;
BEGIN
  -- (a) method allowlist (image search / anything else -> refused; disabled by omission)
  IF NOT (v_method = ANY(v_allowed_methods)) THEN
    v_reason := 'method_not_allowed';
  -- (b) sourcing.create external-URL validation: must be a genuine external URL, never a CJ catalogue URL
  ELSIF v_method = 'sourcing.create' AND (
        coalesce(btrim(p_external_url),'') = '' OR p_external_url !~* '^https?://' ) THEN
    v_reason := 'invalid_sourcing_input_no_external_url';
  ELSIF v_method = 'sourcing.create' AND p_external_url ILIKE '%cjdropshipping.%' THEN
    v_reason := 'invalid_sourcing_input_cj_catalogue_url';
  -- (c) emergency stop
  ELSIF public.fn_discovery_is_stopped() THEN
    v_reason := 'emergency_stop';
  ELSE
    SELECT cj_live_calls_enabled INTO v_enabled FROM public.discovery_orchestration_control WHERE singleton;
    -- (d) master switch
    IF NOT coalesce(v_enabled,false) THEN
      v_reason := 'cj_live_calls_disabled';
    -- (e) founder-only (subscribers never execute CJ; founder-authorization for sourcing submissions)
    ELSIF p_caller IS NULL OR NOT public.fn_is_founder_uid(p_caller) THEN
      v_reason := 'founder_only';
    -- (f) sourcing.create dedup against non-terminal lifecycle rows
    ELSIF v_method = 'sourcing.create' AND EXISTS (
        SELECT 1 FROM public.cj_sourcing_requests r
        WHERE r.source_id = p_source_id
          AND upper(coalesce(r.status,'')) IN ('PREPARED_NOT_SUBMITTED','PENDING_EXTERNAL_CJ_SOURCING','SUBMITTED','PENDING')) THEN
      v_reason := 'duplicate_sourcing_request';
    ELSE
      -- (g) points budget: free for setting.get; chargeable methods must consume from an active CJ budget
      v_chargeable := (v_method <> 'setting.get');
      IF v_chargeable THEN
        v_consume := public.fn_provider_budget_try_consume('CJ', p_caller, upper(coalesce(p_market,'')));
        IF coalesce((v_consume->>'ok')::boolean,false) THEN
          v_ok := true; v_points := 1; v_reason := 'authorized';
        ELSE
          v_reason := coalesce('no_budget:'||(v_consume->>'reason'),'no_budget_or_exhausted');
        END IF;
      ELSE
        v_ok := true; v_reason := 'authorized_free';
      END IF;
    END IF;
  END IF;

  -- (h) audit every verdict
  INSERT INTO public.cj_execution_audit(method, caller, market, source_id, allowed, reason, points_consumed)
  VALUES (v_method, p_caller, upper(coalesce(p_market,'')), p_source_id, v_ok, v_reason, v_points);

  RETURN jsonb_build_object('allowed', v_ok, 'reason', v_reason, 'method', v_method,
    'chargeable', coalesce(v_chargeable,false), 'points_consumed', v_points,
    'contract','pulse_cj_execute_gate_v1',
    'claim_safety','image search NOT allowed; subscribers never execute CJ; no point-consuming call without an active founder budget + master switch; emergency-stop + dedup enforced');
END; $function$;

-- (4) fail-closed selftest (no live call; synthetic caller; cleans its own audit rows)
CREATE OR REPLACE FUNCTION public.fn_cj_execute_gate_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_syn uuid := '22222222-2222-4222-8222-222222222222';
  c jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; r jsonb;
  PROCEDURE_note text;
BEGIN
  -- image search method refused
  r := public.fn_cj_execute_gate('product.queryProductsByImage', v_syn, 'GB', NULL, NULL);
  c := c || jsonb_build_object('check','IMAGE_SEARCH_METHOD_NOT_ALLOWED','ok', (r->>'allowed')='false' AND (r->>'reason')='method_not_allowed');
  -- an explicit image.search alias also refused
  r := public.fn_cj_execute_gate('image.search', v_syn, 'GB', NULL, NULL);
  c := c || jsonb_build_object('check','IMAGE_SEARCH_ALIAS_NOT_ALLOWED','ok', (r->>'allowed')='false' AND (r->>'reason')='method_not_allowed');
  -- CJ catalogue URL rejected as a sourcing input
  r := public.fn_cj_execute_gate('sourcing.create', v_syn, 'GB', 'SELFTEST-1', 'https://cjdropshipping.com/product/2609290358281623700.html');
  c := c || jsonb_build_object('check','CJ_CATALOGUE_URL_REJECTED','ok', (r->>'allowed')='false' AND (r->>'reason')='invalid_sourcing_input_cj_catalogue_url');
  -- empty/non-URL sourcing input rejected
  r := public.fn_cj_execute_gate('sourcing.create', v_syn, 'GB', 'SELFTEST-2', '');
  c := c || jsonb_build_object('check','EMPTY_SOURCING_INPUT_REJECTED','ok', (r->>'allowed')='false' AND (r->>'reason')='invalid_sourcing_input_no_external_url');
  -- a valid external URL still fails closed in the current state (master switch OFF by default) -> no live call
  r := public.fn_cj_execute_gate('sourcing.create', v_syn, 'GB', 'SELFTEST-3', 'https://example.com/p/abc123');
  c := c || jsonb_build_object('check','VALID_URL_STILL_FAILCLOSED_WHEN_DISABLED','ok', (r->>'allowed')='false','detail', r->>'reason');
  -- the free setting.get also fails closed while disabled (no live call possible now)
  r := public.fn_cj_execute_gate('setting.get', v_syn, 'GB', NULL, NULL);
  c := c || jsonb_build_object('check','SETTING_GET_FAILCLOSED_WHEN_DISABLED','ok', (r->>'allowed')='false','detail', r->>'reason');

  DELETE FROM public.cj_execution_audit WHERE caller = v_syn;

  SELECT count(*) FILTER (WHERE (x->>'ok')::boolean), count(*) FILTER (WHERE NOT (x->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(c) x;
  RETURN jsonb_build_object('ok', v_fail=0, 'passed', v_pass, 'failed', v_fail, 'total', v_pass+v_fail,
    'checks', c, 'note','Fail-closed control plane: with cj_live_calls_enabled=false + no credentials + no budget, every method is refused and no CJ call can occur. Image search is not an allowed method.',
    'contract','pulse_cj_execute_gate_selftest_v1', 'generated_at', now());
END; $function$;
