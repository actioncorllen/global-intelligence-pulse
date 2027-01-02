-- ============================================================================
-- In-database security self-test: add EFFECTIVE G6 cross-tenant authorization
-- regression check to fn_secdef_grant_gate_selftest().
--
-- G6 has two halves so it cannot be satisfied by an authz *keyword* alone:
--   (G6-coverage)  STATIC necessary condition: every authenticated tenant-param
--                  public SECDEF function must carry a cross-tenant / service /
--                  founder guard marker. (catalog-only)
--   (G6-effective) BEHAVIOURAL sufficiency: actually EXECUTE the guard path with
--                  a simulated JWT and assert the runtime outcome:
--                    * helper blocks a spoofed tenant (42501)
--                    * helper passes the caller's own tenant
--                    * helper passes service-role (no JWT)
--                    * a REAL guarded read RPC denies a spoofed authenticated
--                      caller on a real resource (42501)  <-- proves WIRING
--                    * that same RPC is NOT blocked for service-role
--
-- Idempotent: CREATE OR REPLACE preserves the existing (no anon/authenticated)
-- ACL of the selftest function.
-- Non-destructive: all probes are reads wrapped in exception handlers; the
-- simulated JWT claim is saved and restored.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.fn_secdef_grant_gate_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_allow text[] := array['fn_submit_founding_application','fn_public_store_render'];
  v_anon text[]; v_self text[]; v_entry text[]; v_svc text[]; v_defrisk text[];
  v_g6_cov text[]; v_g6_beh text[] := '{}';
  v_anon_cnt int; v_auth_cnt int; v_total int; v_ok boolean;
  v_save text; v_raised boolean; v_pid uuid; v_owner uuid; v_attacker uuid;
BEGIN
  -- (1) HARD: no public SECDEF fn executable by anon outside the allowlist
  SELECT array_agg(p.proname ORDER BY p.proname) INTO v_anon
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.prokind='f' AND p.prosecdef
    AND p.proname <> ALL(v_allow)
    AND has_function_privilege('anon', p.oid, 'EXECUTE');
  -- (2) HARD: no *selftest* fn executable by anon or authenticated
  SELECT array_agg(p.proname ORDER BY p.proname) INTO v_self
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.prokind='f' AND p.proname ~ 'selftest'
    AND (has_function_privilege('anon',p.oid,'EXECUTE') OR has_function_privilege('authenticated',p.oid,'EXECUTE'));
  -- (3) HARD: the two authorized public entry points must REMAIN anon+authenticated executable
  SELECT array_agg(a ORDER BY a) INTO v_entry
  FROM unnest(v_allow) a
  WHERE NOT EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname=a AND p.prosecdef
      AND has_function_privilege('anon',p.oid,'EXECUTE')
      AND has_function_privilege('authenticated',p.oid,'EXECUTE'));
  -- (4) HARD: service_role must retain EXECUTE on every public SECDEF fn
  SELECT array_agg(p.proname ORDER BY p.proname) INTO v_svc
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.prokind='f' AND p.prosecdef
    AND NOT has_function_privilege('service_role',p.oid,'EXECUTE');
  -- (5) ADVISORY: default privileges that still auto-grant EXECUTE to anon/PUBLIC on NEW public fns
  SELECT array_agg(coalesce(r.rolname,'(owner)')||' => '||d.defaclacl::text) INTO v_defrisk
  FROM pg_default_acl d
  LEFT JOIN pg_roles r ON r.oid=d.defaclrole
  LEFT JOIN pg_namespace n ON n.oid=d.defaclnamespace
  WHERE d.defaclobjtype='f' AND n.nspname='public'
    AND (d.defaclacl::text ~ 'anon=X' OR d.defaclacl::text ~ '[,{]=X');

  -- (G6-coverage) HARD STATIC: every authenticated tenant-parameter SECDEF fn must carry a guard marker
  SELECT array_agg(p.proname ORDER BY p.proname) INTO v_g6_cov
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.prokind='f' AND p.prosecdef
    AND has_function_privilege('authenticated', p.oid, 'EXECUTE')
    AND pg_get_function_identity_arguments(p.oid) ~ '(p_tenant_id|p_tenant|p_user_id|p_owner)\s+uuid'
    AND p.prosrc !~ 'fn_reject_cross_tenant'
    AND p.prosrc !~ 'fn_is_founder'
    AND p.prosrc !~* 'v_is_service'
    AND p.prosrc !~* '''service_role''';

  -- (G6-effective) HARD BEHAVIOURAL: execute the guard path and assert runtime outcomes
  v_save := current_setting('request.jwt.claim.sub', true);

  -- b1: authenticated caller + spoofed tenant  ->  MUST raise 42501
  PERFORM set_config('request.jwt.claim.sub','00000000-0000-0000-0000-0000000000a1', true);
  v_raised := false;
  BEGIN PERFORM public.fn_reject_cross_tenant('00000000-0000-0000-0000-0000000000b2');
  EXCEPTION WHEN sqlstate '42501' THEN v_raised := true; END;
  IF NOT v_raised THEN v_g6_beh := v_g6_beh || 'helper_did_not_block_spoofed_tenant'; END IF;

  -- b2: authenticated caller + own tenant  ->  MUST pass
  BEGIN PERFORM public.fn_reject_cross_tenant('00000000-0000-0000-0000-0000000000a1');
  EXCEPTION WHEN OTHERS THEN v_g6_beh := v_g6_beh || 'helper_blocked_own_tenant'; END;

  -- b3: service-role (no JWT claim)  ->  MUST pass (service execution preserved)
  PERFORM set_config('request.jwt.claim.sub','', true);
  BEGIN PERFORM public.fn_reject_cross_tenant('00000000-0000-0000-0000-0000000000b2');
  EXCEPTION WHEN OTHERS THEN v_g6_beh := v_g6_beh || 'helper_blocked_service_role'; END;

  -- b4: WIRING proof on a real guarded read RPC against a real resource
  SELECT id, user_id INTO v_pid, v_owner
  FROM public.commerce_products WHERE user_id IS NOT NULL LIMIT 1;
  IF v_pid IS NOT NULL THEN
    v_attacker := CASE WHEN v_owner = '00000000-0000-0000-0000-0000000000cc'::uuid
                       THEN '00000000-0000-0000-0000-0000000000dd'::uuid
                       ELSE '00000000-0000-0000-0000-0000000000cc'::uuid END;
    -- spoofed authenticated caller on another tenant's real product  ->  MUST raise 42501
    PERFORM set_config('request.jwt.claim.sub', v_attacker::text, true);
    v_raised := false;
    BEGIN PERFORM public.fn_product_commercial_rights(v_pid);
    EXCEPTION WHEN sqlstate '42501' THEN v_raised := true; WHEN OTHERS THEN NULL; END;
    IF NOT v_raised THEN v_g6_beh := v_g6_beh || 'guarded_rpc_not_wired_effective_authz'; END IF;
    -- service-role on the same product  ->  MUST NOT be blocked
    PERFORM set_config('request.jwt.claim.sub','', true);
    BEGIN PERFORM public.fn_product_commercial_rights(v_pid);
    EXCEPTION WHEN sqlstate '42501' THEN v_g6_beh := v_g6_beh || 'guarded_rpc_blocked_service_role'; END;
  ELSE
    v_g6_beh := v_g6_beh || 'no_real_resource_to_probe_wiring';
  END IF;

  -- restore the original simulated JWT claim
  PERFORM set_config('request.jwt.claim.sub', coalesce(v_save,''), true);

  SELECT count(*) FILTER (WHERE has_function_privilege('anon',p.oid,'EXECUTE')),
         count(*) FILTER (WHERE has_function_privilege('authenticated',p.oid,'EXECUTE')),
         count(*)
    INTO v_anon_cnt, v_auth_cnt, v_total
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.prokind='f' AND p.prosecdef;

  v_ok := coalesce(array_length(v_anon,1),0)=0
      AND coalesce(array_length(v_self,1),0)=0
      AND coalesce(array_length(v_entry,1),0)=0
      AND coalesce(array_length(v_svc,1),0)=0
      AND coalesce(array_length(v_g6_cov,1),0)=0
      AND coalesce(array_length(v_g6_beh,1),0)=0;

  RETURN jsonb_build_object(
    'ok', v_ok,
    'checked_at', now(),
    'hard_violations', jsonb_build_object(
      'anon_secdef_outside_allowlist', coalesce(to_jsonb(v_anon),'[]'::jsonb),
      'selftest_client_executable', coalesce(to_jsonb(v_self),'[]'::jsonb),
      'public_entrypoints_broken', coalesce(to_jsonb(v_entry),'[]'::jsonb),
      'service_role_missing_execute', coalesce(to_jsonb(v_svc),'[]'::jsonb),
      'g6_tenant_param_uncovered', coalesce(to_jsonb(v_g6_cov),'[]'::jsonb),
      'g6_effective_authz_failures', coalesce(to_jsonb(v_g6_beh),'[]'::jsonb)),
    'advisory', jsonb_build_object(
      'default_privilege_anon_or_public_risk', coalesce(to_jsonb(v_defrisk),'[]'::jsonb)),
    'counts', jsonb_build_object('anon_secdef',v_anon_cnt,'authenticated_secdef',v_auth_cnt,'total_secdef',v_total),
    'g6', jsonb_build_object(
      'coverage_uncovered', coalesce(to_jsonb(v_g6_cov),'[]'::jsonb),
      'effective_authz_failures', coalesce(to_jsonb(v_g6_beh),'[]'::jsonb),
      'effective_probe_resource_present', (v_pid IS NOT NULL)),
    'allowlist', to_jsonb(v_allow));
END $function$;
