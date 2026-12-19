-- mig_519_be662_commerce_visibility_rights_aware_failclosed.sql
-- BE662 — Final Demand Visibility Protection
--
-- PROBLEM (residual vulnerability flagged in BE661 / mig_518 closeout):
--   The BEFORE INSERT trigger fn_stamp_commerce_visibility() blanket-stamped
--   visibility = GLOBAL_SAFE for EVERY global-tenant-owned commerce_signals row.
--   GLOBAL_SAFE rows are directly REST-readable by any authenticated subscriber
--   via RLS policy commerce_signals_global_read
--     USING (user_id = fn_global_intelligence_uid() AND visibility = 'GLOBAL_SAFE').
--   Consequently, any FUTURE global-owned ingestion of provider-derived evidence
--   whose commercial display rights are NOT cleared (e.g. Google-derived
--   SEARCH_DEMAND via DataForSEO, pending GPD.01) would AUTOMATICALLY re-enter the
--   subscriber-readable pool — re-opening the leak that mig_518 closed by hand.
--   The trigger also fired on INSERT only, so an UPDATE/UPSERT setting
--   visibility='GLOBAL_SAFE' was never re-checked.
--
-- FIX (smallest safe, permanent, rights-aware, fail-closed — reuses the EXISTING
--      rights registry catalogue_source_rights and the EXISTING visibility
--      architecture; introduces NO parallel permissions system):
--   1. Add one boolean to the rights registry: shared_pool_display_cleared,
--      DEFAULT false. This is the fail-closed default: any source not explicitly
--      marked eligible (missing / unknown / uncleared) cannot enter GLOBAL_SAFE.
--   2. Backfill = true ONLY for the two sources already legitimately in the
--      subscriber-readable shared pool at the time of this migration:
--        - META_AD_LIBRARY  (ADVERTISING_ACTIVITY, 440 rows, GLOBAL_SAFE)
--        - EBAY_BROWSE_API  (MARKETPLACE_ACTIVITY, 2079 rows, GLOBAL_SAFE)
--      No new clearance is asserted; this encodes the existing accepted state.
--   3. Make the visibility trigger rights-aware: a global-owned row becomes
--      GLOBAL_SAFE ONLY when its resolved provider source is
--      shared_pool_display_cleared = true in the registry; otherwise it fails
--      closed to TENANT_PRIVATE. Clickstream-family signals are ALWAYS
--      founder-private regardless of source (defence in depth). The recompute is
--      deterministic and runs on BOTH INSERT and UPDATE, so unauthorized
--      visibility cannot be introduced through INSERT, UPDATE, UPSERT,
--      re-ingestion, or any existing ingestion function (all funnel through this
--      single trigger).
--
-- PRESERVED / NOT CHANGED by this migration:
--   - Legitimately authorized shared intelligence (eBay Browse 2079 + Meta Ad
--     Library 440) stays GLOBAL_SAFE and subscriber-readable.
--   - Tenant-owned rows stay TENANT_PRIVATE exactly as before (tenant isolation).
--   - Subscriber-facing SECURITY DEFINER readers keep their OWN independent rights
--     gates (they bypass RLS and read all rows; this trigger is a second,
--     independent RLS-layer control). No reader logic is altered here.
--   - Existing rows at rest are untouched (the trigger only runs on write).
--   - No canonical scoring, promotion gate, or display-rights clearance is changed.
--     commercial_display_active and all other rights flags are left as-is.

BEGIN;

-- 1. Rights-registry column (fail-closed default) --------------------------------
ALTER TABLE public.catalogue_source_rights
  ADD COLUMN IF NOT EXISTS shared_pool_display_cleared boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.catalogue_source_rights.shared_pool_display_cleared IS
  'BE662: when TRUE, global-tenant-owned commerce_signals derived from this source '
  'may be stamped GLOBAL_SAFE (subscriber-readable shared pool). DEFAULT false = '
  'fail closed: unknown/uncleared sources never enter the shared pool. This governs '
  'ONLY the RLS shared-pool stamp; subscriber-facing readers enforce their own '
  'independent display-rights gates.';

-- 2. Backfill the two sources already legitimately in the shared pool -------------
--    META_AD_LIBRARY already exists as a registry key.
UPDATE public.catalogue_source_rights
  SET shared_pool_display_cleared = true, updated_at = now()
  WHERE source_provider = 'META_AD_LIBRARY';

--    EBAY_BROWSE_API is the provenance token used by the eBay marketplace
--    observations; add it as an explicit registry row (all commercial/raw display
--    flags remain FALSE — only the narrow shared-pool stamp is granted).
INSERT INTO public.catalogue_source_rights
  (source_provider, commercial_redistribution_cleared, display_cleared, analyse_cleared,
   display_derived_cleared, display_cache_images_cleared, redistribute_raw_cleared,
   reuse_creative_cleared, candidate_source_enabled, provider_display_grant,
   commercial_display_active, shared_pool_display_cleared, note, updated_at)
VALUES
  ('EBAY_BROWSE_API', false, false, false, false, false, false, false, false, false,
   false, true,
   'eBay Browse API public marketplace observations. Aggregate shared-pool eligible '
   '(narrow non-identifying activity signal) per prior eBay rights review. Raw/'
   'commercial display NOT cleared; subscriber-facing readers gate independently.',
   now())
ON CONFLICT (source_provider) DO UPDATE
  SET shared_pool_display_cleared = true, updated_at = now();

-- 3. Rights-aware, fail-closed visibility trigger function -----------------------
--    SECURITY DEFINER (owned by postgres) so the registry lookup is deterministic
--    regardless of the calling role; RLS on catalogue_source_rights is not FORCED,
--    so the postgres owner reads it reliably. search_path '' + fully-qualified.
CREATE OR REPLACE FUNCTION public.fn_stamp_commerce_visibility()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_token text;
  v_vis   text := 'TENANT_PRIVATE';   -- fail closed by default
BEGIN
  IF NEW.user_id = public.fn_global_intelligence_uid() THEN
    -- Clickstream-family evidence is ALWAYS founder-private, never shared pool.
    IF NEW.signal_type IS NOT NULL AND NEW.signal_type ILIKE '%CLICKSTREAM%' THEN
      v_vis := 'TENANT_PRIVATE';
    ELSE
      v_token := upper(btrim(coalesce(
                   NEW.provenance->>'source',
                   NEW.provenance->>'provider',
                   NEW.provenance->>'derivation', '')));
      IF v_token <> '' AND EXISTS (
           SELECT 1 FROM public.catalogue_source_rights r
           WHERE upper(r.source_provider) = v_token
             AND r.shared_pool_display_cleared IS TRUE
         ) THEN
        v_vis := 'GLOBAL_SAFE';
      ELSE
        v_vis := 'TENANT_PRIVATE';   -- missing/unknown/uncleared source -> fail closed
      END IF;
    END IF;
  ELSE
    v_vis := 'TENANT_PRIVATE';        -- tenant-owned: always private (isolation)
  END IF;

  NEW.visibility := v_vis;
  RETURN NEW;
END; $function$;

-- 4. Enforce on UPDATE as well as INSERT -----------------------------------------
--    (existing BEFORE INSERT trigger commerce_signals_visibility is unchanged and
--    continues to use the replaced function.)
DROP TRIGGER IF EXISTS commerce_signals_visibility_upd ON public.commerce_signals;
CREATE TRIGGER commerce_signals_visibility_upd
  BEFORE UPDATE ON public.commerce_signals
  FOR EACH ROW EXECUTE FUNCTION public.fn_stamp_commerce_visibility();

COMMIT;
