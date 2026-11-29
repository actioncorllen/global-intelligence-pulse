-- STRATELOQ — BE356 post-deploy defect fix (TEST-ONLY). Production remains the BE356
-- controlled deployment; no customer/product function changed, no gate weakened.
--
-- WHY: mig_384 (BE350) authorizedly gave the launch plan `ecommerce_monthly` its
-- Product Discovery-only entitlement mapping (5 plan_feature_allowance rows). The
-- fn_feature_allowance_selftest case `legacy_plan_no_feature_grant` encoded the
-- PRE-mig_384 snapshot — it applied `ecommerce_monthly` and asserted the apply refused
-- with reason=`plan_not_feature_configured` and seeded no period (cnt=0), which was only
-- true while `ecommerce_monthly` had zero feature rows. After the authorized config it
-- now grants correctly, so the stale case turned red (1/29) even though the PRODUCT is
-- correct.
--
-- FIX: preserve the real fail-closed invariant ("an unconfigured plan refuses to grant")
-- by verifying it against a genuinely non-feature-configured plan code
-- (`zzz_never_configured_plan`) instead of `ecommerce_monthly`. Verified live that
-- fn_feature_allowance_apply returns reason=`plan_not_feature_configured`, granted=false
-- and seeds nothing for any plan code with no plan_feature_allowance rows. Case renamed
-- to `unconfigured_plan_no_feature_grant`. No other case changed.

BEGIN;

CREATE OR REPLACE FUNCTION public.fn_feature_allowance_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  ua uuid := gen_random_uuid(); ub uuid := gen_random_uuid(); uc uuid := gen_random_uuid();
  ud uuid := gen_random_uuid(); ue uuid := gen_random_uuid(); uf uuid := gen_random_uuid(); ug uuid := gen_random_uuid();
  t_future timestamptz := now()+interval '30 days'; t_newer timestamptz := now()+interval '60 days';
  v jsonb := '[]'::jsonb; r jsonb; res1 uuid; res2 uuid; resimg uuid; cnt integer;
  SIG_RES text := 'public.fn_feature_reserve(uuid,text,integer,text,text)';
BEGIN
  SELECT count(*) INTO cnt FROM public.plan_feature_allowance WHERE plan_code='strateloq_starter'
     AND ((feature='research_actions' AND monthly_limit=30) OR (feature='product_images' AND monthly_limit=30)
      OR (feature='video_metadata' AND monthly_limit=10) OR (feature='problem_journeys' AND monthly_limit=0)
      OR (feature='tracked_products' AND monthly_limit=20));
  v := v || jsonb_build_object('case','config_starter_correct','pass', cnt=5);
  SELECT count(*) INTO cnt FROM public.plan_feature_allowance WHERE plan_code='strateloq_growth'
     AND ((feature='research_actions' AND monthly_limit=100) OR (feature='product_images' AND monthly_limit=100)
      OR (feature='video_metadata' AND monthly_limit=40) OR (feature='problem_journeys' AND monthly_limit=5)
      OR (feature='tracked_products' AND monthly_limit=75));
  v := v || jsonb_build_object('case','config_growth_correct','pass', cnt=5);
  SELECT count(*) INTO cnt FROM public.plan_feature_allowance WHERE plan_code='strateloq_pro'
     AND ((feature='research_actions' AND monthly_limit=250) OR (feature='product_images' AND monthly_limit=250)
      OR (feature='video_metadata' AND monthly_limit=120) OR (feature='problem_journeys' AND monthly_limit=20)
      OR (feature='tracked_products' AND monthly_limit=200));
  v := v || jsonb_build_object('case','config_pro_correct','pass', cnt=5);

  r := public.fn_feature_allowance_apply(ua,'strateloq_growth','ACTIVE',t_future,'evt_a1');
  SELECT count(*) INTO cnt FROM public.feature_usage_counter WHERE auth_user_id=ua AND period_end=t_future;
  v := v || jsonb_build_object('case','grant_seeds_counters','pass',(r->>'granted')::boolean AND cnt=5
     AND (SELECT limit_count FROM public.feature_usage_counter WHERE auth_user_id=ua AND feature='research_actions' AND period_end=t_future)=100);

  r := public.fn_feature_allowance_apply(ua,'strateloq_growth','ACTIVE',t_future,'evt_a2');
  v := v || jsonb_build_object('case','grant_idempotent_same_cycle','pass',(r->>'granted')::boolean = false AND (r->>'plan_changed')::boolean=false);

  r := public.fn_feature_reserve(ua,'research_actions',10,'k1','test'); res1 := (r->>'reservation_id')::uuid;
  v := v || jsonb_build_object('case','reserve_reduces_remaining','pass',(r->>'ok')::boolean AND (r->>'remaining')::int=90);

  r := public.fn_feature_reserve(ua,'research_actions',10,'k1','test');
  v := v || jsonb_build_object('case','reserve_idempotent','pass',(r->>'idempotent')::boolean AND (r->>'reservation_id')=res1::text);

  r := public.fn_feature_settle(res1);
  v := v || jsonb_build_object('case','settle_moves_to_consumed','pass',(r->>'state')='SETTLED'
     AND (SELECT consumed FROM public.feature_usage_counter WHERE auth_user_id=ua AND feature='research_actions' AND period_end=t_future)=10
     AND (SELECT reserved FROM public.feature_usage_counter WHERE auth_user_id=ua AND feature='research_actions' AND period_end=t_future)=0);

  r := public.fn_feature_settle(res1);
  v := v || jsonb_build_object('case','settle_idempotent','pass',(r->>'idempotent')::boolean);

  r := public.fn_feature_reserve(ua,'research_actions',5,'k2','t'); res2 := (r->>'reservation_id')::uuid;
  r := public.fn_feature_refund(res2);
  v := v || jsonb_build_object('case','refund_frees_reservation','pass',(r->>'state')='REFUNDED'
     AND (SELECT reserved FROM public.feature_usage_counter WHERE auth_user_id=ua AND feature='research_actions' AND period_end=t_future)=0
     AND (SELECT consumed FROM public.feature_usage_counter WHERE auth_user_id=ua AND feature='research_actions' AND period_end=t_future)=10);

  r := public.fn_feature_reserve(ua,'product_images',4,'kimg','t'); resimg := (r->>'reservation_id')::uuid;
  PERFORM public.fn_feature_settle(resimg);
  r := public.fn_feature_refund(resimg);
  v := v || jsonb_build_object('case','refund_after_settle_returns_consumed','pass',(r->>'state')='REFUNDED'
     AND (SELECT consumed FROM public.feature_usage_counter WHERE auth_user_id=ua AND feature='product_images' AND period_end=t_future)=0);

  r := public.fn_feature_reserve(ua,'problem_journeys',6,'k3','t');
  v := v || jsonb_build_object('case','reserve_denies_when_exhausted','pass',(r->>'reason')='allowance_exhausted');

  r := public.fn_feature_reserve(ua,'nonexistent_feature',1,'k4','t');
  v := v || jsonb_build_object('case','feature_not_in_plan','pass',(r->>'reason')='feature_not_in_plan');

  r := public.fn_feature_allowance_apply(ua,'strateloq_growth','ACTIVE',t_newer,'evt_a3');
  r := public.fn_feature_reserve(ua,'research_actions',1,'k5','t');
  v := v || jsonb_build_object('case','renewal_resets_allowance','pass',(r->>'ok')::boolean
     AND (r->>'period_end')::timestamptz = t_newer AND (r->>'remaining')::int=99);

  PERFORM public.fn_feature_allowance_apply(uf,'strateloq_growth','ACTIVE',t_future,'evt_f1');
  PERFORM public.fn_feature_reserve(uf,'research_actions',10,'kf1','t');
  r := public.fn_feature_allowance_apply(uf,'strateloq_pro','ACTIVE',t_future,'evt_f2');
  v := v || jsonb_build_object('case','upgrade_mid_cycle_raises_limit','pass',(r->>'plan_changed')::boolean
     AND (SELECT limit_count FROM public.feature_usage_counter WHERE auth_user_id=uf AND feature='research_actions' AND period_end=t_future)=250
     AND (SELECT reserved FROM public.feature_usage_counter WHERE auth_user_id=uf AND feature='research_actions' AND period_end=t_future)=10);
  r := public.fn_feature_reserve(uf,'research_actions',1,'kf2','t');
  v := v || jsonb_build_object('case','upgrade_mid_cycle_new_headroom','pass',(r->>'remaining')::int=239);

  PERFORM public.fn_feature_allowance_apply(ug,'strateloq_pro','ACTIVE',t_future,'evt_g1');
  r := public.fn_feature_allowance_apply(ug,'strateloq_starter','ACTIVE',t_future,'evt_g2');
  v := v || jsonb_build_object('case','downgrade_mid_cycle_lowers_limit','pass',(r->>'plan_changed')::boolean
     AND (SELECT limit_count FROM public.feature_usage_counter WHERE auth_user_id=ug AND feature='research_actions' AND period_end=t_future)=30
     AND (SELECT limit_count FROM public.feature_usage_counter WHERE auth_user_id=ug AND feature='problem_journeys' AND period_end=t_future)=0);

  PERFORM public.fn_feature_allowance_apply(ub,'strateloq_starter','ACTIVE',t_future,'evt_b1');
  r := public.fn_feature_reserve(ub,'research_actions',1,'kb1','t');
  v := v || jsonb_build_object('case','tenant_isolated','pass',(r->>'ok')::boolean AND (r->>'remaining')::int=29
     AND (SELECT consumed FROM public.feature_usage_counter WHERE auth_user_id=ub AND feature='research_actions' AND period_end=t_future)=0);

  r := public.fn_feature_reserve(uc,'research_actions',1,'kc1','t');
  v := v || jsonb_build_object('case','no_active_allowance','pass',(r->>'reason')='no_active_allowance');

  r := public.fn_feature_allowance_apply(ud,'strateloq_starter','CANCELED',t_future,'evt_d1');
  v := v || jsonb_build_object('case','not_active_no_grant','pass',(r->>'granted')::boolean=false AND (r->>'reason')='not_active_no_grant');

  -- BE356/mig_384: ecommerce_monthly is now the Discovery-only feature-configured launch plan
  -- (5 allowance rows), so the fail-closed "unconfigured plan refuses to grant" invariant is
  -- verified against a genuinely non-feature-configured plan code instead of ecommerce_monthly.
  r := public.fn_feature_allowance_apply(ue,'zzz_never_configured_plan','ACTIVE',t_future,'evt_e1');
  SELECT count(*) INTO cnt FROM public.feature_allowance_period WHERE auth_user_id=ue;
  v := v || jsonb_build_object('case','unconfigured_plan_no_feature_grant','pass',(r->>'reason')='plan_not_feature_configured' AND (r->>'granted')::boolean=false AND cnt=0);

  v := v || jsonb_build_object('case','perm_reserve_denies_authenticated','pass', has_function_privilege('authenticated',SIG_RES,'EXECUTE')=false);
  v := v || jsonb_build_object('case','perm_reserve_denies_anon','pass', has_function_privilege('anon',SIG_RES,'EXECUTE')=false);
  v := v || jsonb_build_object('case','perm_settle_denies_authenticated','pass', has_function_privilege('authenticated','public.fn_feature_settle(uuid)','EXECUTE')=false);
  v := v || jsonb_build_object('case','perm_allowance_apply_denies_authenticated','pass', has_function_privilege('authenticated','public.fn_feature_allowance_apply(uuid,text,text,timestamptz,text)','EXECUTE')=false);
  v := v || jsonb_build_object('case','perm_usage_status_allows_authenticated','pass', has_function_privilege('authenticated','public.fn_feature_usage_status()','EXECUTE')=true);
  v := v || jsonb_build_object('case','perm_usage_status_denies_anon','pass', has_function_privilege('anon','public.fn_feature_usage_status()','EXECUTE')=false);
  v := v || jsonb_build_object('case','perm_selftest_denies_authenticated','pass', has_function_privilege('authenticated','public.fn_feature_allowance_selftest()','EXECUTE')=false);
  v := v || jsonb_build_object('case','attrs_definer_and_search_path_locked','pass',
        (SELECT bool_and(prosecdef AND EXISTS(SELECT 1 FROM unnest(proconfig) c WHERE c LIKE 'search_path=%'))
         FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
         WHERE n.nspname='public' AND p.proname LIKE 'fn_feature_%'));

  DELETE FROM public.feature_usage_reservation WHERE auth_user_id IN (ua,ub,uc,ud,ue,uf,ug);
  DELETE FROM public.feature_usage_counter     WHERE auth_user_id IN (ua,ub,uc,ud,ue,uf,ug);
  DELETE FROM public.feature_allowance_period  WHERE auth_user_id IN (ua,ub,uc,ud,ue,uf,ug);

  RETURN jsonb_build_object('suite','phaseB_feature_allowance','total',jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass',NOT EXISTS(SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'results',v);
END; $function$;

COMMIT;
