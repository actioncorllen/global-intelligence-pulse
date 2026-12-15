-- mig_494_l07b_explicit_consent_only.sql
-- L07-B final-build safeguard (AUTHORIZED, zero-Lovable): acceptance must require EXPLICIT consent.
--
-- mig_492 had confirm_membership() record terms acceptance as a server-side backstop. Per the
-- final-build mandate ("no acceptance can be recorded solely through a direct membership
-- confirmation request without explicit consent"), remove that auto-record: a direct
-- confirm_membership() RPC must NOT record acceptance on its own. Acceptance is now recorded ONLY
-- by the explicit, checkbox-gated frontend call to fn_record_terms_acceptance(<displayed version>),
-- which still validates version (stale_version) and authentication. This does not reopen mig_492's
-- version reconciliation, recorder, predicate or selftest — it only drops the confirm_membership
-- backstop so consent is explicit-only. Zero Lovable credits. Preserves all other behaviour and the
-- four complimentary founding members (already confirmed; this function early-returns for them).

BEGIN;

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
  -- Acceptance is NOT recorded here: explicit, checkbox-gated fn_record_terms_acceptance(<displayed version>)
  -- is the sole recorder (L07B safeguard — no consent recorded solely from a confirmation request).
  UPDATE public.member SET membership_confirmed_at = now(), updated_at = now() WHERE id = v_member.id;
  RETURN jsonb_build_object('status','ok','outcome','confirmed','confirmed_at', now());
END; $function$;

COMMIT;
