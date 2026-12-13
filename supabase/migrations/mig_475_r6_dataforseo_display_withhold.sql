-- mig_475_r6 — DataForSEO subscriber-display enforcement (Assignment R §6)
-- Defect: the subscriber reader fn_ecommerce_product_intelligence_core withholds a source from
-- customer display only when catalogue_source_rights.display_derived_cleared=false. P5-§1 (2026-12-11)
-- flipped DATAFORSEO.display_derived_cleared=TRUE on the Nov-20 PROVIDER resale-to-clients grant, so the
-- reader would show DataForSEO-derived search-demand to subscribers. The 13 Dec legal counsel (Gmail
-- 1a27044d26774631) confirms provider permission is necessary-not-sufficient: no upstream Google grant,
-- warranty excludes use-case/display lawfulness. Per Q §1 / R §6 Search-Volume subscriber DISPLAY must
-- stay withheld pending a documented legal/upstream determination.
-- Fix (structural, via the existing reader gate): record the PROVIDER-level display grant separately so it
-- is preserved, and set the EFFECTIVE customer-display clearance (display_derived_cleared) to FALSE for
-- DataForSEO so the reader withholds it. Independently-licensed PricesAPI/Kalodata/CJ are untouched.

ALTER TABLE public.catalogue_source_rights
  ADD COLUMN IF NOT EXISTS provider_display_grant boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN public.catalogue_source_rights.provider_display_grant IS
  'Provider-level display/resale-to-clients grant (what the data PROVIDER permits). Distinct from display_derived_cleared, which is the EFFECTIVE customer-display clearance and additionally requires upstream/third-party display rights. A source may have provider_display_grant=TRUE while display_derived_cleared=FALSE when an upstream/legal determination is pending (e.g. DataForSEO + Google).';

-- Preserve each source's pre-existing provider-level display grant before adjusting effective clearance.
UPDATE public.catalogue_source_rights
  SET provider_display_grant = coalesce(display_derived_cleared,false);

-- Withhold DataForSEO customer display (effective clearance FALSE) pending the documented legal determination;
-- provider grant preserved in provider_display_grant=TRUE + analyse_cleared=TRUE (internal analysis unaffected).
UPDATE public.catalogue_source_rights
  SET display_derived_cleared = false,
      note = note || ' || R §6 2026-12-13: EFFECTIVE customer-display clearance set FALSE so the subscriber reader fn_ecommerce_product_intelligence_core withholds DataForSEO-derived search-demand (display_derived_cleared=false -> DISPLAY_PENDING_RIGHTS; strength/detail nulled). PROVIDER-level resale-to-clients grant PRESERVED (provider_display_grant=TRUE + analyse_cleared=TRUE; internal analysis unaffected). Display stays withheld pending a documented legal/upstream determination (13 Dec counsel: provider permission necessary-not-sufficient). Re-enable only on that determination, not on provider permission alone.',
      updated_at = now()
  WHERE source_provider = 'DATAFORSEO';
