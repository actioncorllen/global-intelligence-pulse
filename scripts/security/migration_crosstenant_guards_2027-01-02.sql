-- =====================================================================
-- P0 RES-4 / RES-5 — Cross-tenant authorization guards on UUID-keyed
-- public SECURITY DEFINER compute helpers (PROD nxaunmyihhjixxxljcqt)
-- Date: 2027-01-02
--
-- Root issue: many authenticated-callable SECURITY DEFINER RPCs accept a
-- tenant/owner uuid or an object uuid and read/write the corresponding
-- tenant-scoped row WITHOUT verifying the row belongs to the JWT caller.
-- SECURITY DEFINER bypasses RLS, so a subscriber could pass another
-- tenant's uuid and read/tamper cross-tenant. Founder-only usage today
-- is NOT sufficient justification to retain the latent vulnerability
-- before subscriber access.
--
-- Fix: a reusable guard, injected as the first statement of each
-- affected function. The guard rejects only a JWT caller (auth.uid() not
-- null) that claims a tenant/owner uuid different from its own uid.
-- Internal/service_role/edge callers (auth.uid() null) pass through, so
-- no legitimate same-tenant, service_role or parent-SECDEF call is broken.
--
-- Model: single-tenant, tenant_id = auth.uid(); founder_principals maps
-- auth users. Object-keyed functions resolve the OBJECT's tenant
-- (not the actor param) so the real resource is protected.
--
-- This script is IDEMPOTENT: each function is skipped if it already
-- contains fn_reject_cross_tenant. Safe to re-run.
-- =====================================================================

-- ---------- Reusable guard helper ----------
CREATE OR REPLACE FUNCTION public.fn_reject_cross_tenant(p_claimed uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
STABLE
AS $$
BEGIN
  IF auth.uid() IS NOT NULL AND p_claimed IS NOT NULL AND p_claimed <> auth.uid() THEN
    RAISE EXCEPTION 'cross_tenant_denied' USING errcode = '42501';
  END IF;
END;
$$;
REVOKE EXECUTE ON FUNCTION public.fn_reject_cross_tenant(uuid) FROM anon, PUBLIC;
GRANT  EXECUTE ON FUNCTION public.fn_reject_cross_tenant(uuid) TO authenticated, service_role;

-- ---------- Guard injector ----------
-- For plpgsql: inject "PERFORM fn_reject_cross_tenant(<expr>);" after the
-- first BEGIN/begin. For LANGUAGE sql: inject "SELECT fn_reject_cross_tenant(<expr>);"
-- as the first statement after the opening $function$ dollar-quote.
DO $inject$
DECLARE
  m jsonb := jsonb_build_object(
    -- guard on the supplied tenant/owner/user param (insert keyed by that param)
    'fn_media_register_source_asset','p_tenant',
    'fn_ci_brand_asset_put','p_tenant',
    'fn_learning_memory_note','p_tenant',
    'fn_persist_reference_image','p_tenant',
    'fn_set_ecommerce_destination','p_user_id',
    'fn_ad_static_creative_prepare','p_tenant',
    'fn_autonomous_discovery_plan','p_user_id',
    'fn_high_potential_eligibility','p_tenant',
    'fn_marketing_director_strategy','p_tenant',
    'fn_pmc_evaluate','p_tenant',
    'fn_ppf_evaluate','p_tenant',
    'fn_pricesapi_monitor_refresh_plan','p_tenant',
    'fn_variant_vision_designation','p_tenant',
    -- guard on the OBJECT's tenant (resource identified by an object uuid)
    'fn_revoke_spend_authority','(SELECT tenant_id FROM public.marketing_spend_authority WHERE id=p_authority_id)',
    'fn_ci_concept_truth_gate','(SELECT tenant_id FROM public.creative_concepts WHERE id=p_concept_id)',
    'fn_ad_studio_select_test_angle','(SELECT tenant_id FROM public.ad_studio_angles WHERE brief_id=p_brief_id LIMIT 1)',
    'fn_link_candidate_supplier','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_ad_compile_render_spec','(SELECT tenant_id FROM public.media_video_jobs WHERE id=p_video_job_id)',
    'fn_ad_compile_static_composition','(SELECT tenant_id FROM public.media_image_jobs WHERE id=p_job_id)',
    'fn_ad_production_plan_internal','(SELECT tenant_id FROM public.media_video_jobs WHERE id=p_video_job_id)',
    'fn_ci_concept_approvable','(SELECT tenant_id FROM public.creative_concepts WHERE id=p_concept_id)',
    'fn_ci_concept_next_action','(SELECT tenant_id FROM public.creative_concepts WHERE id=p_concept_id)',
    'fn_ci_design_director_correction','(SELECT tenant_id FROM public.creative_concepts WHERE id=p_concept_id)',
    'fn_ci_platform_fit_gate','(SELECT tenant_id FROM public.creative_concepts WHERE id=p_concept_id)',
    'fn_ci_product_identity_gate','(SELECT tenant_id FROM public.creative_concept_generations WHERE id=p_generation_id)',
    'fn_ci_design_quality_evaluate','(SELECT tenant_id FROM public.creative_concept_generations WHERE id=p_generation_id)',
    'fn_ci_premium_quality_evaluate','(SELECT tenant_id FROM public.creative_concept_generations WHERE id=p_generation_id)',
    'fn_ci_quality_judge','(SELECT tenant_id FROM public.creative_concept_generations WHERE id=p_generation_id)',
    'fn_derive_concrete_product_identity','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_media_claim_gate','(SELECT tenant_id FROM public.ad_studio_angles WHERE id=p_angle_id)',
    'fn_media_generation_result','(SELECT tenant_id FROM public.media_assets WHERE id=p_asset_id)',
    'fn_media_product_card_source_verified','(SELECT tenant_id FROM public.media_assets WHERE id=p_asset_id)',
    'fn_media_production_ready','(SELECT tenant_id FROM public.media_video_jobs WHERE id=p_video_job_id)',
    'fn_media_quality_gates','(SELECT tenant_id FROM public.media_video_jobs WHERE id=p_video_job_id)',
    'fn_media_video_claim_gate','(SELECT tenant_id FROM public.media_video_jobs WHERE id=p_video_job_id)',
    'fn_ad_studio_platform_variants','(SELECT tenant_id FROM public.ad_studio_angles WHERE id=p_angle_id)',
    'fn_product_commercial_rights','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_product_compliance_resolve','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_product_decision_customer','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_product_identity_resolution','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_product_supplier_identity','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_rank_candidate_fulfilment','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_resolve_authorised_ai_reference','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_store_website_product','(SELECT user_id FROM public.commerce_products WHERE id=p_product_id)',
    'fn_supplier_suitability_assessment','(SELECT user_id FROM public.commerce_products WHERE id=p_product)',
    'fn_pricesapi_monitor_refresh_plan','p_tenant',
    'fn_variant_vision_designation','p_tenant',
    'fn_creative_quality_review','coalesce((SELECT tenant_id FROM public.media_video_jobs WHERE id=p_id),(SELECT tenant_id FROM public.media_assets WHERE id=p_id))'
  );
  k text; v_expr text; v_def text; v_new text; v_oids oid[]; v_lang name;
BEGIN
  FOR k IN SELECT jsonb_object_keys(m) LOOP
    v_expr := m->>k;
    SELECT array_agg(p.oid) INTO v_oids
      FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
      WHERE n.nspname='public' AND p.proname=k;
    IF v_oids IS NULL OR array_length(v_oids,1) <> 1 THEN CONTINUE; END IF;  -- skip missing / overloaded
    SELECT l.lanname INTO v_lang FROM pg_proc p JOIN pg_language l ON l.oid=p.prolang WHERE p.oid=v_oids[1];
    v_def := pg_get_functiondef(v_oids[1]);
    IF v_def ~ 'fn_reject_cross_tenant' THEN CONTINUE; END IF;  -- idempotent
    IF v_lang = 'sql' THEN
      v_new := regexp_replace(v_def, '\$function\$', '$function$'||chr(10)||'  SELECT public.fn_reject_cross_tenant('||v_expr||');', 1, 1);
    ELSE
      v_new := regexp_replace(v_def, '\mbegin\M', 'begin'||chr(10)||'  PERFORM public.fn_reject_cross_tenant('||v_expr||');', 1, 1, 'i');
    END IF;
    IF v_new = v_def THEN CONTINUE; END IF;
    EXECUTE v_new;
  END LOOP;
END $inject$;

-- Verification (run manually):
--   SELECT p.proname FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
--   WHERE n.nspname='public' AND p.prosrc ~ 'fn_reject_cross_tenant' ORDER BY 1;
-- Expect the ~46 guarded helpers. Behavioural: a JWT caller whose
-- auth.uid() <> the object/tenant is rejected (42501); founder and
-- service_role pass. Verified live 2027-01-02.
