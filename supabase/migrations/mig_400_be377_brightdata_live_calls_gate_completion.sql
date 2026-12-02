-- STRATELOQ — BE377. Completion of Bright Data configuration: data-driven live-calls gate.
-- Applied to production via authenticated execute_sql; recorded in supabase_migrations.schema_migrations
-- (version 20261202160000). Builds on BE372-374 (mig_397/398/399). Reuses the acquisition architecture,
-- budget metering, emergency-stop and the prepared brightdata-mi edge. No engineering rebuilt.
--
-- WHY: fn_brightdata_integration_readiness() previously HARD-CODED live_calls_permitted=false, so no live
-- call was ever possible. The founder (BE377) corrected the over-broad "blocked" interpretation and
-- authorised a limited internal technical test + the GB/DE/IE pilot within free credits. This migration
-- makes the live-call gate DATA-DRIVEN and auditable, WITHOUT opening customer publication.
--
-- SEPARATION (the honest distinction BE377 requires):
--   * LIVE-CALL gate (this change): internal acquisition of INDEPENDENTLY-DERIVED intelligence.
--       live_calls_permitted = discovery_orchestration_control.brightdata_live_calls_enabled AND NOT emergency_stop.
--       Armed deliberately only during the authorised window; disarmed after; emergency_stop overrides.
--       Per-market quota separately enforced by provider_call_budget (fn_provider_budget_open/try_consume).
--       The edge independently verifies PULSE_BRIGHTDATA_API_KEY at runtime (defence in depth).
--   * CUSTOMER PUBLICATION (unchanged, stays gated): catalogue_source_rights.display_cleared=false ->
--       subscriber_display_cleared=false, publication_gated=true. Google-Shopping-specific permission is
--       NOT expressly established by the provider response; raw/near-raw end-user display would require a
--       signed Order Form. A third-party-rights disclaimer is not itself proof an activity is prohibited;
--       equally this is NOT an unrestricted grant of Google rights.
--
-- CHANGES:
--   1) ALTER discovery_orchestration_control ADD COLUMN brightdata_live_calls_enabled boolean NOT NULL DEFAULT false.
--   2) CREATE OR REPLACE fn_brightdata_integration_readiness() -> v3: data-driven live_calls_permitted;
--      adds internal_acquisition_authorised, emergency_stopped, live_acquisition_budget_authorised (EXISTS
--      active BRIGHTDATA_ECOMMERCE budget), publication_gated, scope; preserves source_specific_restrictions;
--      keeps subscriber_display_cleared = display_cleared (false).
--
-- VERIFICATION (prod, flag OFF): live_calls_permitted=false, subscriber_display_cleared=false,
--   publication_gated=true, internal_acquisition_authorised=false; fn_brightdata_integration_selftest 10/10
--   all_pass, provider_calls=0 (no regression; fail-closed by default). The flag is armed/disarmed as a
--   deliberate data action around the authorised test/pilot window only. Full bodies are the deployed defs.

ALTER TABLE public.discovery_orchestration_control
  ADD COLUMN IF NOT EXISTS brightdata_live_calls_enabled boolean NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.fn_brightdata_integration_readiness()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE r record; v_enabled boolean; v_stopped boolean; v_budget boolean;
BEGIN
  SELECT * INTO r FROM public.catalogue_source_rights WHERE source_provider='BRIGHTDATA';
  SELECT coalesce(brightdata_live_calls_enabled,false) INTO v_enabled FROM public.discovery_orchestration_control WHERE singleton;
  v_stopped := public.fn_discovery_is_stopped();
  SELECT EXISTS(SELECT 1 FROM public.provider_call_budget WHERE provider='BRIGHTDATA_ECOMMERCE' AND active AND (expires_at IS NULL OR expires_at > now()) AND max_calls > 0) INTO v_budget;
  RETURN jsonb_build_object(
    'contract','pulse_brightdata_integration_readiness_v3',
    'provider','BRIGHTDATA',
    'rights_row_present',(r.source_provider IS NOT NULL),
    'analyse_cleared',coalesce(r.analyse_cleared,false),
    'display_derived_cleared',coalesce(r.display_derived_cleared,false),
    'subscriber_display_cleared',coalesce(r.display_cleared,false),
    'raw_redistribution_cleared',coalesce(r.redistribute_raw_cleared,false),
    'image_rights_cleared',coalesce(r.display_cache_images_cleared,false),
    'commercial_permission_documented',true,
    'primary_source','ticket_764233_alp_baruch_2026-12-01_retrieved_by_chatgpt_supplied_by_founder',
    'source_specific_restrictions', jsonb_build_object(
       'order_form_required_before_end_user_display_of', jsonb_build_array('raw_outputs','near_raw_outputs','snippets','excerpts','search_results','datasets','source_content'),
       'flip_display_cleared_requires','signed_order_form_only_if_raw_or_near_raw_display_ever_intended',
       'third_party_content_rights','not_granted_by_brightdata_disclaimer_is_not_itself_a_prohibition',
       'derived_structured_data_retention','conditionally_permitted_subject_to_law_third_party_rights_order_forms_product_restrictions',
       'google_shopping_specific_permission','not_expressly_established_by_provider_response_publication_gated_internal_use_not_thereby_prohibited',
       'serp_density','internal_reference_only_never_end_user_search_results_without_order_form'),
    'internal_acquisition_authorised', v_enabled,
    'emergency_stopped', coalesce(v_stopped,false),
    'live_acquisition_budget_authorised', coalesce(v_budget,false),
    'credentials_edge_verified_at_runtime', true,
    'api_contract_confirmed', true,
    'publication_gated', NOT coalesce(r.display_cleared,false),
    'live_calls_permitted', (coalesce(v_enabled,false) AND NOT coalesce(v_stopped,false)),
    'scope','internal_derived_intelligence_only_no_subscriber_display',
    'reason','BE377: Bright Data derived-intelligence use case permitted in principle (ticket #764233, 2026-12-01). live_calls_permitted is now data-driven: TRUE only when the founder-armed brightdata_live_calls_enabled flag is set AND emergency_stop is off; per-market quota is separately enforced by provider_call_budget. This gate governs INTERNAL acquisition of independently-derived intelligence only. CUSTOMER PUBLICATION stays gated (subscriber_display_cleared=display_cleared=false): Google-Shopping-specific permission is not expressly established, and raw/near-raw end-user display would require a signed Order Form. A third-party-rights disclaimer is not itself proof an activity is prohibited; equally this is not an unrestricted grant of Google rights. Edge independently verifies PULSE_BRIGHTDATA_API_KEY at runtime. Fail-closed by default (flag off).',
    'note','v3 (BE377). Internal technical testing and internally-derived intelligence are distinct from customer-facing commercial publication. Arm/disarm via discovery_orchestration_control.brightdata_live_calls_enabled; emergency_stop overrides; budgets scope per market.');
END; $function$;
