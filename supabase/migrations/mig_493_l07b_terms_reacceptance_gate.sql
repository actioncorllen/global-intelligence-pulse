-- mig_493_l07b_terms_reacceptance_gate.sql
-- L07-B point 6 (AUTHORIZED, zero-Lovable): connect the prepared current-Terms enforcement
-- predicate to the authoritative server-side access gate.
--
-- fn_workspace_access() -> fn_member_onboarding_state() is the ONLY routing authority (AGENTS.md).
-- It already gates each requirement behind a policy flag. This adds a TERMS_REACCEPTANCE_REQUIRED
-- state driven by fn_terms_reacceptance_required() (= terms_policy_version.enforcement_active AND
-- NOT fn_terms_acceptance_current()). While terms enforcement_active=false the predicate is false,
-- so the gate still returns exactly what it returned before — INERT until coordinated activation.
-- Placed as the last check before READY, so it only applies to otherwise-ready members (never to a
-- member still completing onboarding), and never to the four complimentary founding members while
-- enforcement is inactive. No Lovable expenditure; reuses the existing predicate and gate.

BEGIN;

CREATE OR REPLACE FUNCTION public.fn_member_onboarding_state(p_auth_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  p public.onboarding_policy%ROWTYPE; v_member public.member%ROWTYPE;
  v_verified boolean := false; v_bp_done boolean := false; v_bill_done boolean := false;
  v_has boolean := false; v_active boolean := false; v_confirmed boolean := false; v_ready boolean := false;
  v_card boolean := false;
  v_plan text; v_estatus text; v_state text;
  v_astatus text;
  v_reaccept boolean := false; v_terms_ver text; v_terms_ps text;
BEGIN
  SELECT * INTO p FROM public.onboarding_policy WHERE id;
  IF p_auth_user_id IS NULL THEN
    RETURN jsonb_build_object('access_state','AUTH_REQUIRED','authenticated',false,
      'onboarding_enforced', coalesce(p.enforcement_active,false));
  END IF;
  SELECT * INTO v_member FROM public.member WHERE auth_user_id = p_auth_user_id;
  IF NOT FOUND THEN
    v_verified := coalesce((SELECT au.email_confirmed_at IS NOT NULL FROM auth.users au WHERE au.id=p_auth_user_id), false);
    RETURN jsonb_build_object(
      'access_state', CASE WHEN NOT v_verified THEN 'EMAIL_VERIFICATION_REQUIRED' ELSE 'ENTITLEMENT_REQUIRED' END,
      'authenticated', true, 'email_verified', v_verified, 'note','no member record',
      'onboarding_enforced', coalesce(p.enforcement_active,false));
  END IF;
  v_verified := coalesce((SELECT au.email_confirmed_at IS NOT NULL FROM auth.users au WHERE au.id=p_auth_user_id), false)
                OR coalesce(v_member.email_verified,false);
  v_bp_done := EXISTS (SELECT 1 FROM public.discovery_state ds WHERE ds.member_id = v_member.id AND ds.status = 'complete');
  v_bill_done := EXISTS (SELECT 1 FROM public.billing_profile b WHERE b.auth_user_id = p_auth_user_id AND b.completed_at IS NOT NULL);
  v_card := EXISTS (SELECT 1 FROM public.payment_method_registry pm
                    WHERE pm.auth_user_id = p_auth_user_id AND pm.status = 'ACTIVE'
                      AND (NOT coalesce(p.require_live_card,false) OR pm.livemode = true));
  SELECT true, public.fn_entitlement_active(e.status, e.current_period_end), e.plan_code, e.status
    INTO v_has, v_active, v_plan, v_estatus
  FROM public.account_entitlement e WHERE e.auth_user_id = p_auth_user_id;
  v_has := coalesce(v_has,false); v_active := coalesce(v_active,false);
  v_confirmed := v_member.membership_confirmed_at IS NOT NULL;
  SELECT ds.analysis_status INTO v_astatus FROM public.discovery_state ds WHERE ds.member_id=v_member.id;
  v_ready := coalesce(v_astatus = 'ready', false);
  -- L07B: current-Terms re-acceptance signal (INERT while terms_policy_version.enforcement_active=false).
  SELECT current_version, current_policy_set INTO v_terms_ver, v_terms_ps FROM public.terms_policy_version WHERE id;
  v_reaccept := public.fn_terms_reacceptance_required();
  v_state := CASE
    WHEN NOT v_verified THEN 'EMAIL_VERIFICATION_REQUIRED'
    WHEN p.enforcement_active AND p.require_business_profile       AND NOT v_bp_done   THEN 'BUSINESS_PROFILE_REQUIRED'
    WHEN p.enforcement_active AND p.require_billing_profile        AND NOT v_bill_done THEN 'BILLING_PROFILE_REQUIRED'
    WHEN p.enforcement_active AND p.card_enforcement_active        AND NOT v_card      THEN 'CARD_SETUP_REQUIRED'
    WHEN NOT v_has    THEN 'ENTITLEMENT_REQUIRED'
    WHEN NOT v_active THEN 'ENTITLEMENT_INACTIVE'
    WHEN p.enforcement_active AND p.require_membership_confirmation AND NOT v_confirmed THEN 'MEMBERSHIP_CONFIRMATION_REQUIRED'
    WHEN v_reaccept THEN 'TERMS_REACCEPTANCE_REQUIRED'
    ELSE 'READY'
  END;
  RETURN jsonb_build_object('access_state', v_state,'authenticated', true,'email_verified', v_verified,
    'business_profile_complete', v_bp_done,'billing_profile_complete', v_bill_done,
    'has_entitlement', v_has,'entitlement_active', v_active,'plan_code', v_plan,
    'entitlement_status', v_estatus,'membership_confirmed', v_confirmed,'workspace_ready', v_ready,
    'workspace_analysis_status', coalesce(v_astatus, 'none'),
    'onboarding_enforced', coalesce(p.enforcement_active,false),
    'terms_reacceptance_required', v_reaccept,
    'current_terms_version', v_terms_ver,
    'current_terms_policy_set', v_terms_ps)
    || CASE WHEN coalesce(p.card_enforcement_active,false)
            THEN jsonb_build_object('card_on_file', v_card, 'require_live_card', coalesce(p.require_live_card,false))
            ELSE '{}'::jsonb END;
END; $function$;

COMMIT;
