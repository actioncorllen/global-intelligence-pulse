-- mig_505_be647_fastmoss_broker_retirement.sql
-- =============================================================================
-- BE647 §1 — Permanently verify + harden FastMoss retirement.
-- -----------------------------------------------------------------------------
-- FastMoss was retired 2026-11-20. Verification (BE647) confirmed it is already
-- out of every ACTIVE selection path: catalogue_source_rights.FASTMOSS all FALSE
-- (candidate_source_enabled=false), NOT present in discovery_lane_registry, NO
-- rows in discovery_provider_market_config (orchestrator fm_en=false), 0 rows ever
-- in provider_call_ledger, no cron schedule, fn_product_discovery_lanes carries an
-- explicit "FASTMOSS retired" guard, and its 47 historical products are all
-- TENANT_PRIVATE / founder-owned / 0 GLOBAL_SAFE / 0 published to platform_catalogue
-- (never customer-visible, never adoptable).
--
-- The ONE residual LIVE dispatch vector was fn_invoke_provider_broker, whose
-- allowlist contained exactly one entry — the retired 'fastmoss-product-detail'
-- edge — with default provider 'FASTMOSS'. A non-probe call fails closed on the
-- provider budget, but a probe:true call skipped the budget gate and would still
-- POST to the FastMoss edge. Its only DB reference is fn_preflight_contract_check,
-- which checks the function SIGNATURE only (never invokes it), so neutralizing the
-- body is safe.
--
-- Retirement control applied here: empty the broker allowlist so EVERY slug
-- (including the FastMoss edge, probe or not) is rejected before any dispatch. The
-- edge function itself is retained for audit and is NOT deleted or reconnected. A
-- future authorized provider is re-enabled by adding its slug to the allowlist.
-- Signature is preserved so fn_preflight_contract_check stays green.
-- =============================================================================

CREATE OR REPLACE FUNCTION public.fn_invoke_provider_broker(p_function text, p_payload jsonb, p_user_id uuid, p_market text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_slug  text := lower(btrim(coalesce(p_function,'')));
  v_base  text;
  v_key   text;
  v_token text;
  v_req   bigint;
  v_provider text;
  v_budget jsonb;
BEGIN
  -- BE647 FastMoss retirement: allowlist emptied. The broker's sole prior entry
  -- was the retired 'fastmoss-product-detail' edge; it is no longer dispatchable
  -- (probe or not). Re-enable a future authorized provider by adding its slug.
  IF v_slug NOT IN ('__retired_none__') THEN
    RAISE EXCEPTION 'broker_function_not_allowlisted' USING ERRCODE='22023';
  END IF;
  IF p_user_id IS NULL OR coalesce(btrim(p_market),'')='' OR p_payload IS NULL OR jsonb_typeof(p_payload)<>'object' THEN
    RAISE EXCEPTION 'missing_args' USING ERRCODE='22023';
  END IF;
  SELECT url, secret INTO v_base, v_key
    FROM public.server_integration_config WHERE key='edge_gateway';
  IF coalesce(btrim(v_base),'')='' OR coalesce(btrim(v_key),'')='' THEN
    RAISE EXCEPTION 'edge_gateway_unconfigured' USING ERRCODE='22023';
  END IF;
  IF coalesce((p_payload->>'probe')::boolean,false) IS NOT TRUE THEN
    v_provider := upper(coalesce(nullif(btrim(p_payload->>'provider'),''),'FASTMOSS'));
    v_budget := public.fn_provider_budget_try_consume(v_provider, p_user_id, p_market);
    IF (v_budget->>'allowed') = 'false' THEN
      INSERT INTO public.provider_call_ledger(provider,user_id,market,enforced,detail)
        VALUES (v_provider,p_user_id,upper(btrim(p_market)),true,
          jsonb_build_object('origin','budget_refused','stage','budget_refused','refused',true,
            'reason',v_budget->>'reason','mode',p_payload->>'mode','path',p_payload->>'path'));
      RAISE EXCEPTION 'provider_budget_exceeded (%): %', v_provider, coalesce(v_budget->>'reason','')
        USING ERRCODE='22023';
    END IF;
  END IF;
  v_token := replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
  INSERT INTO public.kalodata_invoke_nonce(token,user_id,market)
    VALUES (v_token, p_user_id, upper(btrim(p_market)));
  SELECT net.http_post(
    url := rtrim(v_base,'/')||'/functions/v1/'||v_slug,
    body := p_payload,
    headers := jsonb_build_object(
      'Content-Type','application/json',
      'apikey', v_key,
      'Authorization','Bearer '||v_key,
      'x-pulse-nonce', v_token),
    timeout_milliseconds := 60000
  ) INTO v_req;
  IF coalesce((p_payload->>'probe')::boolean,false) IS NOT TRUE THEN
    INSERT INTO public.provider_call_ledger(provider,user_id,market,budget_id,enforced,net_request_id,detail)
      VALUES (v_provider,p_user_id,upper(btrim(p_market)), nullif(v_budget->>'budget_id','')::uuid,
        coalesce((v_budget->>'enforced')='true',false), v_req,
        jsonb_build_object('origin','external_dispatch','stage','external_dispatch',
          'mode',p_payload->>'mode','path',p_payload->>'path',
          'note','actual external dispatch stage; the chargeable consume is the paired stage=budget_consume row'));
  END IF;
  RETURN v_req;
END $function$;
