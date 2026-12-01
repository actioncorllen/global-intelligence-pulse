# BE366 — AliExpress Supplier Integration (additional source alongside CJ)

**Executed:** 2026-12-01 · **Continues:** BE365 (mig_392, commit `25235d4`) · **Migration:** `mig_393` (prod versions `20261201140000`–`20261201141500`) · **Edge adapter:** `supabase/functions/aliexpress-ds/index.ts` (prepared, **not deployed**). **Priority:** P0 supplier-source expansion. **Scope discipline:** reuse-first; no replacement engine; no rights/licensing flag cleared; no provider spend; no chargeable supplier call; no production deploy. **GOLD 11/22 unchanged; GPD.01/16/17/19/22 NOT ticked.** **Conditional 18 Dec 2026 launch target preserved.**

---

## 0. Verdict
**Engineering acceptance: COMPLETE and FAIL-CLOSED.** AliExpress is now a first-class additional supplier source across the shared supplier engine, the canonical profitability/opportunity engine, ingestion, and candidate discovery — **without** any live AliExpress data, credentials, spend, scraping, or premature customer display. **Live-supplier-data verification and commercial release are SEPARATE and remain BLOCKED on external provider enablement** (AE.01–AE.10 + signing-contract confirmation). No GOLD acceptance unit is satisfied by this work.

## 1. Confirmed founder evidence (genuine) vs awaiting (external)
Recorded as genuine in `catalogue_source_rights.rights_evidence` (ALIEXPRESS): AliExpress **buyer account**, **Dropshipping Centre**, **Open Platform** registration, **developer status approved under Dropshipping (Individual)**, and a **commercial-purpose declaration**. **Awaiting provider:** the AE.01–AE.10 permissions enquiry is **sent, not yet confirmed**; API credentials + endpoint entitlements are **not obtained** (application category page empty). **Developer approval is explicitly NOT treated as blanket commercial licensing.**

## 2. No-duplication inspection + API contract
The supplier engine was already multi-provider at the canon, economics and ingest layers (`fn_supplier_provider_canon`, `commerce_supplier_products.source`, `fn_resolve_supplier_economics`, `ingest_cj_supplier_products`). BE366 added only the genuinely missing pieces. Official AliExpress Open Platform / Dropshipping (DS) contract verified where possible (gateway `https://api-sg.aliexpress.com/sync`; OAuth `/auth/token/create|refresh`; HMAC-SHA256 signing; read-only DS methods `aliexpress.ds.text.search` / `aliexpress.ds.product.get` / `aliexpress.ds.freight.query`); the **unresolved signature base-string, timestamp format, per-endpoint params and OAuth field names are ISOLATED as CONTRACT_TO_CONFIRM (CTC-1..CTC-4)** inline in the adapter — no endpoint invented, no CJ auth assumed.

## 3. Provider adapter (prepared, fail-closed, NOT deployed)
`supabase/functions/aliexpress-ds/index.ts`: server-side auth + request signing (HMAC-SHA256 over sorted params), App Key/Secret/access-token from secrets, read-only method allow-list (no trade/order/dispatch), rate-limit backoff + retry, provenance/freshness left to the confirmed-contract wiring. **Gate chain before any network I/O:** `fn_aliexpress_integration_readiness()` (all three of `live_calls_permitted` / `permissions_confirmed` / `signing_contract_confirmed` must be true — all false today) → secrets present → method allow-list. **No scraping/HTML fallback.** An offline `selfcheck` action computes a deterministic signature over fixed sample inputs so CTC-1..CTC-4 can be diffed against AliExpress's official sample with **no network call**.

## 4. Supplier-engine wiring (multiple sources; classifications preserved)
- **Ingestion:** `ingest_aliexpress_supplier_products(jsonb)` stamps `source='ALIEXPRESS'` and delegates to the shared generic `ingest_cj_supplier_products` (no duplicate logic).
- **Candidate discovery:** `fn_supplier_candidate_lookup_stored` v2 — source filter widened from `cjdropshipping`-only to the canon set `{CJ, ALIEXPRESS, BIGBUY, SPOCKET}`; each candidate labelled by its own stored source + canon provider; CJ-raw fields coalesced with the generic structured columns. **Provider parity proven** (`fn_aliexpress_candidate_parity_selftest`, all_pass): an identical-title CJ + ALIEXPRESS pair both surface as `STRONG_SAME_PRODUCT`, each labelled by its own source, each `CANDIDATE_REQUIRES_VERIFICATION`. **No row is ever EXACT / variant_verified / bound / authoritative from title (or image) similarity.**
- **Classifications preserved:** the 4-state customer model (Verified / Potential / Supplier Unknown / Supplier Not Yet Verified) is unchanged. A matching AliExpress listing stays a candidate; Supplier Unknown is retained with the independent-sourcing recommendation when no confirmed match exists. Missing supplier evidence never suppresses discovery/save/compare/monitor (`fn_product_supplier_state`: `discovery_access=UNAFFECTED`; FE badge "Informational only — never hides, disables or filters a product").
- **Verified ceiling (correct fail-closed):** `fn_product_supplier_state`'s VERIFIED branch requires a working official URL via `fn_resolve_cj_product_url` (CJ-only; "a supplier URL is never manufactured"). An AliExpress match therefore stays POTENTIAL (`verified_identity_link_pending`) until a live-contract `fn_resolve_aliexpress_product_url` exists — see §10.

## 5. Economics + market isolation
No separate AliExpress formula. `fn_product_profitability_assessment` / `fn_high_potential_eligibility` are reused unchanged; the integration selftest proves they **fail closed** (`PROFITABILITY_UNKNOWN` / `NO_SUPPLIER_BINDING`; never HIGH POTENTIAL) for an AliExpress listing without a genuine binding, even with matching title/price/competition. Per-country landed economics and 18-market isolation are inherited from the canonical engine (regression green); unsupported destinations resolve to explicit unavailable/unknown.

## 6. Source rights + independent fail-closed controls
ALIEXPRESS `catalogue_source_rights` row: **all seven cleared flags FALSE** (commercial_redistribution / display / analyse / display_derived / display_cache_images / redistribute_raw / reuse_creative). Independent controls fail-closed for API access, internal processing, derived commercial intelligence, authenticated subscriber display, multi-user access, international access, caching/retention, and image + video rights. **No raw data, image or video is downloaded; members obtain commercial assets directly from the supplier.**

## 7. Frontend
The Product Discovery supplier panel (`supplier-status-badge.tsx` + `supplier-state-contract.ts`) is **already provider-neutral**: it renders the server's `get_product(s)_supplier_state` verbatim (label/message/recommendation/supplier_url), never constructs a URL, gates "View Supplier" to VERIFIED + allowed + https, and falls back to "Supplier Not Yet Verified" which "never claims anything." **No FE change was required and none was made.** AliExpress surfaces through this same 4-state contract once the backend produces a state for it; unavailable/unapproved AliExpress data is hidden behind truthful states today. Founder-only restrictions preserved.

## 8. Testing (synthetic fixtures only; no chargeable calls; provider_calls=0)
`fn_aliexpress_supplier_integration_selftest` 7/7 · `fn_aliexpress_candidate_parity_selftest` all_pass. **CJ + supplier + economics regression all green:** supplier_state 5/5, cross_supplier_identity 13/13, concrete_identity_native 29/29, supplier_sourcegeneric 9/9 (incl. AliExpress provider-gate-default-disabled + fallback-gated-off), sourcing_link_readiness 4/4, identity_evidence_ledger 6/6, stage1_supplier_resolution 21/21, stage3b_commercial 16/16, high_potential_gate 8/8, verdict_consistency 9/9, profitability_assessment 6/6, record_supplier_url 7/7, record_identity_confirmation 8/8.

## 9. Execution restrictions honoured
No spend / credits / dispatch / scraping / invented credentials; founder developer profile unchanged; permissions enquiry NOT resent; no premature commercial display; edge adapter prepared but **not deployed** (no consequential production deploy without approval).

## 10. Live-verification plan (runs when the AliExpress API is enabled)
Prerequisites (all external, all currently false): AE.01–AE.10 granted; App Key/Secret/access-token issued; CTC-1..CTC-4 confirmed against the official signature sample + per-endpoint parameter reference.
1. Set `PULSE_ALIEXPRESS_APP_KEY/_APP_SECRET/_ACCESS_TOKEN` secrets; run the adapter's offline `selfcheck` and diff the signature against AliExpress's documented sample; correct CTC-1..CTC-4 if needed.
2. Flip `fn_aliexpress_integration_readiness` to reflect the confirmed grant (requires a deliberate change once the provider confirms — not before); deploy `aliexpress-ds`.
3. Run `aliexpress.ds.text.search` / `aliexpress.ds.product.get` / `aliexpress.ds.freight.query` on a bounded probe; ingest via `ingest_aliexpress_supplier_products`; verify provenance/freshness/dedup/isolation.
4. Run exact product + variant identity through the BE246 engine; bind only if the engine accepts (else retain Supplier Unknown).
5. Build `fn_resolve_aliexpress_product_url` against the confirmed official URL contract and wire it into `fn_product_supplier_state`'s VERIFIED branch so an AliExpress match can reach VERIFIED **only** with a working official link.
6. Re-run the full regression + the AliExpress suites; only then consider the relevant GOLD units and commercial release — with founder authorization.

## Records / GOLD
GOLD 11/22 unchanged (supplier-source expansion, no acceptance unit's live evidence newly satisfied). GPD.01/16/17/19/22 NOT ticked. Records: this report + master-doc Addendum 138 + Build Evidence row BE366. Backend applied + version-controlled (`mig_393`); edge adapter prepared (not deployed). **Next BE id: BE367 (not started).**
