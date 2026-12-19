-- mig_518_be661_google_search_demand_restgate
-- Clickstream final-safety closeout, Area 1. No chargeable calls. Idempotent. Non-destructive.
--
-- DEFECT (found during the mig_516/517 regression RLS test): 34 SEARCH_DEMAND signals are owned by the
-- global intelligence tenant with visibility='GLOBAL_SAFE'. All 34 are GOOGLE-ADS-DERIVED
-- (provenance.derivation='GOOGLE_ADS_via_DATAFORSEO'), whose upstream DISPLAY rights are UNCLEARED
-- (catalogue_source_rights 'DATAFORSEO' display=false/display_derived=false; GPD.01 pending).
-- The commerce_signals_global_read RLS policy grants authenticated (subscriber) role SELECT on
-- (user_id=global AND visibility='GLOBAL_SAFE'). So a subscriber hitting PostgREST directly on
-- commerce_signals could read uncleared Google-derived demand values, bypassing the application
-- readers' display-rights gates (those readers are SECURITY DEFINER and gate display correctly, but the
-- raw REST/RLS path does not). That is an unauthorized-readable condition.
--
-- FIX (smallest safe, non-destructive, reversible): set visibility='TENANT_PRIVATE' on exactly those 34
-- Google-derived SEARCH_DEMAND rows. A global-tenant row with TENANT_PRIVATE is readable only by the
-- service role (commerce_signals_global_read needs GLOBAL_SAFE; commerce_signals_select_own needs
-- auth.uid()=user_id, which no subscriber satisfies for the global tenant) -> the direct REST/RLS leak
-- is closed. Verified that NO reader filters on visibility='GLOBAL_SAFE' (all SEARCH_DEMAND readers are
-- SECURITY DEFINER and bypass RLS), so internal analytics + the opportunity engine are unaffected; they
-- continue to read the rows and gate DISPLAY by catalogue_source_rights as before. Evidence is retained
-- (no deletion); provenance is annotated with the gate + reason for auditability. Reversible when GPD.01
-- display rights clear.
--
-- Scope: ONLY Google-Ads-derived SEARCH_DEMAND rows that are currently GLOBAL_SAFE. The 9 Amazon-Labs
-- (dataforseo_labs) SEARCH_DEMAND rows are already TENANT_PRIVATE and are untouched. No other signal type,
-- no RLS policy, no reader, no scoring path, and no canonical gate is modified.

UPDATE public.commerce_signals
   SET visibility = 'TENANT_PRIVATE',
       provenance = coalesce(provenance,'{}'::jsonb) || jsonb_build_object(
         'display','DISABLED',
         'display_gate','DISPLAY_PENDING_RIGHTS_GPD01',
         'rest_gate','restricted to service-role/internal; Google-Ads upstream display rights uncleared (GPD.01)',
         'gated_by','mig_518','gated_at', now()),
       updated_at = now()
 WHERE signal_type = 'SEARCH_DEMAND'
   AND visibility = 'GLOBAL_SAFE'
   AND user_id = public.fn_global_intelligence_uid()
   AND coalesce(provenance->>'derivation','') ILIKE '%GOOGLE_ADS%';
