-- mig_520_be662_sharedpool_rights_reconciliation_failclosed.sql
-- BE662 — Shared-Pool Rights Reconciliation
--
-- CORRECTION TO mig_519: that migration set shared_pool_display_cleared = true for
-- EBAY_BROWSE_API and META_AD_LIBRARY on the rationale that those rows were ALREADY
-- GLOBAL_SAFE ("existing accepted state"). Existing accessibility is NOT evidence of
-- licensing authorization. Reconciling against the rights register:
--
--   EBAY (register rights_evidence, EBAY_MARKETPLACE row): "Per the eBay API License
--     Agreement ... displaying derived marketplace intelligence to SaaS subscribers,
--     caching/display of listing images, and aggregated price/listing/seller statistics
--     require WRITTEN eBay approval ... All publication dimensions FALSE until written
--     eBay approval." No such written approval is on file.
--   META_AD_LIBRARY (register): "Public ad transparency (EU/UK); Meta platform terms for
--     commercial SaaS display to confirm." Display to subscribers is UNCONFIRMED.
--
-- The GLOBAL_SAFE rows are raw, identifying provider records a subscriber can read
-- directly over REST via RLS policy commerce_signals_global_read: eBay = full listing
-- (title, price, image_url, direct item_web_url); Meta = ad_id, page_id, advertiser page
-- name, ad-archive link. That is exactly the display the eBay agreement reserves to
-- written approval and that Meta terms leave unconfirmed. Documented rights do NOT
-- explicitly authorize subscriber access -> FAIL CLOSED for both sources.
--
-- This migration (non-destructive, reversible):
--   1. Revert shared_pool_display_cleared -> false for both sources (future ingestion
--      fails closed), and record the determination in the rights register.
--   2. Re-stamp the existing GLOBAL_SAFE eBay/Meta rows -> TENANT_PRIVATE, removing them
--      from direct subscriber REST. The rows are PRESERVED (no deletion) with a provenance
--      annotation; internal research + subscriber-facing SECURITY DEFINER readers (which
--      already exclude eBay via analyse_cleared=false and withhold Meta as NOT_AUTHORISED)
--      are unaffected (they bypass RLS).
--
-- NOT changed: no evidence deleted; no new permission invented; no genuinely authorized
-- derived intelligence disabled; canonical scoring untouched (fn_canonical_product_decision
-- does not read commerce_signals); GOLD 11/22; GPD.06 OPEN; clickstream disabled; budget
-- locks. After this migration the GLOBAL_SAFE subscriber-readable pool is EMPTY — the
-- correct fail-closed state until a source is genuinely cleared for subscriber display.

BEGIN;

-- 1. Revert the shared-pool permission + record the determination ------------------
UPDATE public.catalogue_source_rights
  SET shared_pool_display_cleared = false,
      note = 'BE662 reconciliation (mig_520): shared_pool_display_cleared reverted to FALSE. '
             'eBay API License Agreement reserves SaaS-subscriber display of derived marketplace '
             'intelligence, listing images and aggregated price/listing/seller statistics to WRITTEN '
             'eBay approval (see EBAY_MARKETPLACE rights_evidence); none on file. Raw Browse observations '
             'retained for internal candidate identification / original assessment only; NOT subscriber-'
             'accessible. Existing GLOBAL_SAFE rows re-stamped TENANT_PRIVATE.',
      rights_evidence = 'eBay Browse API public listing data under account-deletion exemption (no member '
             'identifiers). Subscriber display/redistribution requires written eBay approval per the eBay '
             'API License Agreement; not granted. All display dimensions FALSE.',
      updated_at = now()
  WHERE source_provider = 'EBAY_BROWSE_API';

UPDATE public.catalogue_source_rights
  SET shared_pool_display_cleared = false,
      note = 'BE662 reconciliation (mig_520): shared_pool_display_cleared reverted to FALSE. Public EU/UK '
             'ad-transparency data; Meta Platform Terms for commercial SaaS display of advertiser observations '
             'UNCONFIRMED (no documented clearance). Advertiser observations retained for internal analysis only; '
             'subscriber-facing ad-evidence reader independently withholds (NOT_AUTHORISED). Existing GLOBAL_SAFE '
             'rows re-stamped TENANT_PRIVATE.',
      rights_evidence = 'Meta Ad Library public ad transparency (EU/UK). Commercial SaaS display of advertiser '
             'observations to subscribers UNCONFIRMED under Meta Platform Terms; not cleared. All display dimensions FALSE.',
      updated_at = now()
  WHERE source_provider = 'META_AD_LIBRARY';

-- 2. Re-stamp existing GLOBAL_SAFE eBay/Meta rows -> TENANT_PRIVATE (rows preserved) --
--    The BEFORE UPDATE visibility trigger (mig_519) deterministically recomputes
--    visibility from the now-false registry flag; we also set it explicitly for clarity.
UPDATE public.commerce_signals
  SET visibility = 'TENANT_PRIVATE',
      provenance = provenance || jsonb_build_object(
        'display_gate', 'DISPLAY_PENDING_RIGHTS',
        'gated_by', 'mig_520_be662',
        'gated_reason', 'subscriber display not authorized by documented provider rights',
        'shared_pool_revoked_at', to_jsonb(now()))
  WHERE user_id = public.fn_global_intelligence_uid()
    AND visibility = 'GLOBAL_SAFE'
    AND signal_type IN ('MARKETPLACE_ACTIVITY','ADVERTISING_ACTIVITY');

COMMIT;
