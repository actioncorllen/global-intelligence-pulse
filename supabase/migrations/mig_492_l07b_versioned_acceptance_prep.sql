-- mig_492_l07b_versioned_acceptance_prep.sql
-- L07-B legal backend preparation (AUTHORIZED, zero-Lovable-credit).
--
-- Purpose: make the membership acceptance pathway persist EXPLICIT subscriber consent
-- against the EXACT legal version PRESENTED, and add a SAFE, INACTIVE current-Terms
-- enforcement mechanism for coordinated FE publication. Production enforcement stays OFF.
--
-- Key correction: mig_487 set terms_policy_version.current_version='2026-12', but the
-- DEPLOYED /terms page is the July 2026 Terms (terms+privacy; no Copyright/§9A–9D). Per
-- founder instruction, acceptance must record against the PRESENTED version ('2026-07');
-- the December revision (adds §9A–9D Copyright & Licensed Content) is staged as PENDING,
-- to be activated in ONE coordinated step WITH the FE December legal pages. We do NOT
-- record acceptance of the December Terms while July is displayed.
--
-- Safety: the four complimentary founding-member accounts already have
-- membership_confirmed_at set, so confirm_membership() early-returns for them — no
-- fabricated/backdated consent and no suspension. Enforcement is inert while the flag is
-- false, so no founding member is disrupted. All test writes are fixture-only and rolled back.
--
-- Reuses existing functions/architecture (fn_record_terms_acceptance, fn_terms_acceptance_current,
-- confirm_membership, fn_terms_acceptance_selftest). Zero Lovable credits. No provider calls.

BEGIN;

-- (1) Coordinated version / policy-set / enforcement state on the singleton policy row.
ALTER TABLE public.terms_policy_version
  ADD COLUMN IF NOT EXISTS enforcement_active boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS current_policy_set text NOT NULL DEFAULT 'terms+privacy',
  ADD COLUMN IF NOT EXISTS pending_version text,
  ADD COLUMN IF NOT EXISTS pending_policy_set text,
  ADD COLUMN IF NOT EXISTS pending_effective_at timestamptz,
  ADD COLUMN IF NOT EXISTS pending_notes text;

-- (2) Reconcile the PRESENTED version to the deployed July Terms; stage December as PENDING.
UPDATE public.terms_policy_version
SET current_version      = '2026-07',
    current_policy_set    = 'terms+privacy',
    effective_at          = COALESCE(effective_at, now()),
    enforcement_active    = false,
    pending_version       = '2026-12',
    pending_policy_set    = 'terms+privacy+copyright',
    pending_effective_at  = NULL,
    pending_notes         = 'SAFE ACTIVATION (run as ONE statement only after the FE December legal pages — Terms §9A–9D Copyright & Licensed Content, /copyright route, copyright links, re-accept banner — are PUBLISHED and VERIFIED): '
                         || 'UPDATE public.terms_policy_version SET current_version=pending_version, current_policy_set=pending_policy_set, effective_at=now(), enforcement_active=true WHERE id; '
                         || 'Note: this requires ALL members (including the four complimentary founding members) to re-accept the December Terms via the banner — expected; coordinate with the FE so the experience is graceful.',
    updated_by            = 'L07B_mig_492_versioned_acceptance_prep'
WHERE id;

-- (3) Record the ACCURATE policy_set with each acceptance (reuse the existing recorder; add policy_set).
CREATE OR REPLACE FUNCTION public.fn_record_terms_acceptance(p_version text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_uid uuid := auth.uid(); v_cur text; v_ps text;
begin
  if v_uid is null then return jsonb_build_object('ok',false,'reason','unauthenticated'); end if;
  select current_version, current_policy_set into v_cur, v_ps from public.terms_policy_version where id;
  if p_version is distinct from v_cur then
    return jsonb_build_object('ok',false,'reason','stale_version','expected',v_cur); end if;
  insert into public.user_terms_acceptance(user_id,terms_version,policy_set)
    values (v_uid,p_version,coalesce(v_ps,'terms+privacy')) on conflict do nothing;
  return jsonb_build_object('ok',true,'version',p_version,'policy_set',coalesce(v_ps,'terms+privacy'),'accepted_at',now());
end $function$;

-- (4) Membership acceptance pathway: persist explicit consent to the PRESENTED version on NEW
--     confirmation. Already-confirmed members early-return above, so the four complimentary
--     founding members are never auto-recorded/backdated. Idempotent; never blocks confirmation.
CREATE OR REPLACE FUNCTION public.confirm_membership()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_member public.member%ROWTYPE; v_bp_done boolean; v_bill_done boolean; v_active boolean;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  SELECT * INTO v_member FROM public.member WHERE auth_user_id = v_uid;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','no_member'); END IF;
  IF v_member.membership_confirmed_at IS NOT NULL THEN RETURN jsonb_build_object('status','ok','outcome','already_confirmed'); END IF;
  v_bp_done := EXISTS (SELECT 1 FROM public.discovery_state ds WHERE ds.member_id=v_member.id AND ds.status='complete');
  v_bill_done := EXISTS (SELECT 1 FROM public.billing_profile b WHERE b.auth_user_id=v_uid AND b.completed_at IS NOT NULL);
  v_active := coalesce((SELECT public.fn_entitlement_active(e.status,e.current_period_end) FROM public.account_entitlement e WHERE e.auth_user_id=v_uid), false);
  IF NOT v_active THEN RETURN jsonb_build_object('status','blocked','reason','no_active_membership'); END IF;
  IF NOT v_bp_done THEN RETURN jsonb_build_object('status','blocked','reason','business_profile_incomplete'); END IF;
  IF NOT v_bill_done THEN RETURN jsonb_build_object('status','blocked','reason','billing_profile_incomplete'); END IF;
  -- L07B: persist explicit consent to the PRESENTED legal version at the confirmation moment
  -- (reuses fn_record_terms_acceptance; idempotent; records current_version/current_policy_set = July now).
  PERFORM public.fn_record_terms_acceptance((SELECT current_version FROM public.terms_policy_version WHERE id));
  UPDATE public.member SET membership_confirmed_at = now(), updated_at = now() WHERE id = v_member.id;
  RETURN jsonb_build_object('status','ok','outcome','confirmed','confirmed_at', now());
END; $function$;

-- (5) INACTIVE current-Terms enforcement predicate. Returns true (re-acceptance required) ONLY when
--     enforcement is active AND the user has not accepted the current version. While enforcement_active
--     is false it returns false for everyone, so nothing is enforced and no member is disrupted.
--     The FE re-accept banner and any future server gate consult this; activation is the flag flip.
CREATE OR REPLACE FUNCTION public.fn_terms_reacceptance_required()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (select 1 from public.terms_policy_version v where v.id and v.enforcement_active)
     and not public.fn_terms_acceptance_current();
$function$;
REVOKE ALL ON FUNCTION public.fn_terms_reacceptance_required() FROM anon;
GRANT EXECUTE ON FUNCTION public.fn_terms_reacceptance_required() TO authenticated;

-- (6) Extend the existing selftest (v2): explicit acceptance, stale rejection, duplicate/idempotent,
--     unauthenticated, enforcement inactive-vs-active, rollback + no-residue, final enforcement inactive.
CREATE OR REPLACE FUNCTION public.fn_terms_acceptance_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_checks jsonb := '[]'::jsonb; v_pass int; v_fail int;
  v_fix uuid; v_cur text; v_pre boolean; v_r jsonb; v_cnt int; v_before boolean;
  v_enf_orig boolean; v_req boolean; v_residue int;
begin
  select current_version, enforcement_active into v_cur, v_enf_orig from public.terms_policy_version where id;
  select id into v_fix from auth.users order by created_at limit 1;
  if v_fix is null then
    return jsonb_build_object('ok',true,'skipped','no_fixture_user','contract','pulse_terms_acceptance_selftest_v2');
  end if;
  select exists(select 1 from public.user_terms_acceptance where user_id=v_fix and terms_version=v_cur) into v_pre;

  begin
    perform set_config('request.jwt.claims', json_build_object('sub', v_fix::text)::text, true);

    v_before := public.fn_terms_acceptance_current();
    v_checks := v_checks || jsonb_build_object('check','CURRENT_FALSE_BEFORE',
      'ok', (v_pre OR v_before = false), 'detail', jsonb_build_object('pre_accepted',v_pre,'before',v_before));

    v_r := public.fn_record_terms_acceptance(v_cur);
    select count(*) into v_cnt from public.user_terms_acceptance where user_id=v_fix and terms_version=v_cur;
    v_checks := v_checks || jsonb_build_object('check','ACCEPT_CURRENT_OK',
      'ok', ((v_r->>'ok')::boolean = true AND v_cnt = 1 AND (v_r->>'accepted_at') is not null AND (v_r->>'policy_set') is not null), 'detail', v_r);

    v_checks := v_checks || jsonb_build_object('check','CURRENT_TRUE_AFTER',
      'ok', public.fn_terms_acceptance_current() = true);

    v_r := public.fn_record_terms_acceptance('2020-01');
    select count(*) into v_cnt from public.user_terms_acceptance where user_id=v_fix and terms_version='2020-01';
    v_checks := v_checks || jsonb_build_object('check','STALE_REJECTED',
      'ok', ((v_r->>'ok')::boolean = false AND (v_r->>'reason')='stale_version' AND v_cnt = 0), 'detail', v_r);

    v_r := public.fn_record_terms_acceptance(v_cur);
    select count(*) into v_cnt from public.user_terms_acceptance where user_id=v_fix and terms_version=v_cur;
    v_checks := v_checks || jsonb_build_object('check','IDEMPOTENT_NO_DUP',
      'ok', ((v_r->>'ok')::boolean = true AND v_cnt = 1));

    -- enforcement mechanism (flipped + restored inside this block; see EXCEPTION guard)
    v_checks := v_checks || jsonb_build_object('check','REACCEPT_FALSE_WHEN_FLAG_INACTIVE',
      'ok', public.fn_terms_reacceptance_required() = false);
    update public.terms_policy_version set enforcement_active = true where id;
    v_checks := v_checks || jsonb_build_object('check','REACCEPT_FALSE_WHEN_ACCEPTED_AND_ACTIVE',
      'ok', public.fn_terms_reacceptance_required() = false);
    delete from public.user_terms_acceptance where user_id=v_fix and terms_version=v_cur;
    v_req := public.fn_terms_reacceptance_required();
    v_checks := v_checks || jsonb_build_object('check','REACCEPT_REQUIRED_WHEN_ACTIVE_AND_NOT_ACCEPTED',
      'ok', v_req = true);
    perform public.fn_record_terms_acceptance(v_cur);
    update public.terms_policy_version set enforcement_active = v_enf_orig where id;
    v_checks := v_checks || jsonb_build_object('check','REACCEPT_FALSE_AFTER_RESTORE',
      'ok', public.fn_terms_reacceptance_required() = false);

    perform set_config('request.jwt.claims','{}',true);
    v_r := public.fn_record_terms_acceptance(v_cur);
    v_checks := v_checks || jsonb_build_object('check','UNAUTHENTICATED_REJECTED',
      'ok', ((v_r->>'ok')::boolean = false AND (v_r->>'reason')='unauthenticated'), 'detail', v_r);
    v_checks := v_checks || jsonb_build_object('check','CURRENT_FALSE_WHEN_UNAUTH',
      'ok', coalesce(public.fn_terms_acceptance_current(), false) = false);

    -- rollback all fixture writes
    delete from public.user_terms_acceptance where user_id=v_fix and terms_version='2020-01';
    if not v_pre then
      delete from public.user_terms_acceptance where user_id=v_fix and terms_version=v_cur;
    end if;
    perform set_config('request.jwt.claims','{}',true);
  exception when others then
    update public.terms_policy_version set enforcement_active = v_enf_orig where id;
    perform set_config('request.jwt.claims','{}',true);
    raise;
  end;

  select count(*) into v_residue from public.user_terms_acceptance
    where user_id=v_fix and terms_version in ('2020-01','2026-12', v_cur);
  v_checks := v_checks || jsonb_build_object('check','NO_RESIDUE',
    'ok', v_residue = (case when v_pre then 1 else 0 end),
    'detail', jsonb_build_object('residue',v_residue,'pre_accepted',v_pre));
  v_checks := v_checks || jsonb_build_object('check','ENFORCEMENT_RESTORED_INACTIVE',
    'ok', (select enforcement_active from public.terms_policy_version where id) = v_enf_orig);

  select count(*) filter (where (c->>'ok')::boolean), count(*) filter (where not (c->>'ok')::boolean)
    into v_pass, v_fail from jsonb_array_elements(v_checks) c;
  return jsonb_build_object('ok',v_fail=0,'passed',v_pass,'failed',v_fail,'checks',v_checks,
    'presented_version',v_cur,
    'enforcement_active',(select enforcement_active from public.terms_policy_version where id),
    'fixture_pre_accepted',v_pre,'contract','pulse_terms_acceptance_selftest_v2');
end $function$;

COMMIT;
