-- mig_424 — Audit Correction Package 4 PART 1: targeted metering safeguards (corrections to mig_423)
-- Corrects demonstrated omissions only; NO new ledger, no new architecture, no new tracker unit.
-- Under existing Unit 3.10. No provider calls/points/credits/cash/Lovable; no pricing/billing/rights change.
--
--   1A single-writer clarity: tag every provider_call_ledger writer with an explicit `stage` so budget
--      CONSUMPTION and actual external DISPATCH are distinguished and a reconciliation that counts
--      chargeable consumes (stage='budget_consume') can never double-count the broker's dispatch row.
--      The chokepoint row also carries dispatch_proven=false (budget consumption != proof of external exec).
--   1B audit-history preservation: the BEFORE DELETE trigger now fires ONLY for SYNTHETIC budgets
--      (user_id not a real auth.users row). Real production budgets belong to real users, so their ledger
--      history (incl. the 39 reconstructed DataForSEO-Merchant rows bound to real-user historical budgets)
--      can never be deleted via budget deletion. Synthetic selftest tenants (ca11a000.., 0000..03a1,
--      0000..0001) are not real users, so selftest cleanup still works.
--   1C terminology: the reconstructed CJ ledger rows' per-call unit is an INTERNAL audit unit
--      (1 per chargeable call), NOT an actual CJ provider point. Relabel to prevent conflation; the
--      authoritative CJ provider points remain the pointsInfo-reported BE389 total (330 across 9 requests).

-- 1A — chokepoint writer: explicit stage + dispatch_proven=false. Consume semantics unchanged.
CREATE OR REPLACE FUNCTION public.fn_provider_budget_try_consume(p_provider text, p_user_id uuid, p_market text DEFAULT NULL::text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_prov text := upper(btrim(coalesce(p_provider,'')));
  v_mkt text := nullif(upper(btrim(coalesce(p_market,''))),'');
  v_metered boolean; v_id uuid; v_rem int; v_active_market boolean; v_active_any boolean;
BEGIN
  IF v_prov='' OR p_user_id IS NULL THEN
    RETURN jsonb_build_object('allowed',false,'enforced',true,'reason','missing_args'); END IF;
  v_metered := v_prov IN ('FASTMOSS','KALODATA','DATAFORSEO','DATAFORSEO_MERCHANT','DATAFORSEO_SEARCH_VOLUME','DATAFORSEO_SELLERS','BRIGHTDATA','BRIGHTDATA_ECOMMERCE','BRIGHTDATA_SERP');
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
    -- unified ledger, single consume chokepoint. stage='budget_consume' is the authoritative chargeable-
    -- consume event; actual dispatch success/failure/points/settlement live in the per-provider audits
    -- (cj_execution_audit / discovery_refresh_request / discovery_credit_ledger / dataforseo_merchant_dispatch).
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
END; $function$;

-- 1A — broker writer: tag the refused row (budget_refused) and the post-dispatch row (external_dispatch).
-- Distinct stages mean the broker's dispatch row and the chokepoint's consume row describe different
-- stages of one execution and are never double-counted as two chargeable consumes. (FastMoss retired;
-- allowlist dead — this keeps the dormant path consistent.)
CREATE OR REPLACE FUNCTION public.fn_invoke_provider_broker(p_function text, p_payload jsonb, p_user_id uuid, p_market text)
 RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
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
  IF v_slug NOT IN ('fastmoss-product-detail') THEN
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

-- 1B — trigger fires ONLY for synthetic budgets (user_id not a real auth.users row). Real production
-- ledger history can never be deleted via budget deletion.
CREATE OR REPLACE FUNCTION public.fn_pcb_delete_ledger_rows()
 RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
BEGIN
  -- Restrict synthetic cleanup to explicitly-synthetic test budgets (tenant is not a real authenticated
  -- user). Real production budgets belong to real users ⇒ their ledger history is preserved on delete.
  IF NOT EXISTS (SELECT 1 FROM auth.users u WHERE u.id = OLD.user_id) THEN
    DELETE FROM public.provider_call_ledger WHERE budget_id = OLD.id;
  END IF;
  RETURN OLD;
END; $function$;

-- 1C — relabel reconstructed CJ ledger rows: internal audit unit, NOT CJ provider points.
UPDATE public.provider_call_ledger
   SET detail = (detail - 'points_consumed')
     || jsonb_build_object(
          'internal_point_units', coalesce((detail->>'points_consumed')::int, 0),
          'point_basis','internal_audit_unit_1_per_chargeable_call_NOT_cj_provider_points',
          'provider_points_note','actual CJ provider points are pointsInfo-reported; BE389 = 330 points across 9 chargeable requests (free pool, $0 cash)')
 WHERE detail->>'source'='reconstructed_cj_execution_audit'
   AND detail ? 'points_consumed';
