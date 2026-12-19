-- mig_515_be661_clickstream_supplier_authority_record
-- DataForSEO Clickstream controlled-pilot (2026-12-19) -- durable rights determination record.
-- No chargeable calls in this migration. Idempotent (UPDATE by source_provider).
--
-- WHY: On 2026-12-19 DataForSEO's legal function (Andrii Cheban, legal@dataforseo.com) replied to the
-- 2026-12-16 Clickstream enquiry (Gmail msg 1a28e4b757673729, as conveyed by the founder; the Gmail
-- connector could not be read directly from this session -- OAuth re-auth dependency, reported honestly).
-- The reply CONFIRMS, under DataForSEO's standard commercial terms, supplier authority to:
--   * use Clickstream data for commercial purposes internally,
--   * present derived subscriber-facing values (derived/aggregated, not raw rows),
--   * retain historical values, run ongoing monitoring,
--   * perform cross-provider analytics, and apply AI-ASSISTED INFERENCE over the data.
--
-- WHAT THIS CHANGES: the note + rights_evidence are updated to record that confirmed authority.
-- WHAT THIS DELIBERATELY DOES NOT CHANGE (fail-closed, founder directive):
--   * analyse_cleared stays TRUE (already),
--   * EVERY display_* / redistribute_* / reuse_* / candidate_source flag stays FALSE.
-- The confirmed authority is DERIVED display under standard terms; it is NOT an unconditional clearance.
-- Two caveats are preserved and MUST be resolved before any subscriber-facing Clickstream activation:
--   (1) UPSTREAM PROVENANCE: the reply confirms DataForSEO's own authority; it does not itself resolve
--       every upstream panel/source licensing question end-to-end.
--   (2) CALIBRATION: Clickstream search volume is panel-derived/modelled, a DISTINCT demand dimension
--       from Amazon search demand and Kalodata social attention (DO NOT sum); it needs calibration before
--       it drives any customer-facing claim.
-- Therefore subscriber-facing Clickstream display remains DISABLED (display_derived_cleared=false) and this
-- record is internal-use authority only. Any later activation is a separate founder-approved decision.

UPDATE public.catalogue_source_rights
   SET note = 'DFS-MAX 2026-12-16 + legal confirmation 2026-12-19 (Andrii Cheban, legal@dataforseo.com; '
            || 'Gmail msg 1a28e4b757673729, founder-conveyed). Clickstream endpoints (bulk_search_volume, '
            || 'global_search_volume) via DataForSEO independent clickstream panel. SUPPLIER AUTHORITY CONFIRMED '
            || 'under standard terms for: internal commercial use; derived subscriber display; historical '
            || 'retention; ongoing monitoring; cross-provider analytics; AI-assisted inference. Separate demand '
            || 'dimension from Amazon search demand and Kalodata social attention (DO NOT sum). INTERNAL derived '
            || 'analytics only at this time; subscriber-facing Clickstream display remains DISABLED pending '
            || '(a) end-to-end upstream-provenance confirmation and (b) calibration of panel-derived volume. '
            || 'Authority is derived display under standard terms, NOT unconditional clearance.',
       rights_evidence = 'Public DataForSEO ToS + API docs (2026-12-16 review): independent panel-derived '
            || 'demand; derived analytics permitted; raw redistribution prohibited; no customer data-retention '
            || 'deadline. 2026-12-19 legal reply (Andrii Cheban, legal@dataforseo.com, re: 2026-12-16 enquiry, '
            || 'Gmail 1a28e4b757673729) confirms commercial internal use, derived subscriber display, historical '
            || 'retention, monitoring, cross-provider analytics and AI-assisted inference under standard terms. '
            || 'Reply confirms DataForSEO supplier authority; it does NOT by itself resolve all upstream panel '
            || 'provenance, and panel volume requires calibration before any customer-facing claim. Display flags '
            || 'remain FALSE (fail-closed); internal-use authority only.',
       updated_at = now()
 WHERE source_provider = 'DATAFORSEO_CLICKSTREAM';
