-- STRATELOQ — BE369. Production subscription / billing / entitlement readiness.
-- Adds a durable, non-chargeable self-test that proves the checkout-INTENT gate fails closed across
-- every layer BEFORE any Stripe call can occur. Resumes the mandatory launch sequence after BE368
-- (launch unit 3.09 server-side deny, mig_395).
--
-- Applied to production via authenticated execute_sql; recorded in supabase_migrations.schema_migrations
-- (version 20261201170000). This file is the version-controlled source. Additive, surgical; no existing
-- function changed; no edge/FE deploy; no provider spend; no live financial transaction. GOLD 11/22 unchanged.
--
-- CONTEXT (verified during BE369; no defect found — the subscription engine is complete and deployed on prod):
--   * Lifecycle         fn_billing_selftest                     36/36 green
--   * Entitlement gate  fn_paid_access_selftest                 17/17 green
--   * Founding access   fn_founding_access_control_selftest     12/12 green
--   * BE368 matrix      fn_founder_only_access_matrix_selftest  10/10 green (subscriber denied founder-only routes)
-- The remaining launch gaps are FOUNDER DECISIONS + live financial authorisation + FE deploy, NOT missing code:
--   - all 4 billing_plan rows are active=false (no launch plan is live/priced for public purchase);
--   - billing_pilot_state.pilot_active=true (public checkout intentionally closed; 1 allowlisted pilot user);
--   - only strateloq_growth carries a live Stripe price ref (price_1UbVC0PpGrdXlAmDDL3doMLV); starter/pro/ecommerce have none.
--
-- WHY THIS SELFTEST (the one genuine non-chargeable engineering gap closed in BE369):
-- fn_billing_create_checkout_intent(p_plan_code) is STABLE/read-only — it returns an intent object and performs
-- NO Stripe call (the billing-checkout edge creates the Stripe Checkout Session from a successful intent). Its
-- fail-closed layering had no durable test: the live read-only probe only exercises the inactive-plan layer because
-- every real plan is active=false. This selftest fills that gap using synthetic fixtures (never a real plan/user),
-- following the accepted fn_billing_selftest insert-fixtures-then-clean-up pattern.
--
-- fn_billing_create_checkout_intent layering proved (in order):
--   1. auth.uid() IS NULL                                   -> {ok:false, reason:'unauthenticated'}
--   2. no billing_plan row WHERE plan_code=? AND active     -> {ok:false, reason:'unknown_or_inactive_plan'}
--   3. caller's account_entitlement.source='COMP'           -> {ok:false, reason:'comp_member_no_checkout'}
--   4. (pilot_active OR plan.pilot_only) AND caller not in   -> {ok:false, reason:'pilot_not_open'}
--        billing_pilot_allowlist
--   5. caller has an active (non-COMP) entitlement           -> {ok:false, reason:'already_active'}
--   6. otherwise                                             -> {ok:true, provider_price_id, contract:'pulse_billing_checkout_intent_v1'}  (NO Stripe call)
--
-- fn_founder_only_access_matrix_selftest (BE368) already proves a non-founder subscriber is denied every
-- founder-only store/creative/advertising/spend route, so §4's "subscriber denied founder-only" item is reused, not rebuilt.
--
-- === 20261201170000 — fn_billing_checkout_gate_selftest() ===
-- VOLATILE SECURITY DEFINER, search_path=''. Creates a synthetic ACTIVE, non-pilot-only plan 'zz_be369_gate_plan'
-- and four synthetic users (00000000-0000-4000-8000-0000be369{a11,b0b,c0a,d0d}); sets request.jwt.claims locally
-- (is_local=true) per scenario; asserts the six reasons above; then removes every fixture. Returns
-- {suite:'billing_checkout_gate', ambient_pilot_active, checked:6, failed:[], all_pass:true}. No real plan, user,
-- entitlement, or billing_pilot_state row is touched; no Stripe call is reachable because the intent function is STABLE.
--
-- VERIFICATION (prod): fn_billing_checkout_gate_selftest() all_pass=true (6/6), ambient_pilot_active=true;
-- post-run residue check = 0 synthetic plan/allowlist/entitlement rows; real billing_plan/allowlist/entitlement/pilot
-- config confirmed unchanged. GOLD 11/22 unchanged.

CREATE OR REPLACE FUNCTION public.fn_billing_checkout_gate_selftest()
RETURNS jsonb
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_fail text[] := '{}';
  v jsonb;
  v_plan text := 'zz_be369_gate_plan';
  u_plain  uuid := '00000000-0000-4000-8000-0000be369b0b';
  u_allow  uuid := '00000000-0000-4000-8000-0000be369a11';
  u_comp   uuid := '00000000-0000-4000-8000-0000be369c0a';
  u_active uuid := '00000000-0000-4000-8000-0000be369d0d';
  v_pilot_active boolean;
BEGIN
  v_pilot_active := COALESCE((SELECT pilot_active FROM public.billing_pilot_state LIMIT 1), true);

  -- idempotent pre-clean
  DELETE FROM public.account_entitlement WHERE auth_user_id IN (u_plain,u_allow,u_comp,u_active);
  DELETE FROM public.billing_pilot_allowlist WHERE auth_user_id IN (u_plain,u_allow,u_comp,u_active);
  DELETE FROM public.billing_plan WHERE plan_code = v_plan;

  -- fixtures: synthetic ACTIVE non-pilot-only plan (never a real launch plan)
  INSERT INTO public.billing_plan(plan_code,display_name,provider,provider_price_id,amount_minor,currency,billing_interval,trial_days,active,pilot_only)
    VALUES (v_plan,'BE369 checkout-gate selftest (synthetic)','stripe','price_zz_be369_synthetic',2900,'EUR','month',0,true,false);
  INSERT INTO public.billing_pilot_allowlist(auth_user_id,note) VALUES
    (u_allow,'be369 gate selftest'),(u_comp,'be369 gate selftest'),(u_active,'be369 gate selftest');
  INSERT INTO public.account_entitlement(auth_user_id,plan_code,status,source)
    VALUES (u_comp,v_plan,'COMP','COMP');
  INSERT INTO public.account_entitlement(auth_user_id,plan_code,status,source,provider,current_period_end)
    VALUES (u_active,v_plan,'ACTIVE','PROVIDER','stripe', now() + interval '30 days');

  -- 1. unauthenticated (no sub)
  PERFORM set_config('request.jwt.claims', json_build_object('role','authenticated')::text, true);
  v := public.fn_billing_create_checkout_intent(v_plan);
  IF COALESCE(v->>'reason','') <> 'unauthenticated' THEN v_fail := v_fail || ('1_unauth:'||COALESCE(v::text,'null')); END IF;

  -- 2. inactive plan -> unknown_or_inactive_plan
  UPDATE public.billing_plan SET active=false WHERE plan_code=v_plan;
  PERFORM set_config('request.jwt.claims', json_build_object('sub',u_allow,'role','authenticated')::text, true);
  v := public.fn_billing_create_checkout_intent(v_plan);
  IF COALESCE(v->>'reason','') <> 'unknown_or_inactive_plan' THEN v_fail := v_fail || ('2_inactive:'||COALESCE(v::text,'null')); END IF;
  UPDATE public.billing_plan SET active=true WHERE plan_code=v_plan;

  -- 3. active + non-allowlisted during pilot -> pilot_not_open
  PERFORM set_config('request.jwt.claims', json_build_object('sub',u_plain,'role','authenticated')::text, true);
  v := public.fn_billing_create_checkout_intent(v_plan);
  IF COALESCE(v->>'reason','') <> 'pilot_not_open' THEN v_fail := v_fail || ('3_pilot:'||COALESCE(v::text,'null')); END IF;

  -- 4. COMP member -> comp_member_no_checkout
  PERFORM set_config('request.jwt.claims', json_build_object('sub',u_comp,'role','authenticated')::text, true);
  v := public.fn_billing_create_checkout_intent(v_plan);
  IF COALESCE(v->>'reason','') <> 'comp_member_no_checkout' THEN v_fail := v_fail || ('4_comp:'||COALESCE(v::text,'null')); END IF;

  -- 5. allowlisted + no entitlement -> ok (intent only; STABLE, no Stripe call)
  PERFORM set_config('request.jwt.claims', json_build_object('sub',u_allow,'role','authenticated')::text, true);
  v := public.fn_billing_create_checkout_intent(v_plan);
  IF COALESCE((v->>'ok')::boolean,false) <> true
     OR COALESCE(v->>'plan_code','') <> v_plan
     OR COALESCE(v->>'provider_price_id','') <> 'price_zz_be369_synthetic'
     OR COALESCE(v->>'contract','') <> 'pulse_billing_checkout_intent_v1'
     THEN v_fail := v_fail || ('5_ok:'||COALESCE(v::text,'null')); END IF;

  -- 6. allowlisted + active paying entitlement -> already_active
  PERFORM set_config('request.jwt.claims', json_build_object('sub',u_active,'role','authenticated')::text, true);
  v := public.fn_billing_create_checkout_intent(v_plan);
  IF COALESCE(v->>'reason','') <> 'already_active' THEN v_fail := v_fail || ('6_already:'||COALESCE(v::text,'null')); END IF;

  -- reset context + cleanup
  PERFORM set_config('request.jwt.claims', json_build_object('role','authenticated')::text, true);
  DELETE FROM public.account_entitlement WHERE auth_user_id IN (u_plain,u_allow,u_comp,u_active);
  DELETE FROM public.billing_pilot_allowlist WHERE auth_user_id IN (u_plain,u_allow,u_comp,u_active);
  DELETE FROM public.billing_plan WHERE plan_code = v_plan;

  RETURN jsonb_build_object(
    'suite','billing_checkout_gate',
    'ambient_pilot_active', v_pilot_active,
    'checked', 6,
    'failed', to_jsonb(v_fail),
    'all_pass', (cardinality(v_fail) = 0),
    'note','Synthetic ACTIVE plan + synthetic users prove checkout-intent fail-closed layering (unauth/inactive/pilot/comp/already-active) and that the ok-path returns an intent WITHOUT any Stripe call (fn is STABLE). No real plan, user, or entitlement touched; all fixtures removed.'
  );
END;
$function$;
