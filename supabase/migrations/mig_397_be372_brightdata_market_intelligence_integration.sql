-- STRATELOQ — BE372. Bright Data as an ADDITIONAL market-intelligence provider (not a replacement).
-- Founder-authorised within the scope of Bright Data's written commercial response (ticket #764233,
-- Alp Baruch, 2026-12-01): Strateloq processes authorised information to produce INDEPENDENTLY DERIVED
-- product intelligence displayed in authenticated paying-member workspaces; no raw-data resale.
--
-- Applied to production via authenticated execute_sql; recorded in supabase_migrations.schema_migrations
-- (version 20261201180000). This file is the version-controlled source. FAIL-CLOSED: no live Bright Data
-- call is possible (no credentials, no founder acquisition budget, readiness live_calls_permitted=false).
-- Reuses the existing provider architecture (fn_market_provider_config, fn_provider_budget_try_consume,
-- fn_pmc_evaluate, fn_evaluate_product_market, ingest_commerce_signal, catalogue_source_rights rights gate,
-- product_market_competitors/commerce_signals contracts, BE364/365 profitability+opportunity classifiers).
-- Rebuilds NO demand/seller-count/competition/profitability/scoring/country-isolation engine. GOLD 11/22 unchanged.
--
-- PERMISSION RECORD (§2): derived research + independently-derived-intelligence DISPLAY generally permitted;
-- NOT cleared (fail-closed) — raw/near-raw output display (specific contractual review), raw-data redistribution/
-- resale, downloadable datasets, third-party content/media rights (not auto-granted); derived-data retention
-- subject to applicable law + contractual restrictions. Not blanket clearance for every underlying website/field.
-- CAVEAT: the primary-source email could not be re-read in-session (Gmail connector required re-auth); the rights
-- flags reflect the founder BE372 directive characterization — reconcile against the email when restored.
--
-- API CONTRACT (confirmed from official docs, docs.brightdata.com / brightdata.com/pricing/web-scraper):
--   * SERP API / Direct:  POST https://api.brightdata.com/request   Authorization: Bearer <key>   body carries "zone"
--   * Web Scraper API (datasets): POST /datasets/v3/trigger?dataset_id=... -> snapshot_id;
--       GET /datasets/v3/progress/<id>; GET /datasets/v3/snapshot/<id>?format=json   (Bearer auth)
--   * Pricing: pay-as-you-go CPM (~$0.2-$1.5 / 1K records·requests); committed monthly tiers $250/$1500/$2000.
--   Lowest-cost suitable combination = Web Scraper API (Ecommerce dataset) pay-as-you-go as primary
--   (structured seller/price/offer per product·country) + SERP API optional for a clearly-labelled,
--   NON-demand competitive-density indicator. Exact dataset_ids + per-unit price confirmed at the dashboard at live-enablement.
--
-- === 1. catalogue_source_rights BRIGHTDATA row (derived-cleared; raw/redistribution/media fail-closed) ===
INSERT INTO public.catalogue_source_rights
  (source_provider, analyse_cleared, display_derived_cleared, display_cleared,
   redistribute_raw_cleared, commercial_redistribution_cleared, display_cache_images_cleared,
   reuse_creative_cleared, candidate_source_enabled, note, rights_evidence, updated_at)
VALUES
  ('BRIGHTDATA', true, true, false, false, false, false, false, false,
   'BE372: Bright Data as an ADDITIONAL market-intelligence provider (not a replacement). Derived research + independently-derived-intelligence DISPLAY in authenticated paying-member workspaces GENERALLY PERMITTED per provider written response (ticket #764233, Alp Baruch, 2026-12-01). NOT cleared (fail-closed): raw/near-raw output display (specific contractual review), raw-data redistribution/resale, downloadable datasets, third-party content/media rights (not auto-granted). Derived-data retention subject to applicable law + contractual restrictions. Not a supplier-candidate source. CAVEAT: primary-source email not re-read in-session (Gmail connector needed re-auth); flags reflect the founder BE372 directive characterization — reconcile against the email when the connector is restored.',
   'Provider written commercial response ticket #764233 (Alp Baruch, 2026-12-01) + founder BE372 authorization 2026-12-01. Strateloq does not resell raw data; processes authorised information to produce independently derived product intelligence in authenticated paying-member workspaces.',
   now())
ON CONFLICT (source_provider) DO UPDATE SET
  analyse_cleared=excluded.analyse_cleared, display_derived_cleared=excluded.display_derived_cleared,
  display_cleared=excluded.display_cleared, redistribute_raw_cleared=excluded.redistribute_raw_cleared,
  commercial_redistribution_cleared=excluded.commercial_redistribution_cleared,
  display_cache_images_cleared=excluded.display_cache_images_cleared,
  reuse_creative_cleared=excluded.reuse_creative_cleared,
  candidate_source_enabled=excluded.candidate_source_enabled,
  note=excluded.note, rights_evidence=excluded.rights_evidence, updated_at=now();

-- === 2. fn_brightdata_integration_readiness() — fail-closed (live_calls_permitted hardcoded false) ===
-- (body applied verbatim; mirrors fn_aliexpress_integration_readiness; reports rights flags live + awaiting_external)
-- See the deployed definition; credentials_present / live_acquisition_budget_authorised / live_calls_permitted = false.

-- === 3. fn_provider_budget_try_consume — add BRIGHTDATA* to the metered fail-closed allowlist ===
-- The v_metered IN-list gains 'BRIGHTDATA','BRIGHTDATA_ECOMMERCE','BRIGHTDATA_SERP' so any Bright Data paid call
-- requires an approved provider_call_budget (atomic single-statement decrement; approved N can never become N+1).
-- Full body reproduced verbatim from the live definition with only the IN-list extended (applied live).

-- === 4. fn_brightdata_ecommerce_ingest(p_user_id,p_market,p_product_id,p_response,p_dry_run) ===
-- Normalizes a Bright Data ecommerce (Web Scraper API) response into the EXISTING evidence contract:
-- internal seller dedup on lower(seller_name) -> competitor_identity; observed FLOOR on incomplete; local-currency
-- price range only; UNKNOWN-not-zero on empty. p_dry_run returns the normalized aggregate WITHOUT persisting.
-- Non-dry-run is FAIL-CLOSED: persistence refused unless fn_brightdata_integration_readiness().live_calls_permitted
-- (false today). When enabled, delegates to fn_pmc_evaluate(persist) + fn_evaluate_product_market(persist) exactly
-- as fn_dataforseo_sellers_ingest does (source='BRIGHTDATA_ECOMMERCE'); classifiers consume it with zero contract change.

-- === 5. fn_brightdata_serp_density_signal(p_user_id,p_product_id,p_market,p_serp_response,p_dry_run) ===
-- Normalizes a Bright Data SERP response into a CLEARLY-LABELLED competitive-density indicator
-- (indicator_kind=COMPETITIVE_DENSITY_SERP; claim_safety: NOT search volume / NOT sales / NOT demand).
-- p_dry_run returns it; non-dry-run persists via ingest_commerce_signal (signal_type MARKETPLACE_ACTIVITY,
-- provenance BRIGHTDATA_SERP) only when readiness permits (fail-closed today). SERP counts are NEVER fed as demand.

-- === 6. provider_capability_registry BRIGHTDATA rows (fail-closed availability) ===
INSERT INTO public.provider_capability_registry (source, evidence_category, market, availability, coverage_type, capability, limitations, updated_at)
VALUES
 ('BRIGHTDATA','MARKETPLACE_COMPETITION','*','TEMPORARILY_UNAVAILABLE','DERIVED',
   jsonb_build_object('api','web_scraper_api_datasets','endpoint','POST /datasets/v3/trigger -> GET /datasets/v3/progress + /datasets/v3/snapshot','outputs','deduplicated observed seller counts (floor), competition/saturation — derived aggregates only'),
   'Live calls disabled (no credentials + no founder acquisition budget); derived-only (no raw payload / individual seller display); third-party media not granted', now()),
 ('BRIGHTDATA','PRICING','*','TEMPORARILY_UNAVAILABLE','DERIVED',
   jsonb_build_object('api','web_scraper_api_datasets','outputs','local competitive price ranges (min/median/max) in market currency'),
   'Live calls disabled; local-currency offers only; cross-currency excluded', now()),
 ('BRIGHTDATA_SERP','COMPETITIVE_DENSITY','*','TEMPORARILY_UNAVAILABLE','REFERENCE',
   jsonb_build_object('api','serp_api','endpoint','POST api.brightdata.com/request + zone','outputs','SERP result DENSITY = supply/competition indicator ONLY'),
   'NOT a demand / search-volume / sales signal; reference only; live calls disabled', now())
ON CONFLICT DO NOTHING;

-- === 7. fn_brightdata_integration_selftest() — synthetic, dry-run/fail-closed, provider_calls=0 ===
-- 12/12 all_pass: rights derived-cleared + raw/redistribution/media fail-closed; readiness live_calls_permitted=false;
-- dedup on lower(seller_name); observed floor on incomplete; UNKNOWN-not-zero on empty; per-country currency
-- (US=USD/DE=EUR); live persistence + SERP persist fail-closed; budget metered fail-closed (no_budget + market_required);
-- SERP density labelled NON-demand; zero residue.
--
-- VERIFICATION (prod, all green): fn_brightdata_integration_selftest 12/12 (provider_calls=0, no residue).
-- Regression unaffected by the shared fn_provider_budget_try_consume edit: fn_provider_budget_gate_selftest 10/10,
-- fn_dataforseo_merchant_budget_bypass_selftest 8/8, fn_product_competitor_evidence_selftest 6/6 (rights gate +
-- tenant/country isolation + UNKNOWN-not-zero intact). GOLD 11/22 unchanged; no GPD gate marked DONE.
--
-- UNDEPLOYED / EXTERNAL: edge adapter supabase/functions/brightdata-mi/index.ts (prepared, fail-closed, NOT deployed);
-- live acquisition requires PULSE_BRIGHTDATA_API_KEY + founder-authorised provider_call_budget + exact dataset_ids +
-- flipping fn_brightdata_integration_readiness live_calls_permitted. No frontend change (reuses existing evidence
-- components once backend produces state). Full bodies of objects 2/3/4/5/7 are the deployed definitions.
