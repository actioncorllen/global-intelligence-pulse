-- STRATELOQ — BE373. Bright Data permission reconciliation against the actual ticket #764233 wording.
-- Applied to production via authenticated execute_sql; recorded in supabase_migrations.schema_migrations
-- (version 20261201190000). Version-controlled source. Builds on BE372/mig_397. GOLD 11/22 unchanged.
--
-- PRIMARY SOURCE (§1): ticket #764233 (Alp Baruch, 2026-12-01) was independently retrieved by ChatGPT and
-- supplied verbatim by the founder. Claude did NOT access Gmail (the connector required re-authentication).
-- Verbatim extracts recorded on the BRIGHTDATA catalogue_source_rights row (rights_evidence):
--   (1) "The described use case is generally permissible, however if you intend to display or otherwise
--        commercialize raw or near-raw Bright Data outputs, snippets, excerpts, search results, datasets, or
--        source content to end users, we should review the exact product and use case and document the permitted
--        scope in a specific Order Form or enterprise agreement."
--   (2) "Bright Data does not grant rights in third-party websites, search engines, data providers, or
--        third-party content beyond the rights expressly provided under our agreement."
--   (3) "Bright Data's standard terms do not generally require deletion of independently created derived
--        structured data solely because the Bright Data subscription ends."
--   Retention subject to applicable law, third-party rights, Order Forms and product-specific restrictions.
--
-- RECONCILIATION OUTCOME: the BE372 flags were already consistent with this wording and NO flag permitted a
-- bypass of the upstream restriction. Confirmed:
--   * analyse_cleared=true + display_derived_cleared=true  <= "the described use case is generally permissible"
--     (independently-derived AGGREGATE intelligence in authenticated paying-member workspaces).
--   * display_cleared=false + redistribute_raw_cleared=false + commercial_redistribution_cleared=false  <= raw/
--     near-raw outputs, snippets, excerpts, search results, datasets, source content to end users REQUIRE a signed
--     Order Form / enterprise agreement. display_cleared is the hard gate; flipping it requires an Order Form, NOT
--     mere founder authorization (recorded in the note).
--   * display_cache_images_cleared=false + reuse_creative_cleared=false  <= no third-party content rights granted.
--   * SERP density is internal-reference only (a derived count), never surfaced to end users as search results
--     without an Order Form (capability registry coverage_type=REFERENCE; fn emits counts only, never result items).
-- Derived structured data retention is permitted (subject to law/third-party rights/Order Forms/product restrictions).
--
-- === 1. UPDATE catalogue_source_rights BRIGHTDATA — note + rights_evidence (verbatim extracts); flags UNCHANGED ===
UPDATE public.catalogue_source_rights SET
  note = 'BE372/BE373: Bright Data as an ADDITIONAL market-intelligence provider. Reconciled against the actual ticket #764233 wording (Alp Baruch, 2026-12-01; primary source independently retrieved by ChatGPT and supplied by the founder — Claude did NOT access Gmail). GENERALLY PERMISSIBLE: the described derived-intelligence SaaS use case (independently-derived AGGREGATE product intelligence in authenticated paying-member workspaces) => analyse_cleared + display_derived_cleared. ORDER FORM / ENTERPRISE AGREEMENT REQUIRED before displaying or commercializing to end users any raw or near-raw outputs, snippets, excerpts, search results, datasets, or source content => display_cleared / redistribute_raw / commercial_redistribution stay FALSE; flipping display_cleared requires a signed Order Form, NOT mere founder authorization. THIRD-PARTY CONTENT: Bright Data grants no rights in third-party websites, search engines, data providers or third-party content => display_cache_images / reuse_creative FALSE. RETENTION: Bright Data standard terms do not generally require deletion of independently created derived structured data on subscription end, subject to applicable law, third-party rights, Order Forms and product-specific restrictions. SERP density is INTERNAL-REFERENCE only (a derived count), never surfaced to end users as search results without an Order Form. Not a supplier-candidate source.',
  rights_evidence = 'Primary source: ticket #764233 (Alp Baruch, 2026-12-01), independently retrieved by ChatGPT and supplied verbatim by the founder (Claude did not access Gmail). Verbatim extracts: (1) "The described use case is generally permissible, however if you intend to display or otherwise commercialize raw or near-raw Bright Data outputs, snippets, excerpts, search results, datasets, or source content to end users, we should review the exact product and use case and document the permitted scope in a specific Order Form or enterprise agreement." (2) "Bright Data does not grant rights in third-party websites, search engines, data providers, or third-party content beyond the rights expressly provided under our agreement." (3) "Bright Data''s standard terms do not generally require deletion of independently created derived structured data solely because the Bright Data subscription ends." Retention subject to applicable law, third-party rights, Order Forms, product-specific restrictions.',
  updated_at = now()
WHERE source_provider='BRIGHTDATA';

-- === 2. CREATE OR REPLACE fn_brightdata_integration_readiness (v2) ===
-- Adds a source_specific_restrictions object (Order-Form-gated outputs; third-party-content exclusion; derived
-- retention; SERP internal-reference) + primary_source attribution. live_calls_permitted stays FALSE. Full body
-- is the deployed definition (pulse_brightdata_integration_readiness_v2). No other BE372 object changed.
--
-- VERIFICATION (prod): fn_brightdata_integration_selftest still 12/12 (flags/readiness fields unchanged);
-- regression unaffected. No live call; no credentials; no spend. GOLD 11/22 unchanged; no GPD gate marked DONE.
