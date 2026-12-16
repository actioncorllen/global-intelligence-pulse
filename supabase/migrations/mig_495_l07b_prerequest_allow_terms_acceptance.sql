-- mig_495_l07b_prerequest_allow_terms_acceptance
-- RECOVERED (2026-12-16, BE638) verbatim from authoritative Supabase migration history
-- (supabase_migrations.schema_migrations version 20261215230515). The migration was applied to prod on
-- 2026-12-15 but its .sql file was never committed to the repo; this commits the exact applied definition
-- to resync repo <-> database. NOT reapplied (already in the DB); no speculative reconstruction.
-- L07-B membership-confirmation 403 root-cause fix.
-- fn_pre_request_gate (PostgREST db-pre-request hook) allowlists the RPCs an authenticated
-- user may call DURING onboarding. fn_record_terms_acceptance (added by mig_492, called by the
-- membership-confirmation step BEFORE confirm_membership) was never added to the allowlist, so
-- onboarding users were blocked with onboarding_incomplete (ERRCODE 42501 -> HTTP 403).
-- Smallest safe fix: add fn_record_terms_acceptance to c_rpc_allow. No other gate weakened;
-- the function itself still validates auth + current version (stale rejected) and only records
-- explicit, checkbox-gated consent. Everything else identical to the prior definition.
CREATE OR REPLACE FUNCTION public.fn_pre_request_gate()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_enf      boolean;
  v_role     text;
  v_path     text;
  v_p        text;
  v_first    text;
  v_fname    text;
  v_is_rpc   boolean := false;
  v_allowed  boolean := false;
  v_uid      uuid;
  v_complete boolean;
  c_rpc_allow constant text[] := ARRAY[
    'fn_workspace_access','fn_entitlement_status',
    'fn_ensure_member_business_profile','get_own_business_profile','save_business_profile',
    'get_own_billing_profile','save_billing_profile','confirm_membership',
    -- L07-B: explicit versioned Terms acceptance is recorded during onboarding, immediately
    -- before confirm_membership; must be callable by a not-yet-confirmed authenticated member.
    'fn_record_terms_acceptance',
    'get_own_notifications','mark_notification_read','mark_all_notifications_read',
    'fn_global_intelligence_uid',
    'get_own_payment_methods',
    -- Phase 08: paid-subscription entry so a member can obtain a PROVIDER entitlement (self-gated fns).
    'fn_billing_list_plans','fn_billing_create_checkout_intent','fn_billing_portal_intent'
  ];
  c_tbl_allow constant text[] := ARRAY[
    'member','users','business_profiles','billing_profile','discovery_state','pulse_notifications',
    'business_category','build_updates','roadmap_items','opportunities',
    'conversion_hero_variants','conversion_section_types','conversion_template_families',
    'creative_format_registry','provider_capability_registry',
    'analytics_events','engagement_patterns','demo_events','pulse_guide_events'
  ];
BEGIN
  BEGIN
    SELECT enforcement_active INTO v_enf FROM public.onboarding_policy WHERE id;
  EXCEPTION WHEN OTHERS THEN
    v_enf := NULL;
  END;
  IF v_enf IS FALSE THEN
    RETURN;
  END IF;

  BEGIN
    v_role := coalesce(
      nullif(current_setting('request.jwt.claim.role', true), ''),
      (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'role'));
  EXCEPTION WHEN OTHERS THEN
    v_role := NULL;
  END;
  IF v_role IN ('anon','service_role') THEN
    RETURN;
  END IF;

  v_path := coalesce(current_setting('request.path', true), '');
  v_p := regexp_replace(v_path, '^/+', '');
  v_p := regexp_replace(v_p, '^rest/v1/', '');
  v_first := regexp_replace(v_p, '[/?].*$', '');
  IF v_first = 'rpc' THEN
    v_is_rpc := true;
    v_fname := regexp_replace(regexp_replace(v_p, '^rpc/', ''), '[?/].*$', '');
  END IF;

  IF v_is_rpc THEN
    v_allowed := (v_fname = ANY (c_rpc_allow));
  ELSE
    v_allowed := (v_first = ANY (c_tbl_allow));
  END IF;
  IF v_allowed THEN
    RETURN;
  END IF;

  BEGIN
    v_uid := auth.uid();
  EXCEPTION WHEN OTHERS THEN
    v_uid := NULL;
  END;
  IF v_uid IS NOT NULL THEN
    BEGIN
      v_complete := public.fn_onboarding_complete(v_uid);
    EXCEPTION WHEN OTHERS THEN
      v_complete := NULL;
    END;
    IF v_complete IS TRUE THEN
      RETURN;
    END IF;
  END IF;

  RAISE EXCEPTION 'onboarding_incomplete'
    USING ERRCODE = '42501',
          HINT = 'Complete member onboarding (business profile, billing profile, card registration, membership confirmation) to access the workspace.';
END; $function$;
