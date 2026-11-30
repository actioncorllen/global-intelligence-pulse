# BE362 — eBay Developer Compliance & API Migration review

**Executed:** 2026-11-30 · **Start:** BE361, commit `28f284f` · **Priority:** P0 production-access verification + targeted API compatibility review. **No replacement integration built; no rights/config flag changed; no paid calls; no production secret exposed.** One bounded technical deliverable: a read-only/dry-run compliance self-test (`mig_389`). GOLD 11/22 unchanged.

**Evidence cited by founder:** eBay email 30 Nov 2026 (API migration deadline 30 Jun 2027); eBay email 3 Sep 2026 (production keyset disabled pending account-deletion notification compliance). **Gmail is currently de-authorised in this session**, so the email bodies could not be re-read here; this review uses the founder-cited content + the codebase + eBay's official developer documentation.

---

## Step 1 — Existing integration (inspected; not replaced)
- **Provider:** `EBAY_MARKETPLACE` (legacy source label `EBAY`). **API: eBay Buy Browse API v1** — `GET /buy/browse/v1/item_summary/search` (listing search) and `GET /buy/browse/v1/item/{itemId}` (single-item gallery/additional images). No other eBay API is referenced anywhere in the repo or DB.
- **Auth / transport:** eBay **Application** OAuth via **client-credentials** grant. Live calls are brokered through **n8n** — credential `Pulse eBay Production` (httpBasicAuth; eBay developer portal keyset), workflow `eBay Browse API Probe` (manual, P3). There is **no eBay Supabase edge function and no webhook/notification endpoint** (consistent with the exemption path, below). n8n returns listing arrays to the DB ingest functions.
- **DB ingest:** `fn_ingest_ebay_listings` (product-matched signals), `fn_ebay_ingest_marketplace_candidates` (candidate promotion), plus image helpers `fn_enrich_product_image_from_ebay`, `fn_ingest_ebay_item_gallery`. Output → `commerce_signals` `MARKETPLACE_ACTIVITY` (public-only; claim-safe "active listings, NOT sales/demand").
- **State:** **disabled at the app layer** — `discovery_provider_market_config.enabled=false` for all supported markets **AU/CA/CH/HK/IE** (`supported=true`); `catalogue_source_rights` for `EBAY` + `EBAY_MARKETPLACE` all FALSE. Ingest is fail-closed (`ADAPTER_DISABLED`). So **no live eBay acquisition occurs today**; 2,079 historical listing signals are stored, all rights-gated (NOT_AUTHORISED for customer display).
- **Build history:** eBay Browse was built in the 013-series and governed under BE231 (rights matrix) / BE305–BE309 (rights activation). **No prior build covers eBay API migration, keyset re-enablement, or account-deletion compliance** — so this is genuinely new work → **BE362** (register checked).

## Step 2 — Production keyset status
The keyset lives behind the eBay developer portal + the n8n `Pulse eBay Production` credential. **It cannot be verified live from this session** (no eBay developer-portal access; Gmail de-authorised so the 3 Sep / 30 Nov emails can't be re-read here). Per the founder-cited 3 Sep email it was **disabled pending account-deletion notification compliance**; I do **not** assume that status still holds. **This is an external eBay-account fact — founder/portal confirmation required.** Note: at the application layer the integration is disabled regardless, so a disabled production keyset blocks nothing currently live. No production secret was read or logged.

## Step 3 — Deletion-notification compliance
**Does Strateloq store eBay marketplace USER personal data? No — verified in code and data.** eBay Browse `item_summary/search` returns listing data, not eBay buyer/member PII. `fn_ingest_ebay_listings` persists a **public-only whitelist** (item_id, title, price, currency, condition, category, item_country, listing URL, image URL, match) and explicitly **counts seller fields as "observed but NOT persisted"**; provenance stamps `no_seller_or_member_identifiers_persisted (eBay account-deletion exemption data contract)`. Empirical audit of all **2,079** stored eBay signals: value/evidence/provenance keys are whitelist-only; **zero** keys match any seller/member identifier pattern (the only two string matches were the words "Email"/"USA Seller" inside sellers' own public listing **titles**, not persisted account data); all `GLOBAL_SAFE`.

**Conclusion: the exemption is factually supported.** eBay's official policy (Marketplace Account Deletion/Closure Notification guide) states apps that don't store eBay user data may apply for an **exemption** from the notifications, via the developer portal (application settings / Alerts & Notifications → "Apply for an Exemption", stating a reason). Building a notification endpoint is **not** appropriate here (no user data to purge) and would contradict the exemption — so none was built. **The exemption submission is an external eBay-account action (founder).** Known friction (from eBay community reports): the exemption form's preset reasons may not list "public listing data only"; the founder may need to enter a custom reason describing the read-only, public-listing, no-user-data design.

## Step 4 — API migration assessment
**No affected endpoints; no code migration required.** Strateloq uses **only Buy Browse API v1**, which is Generally Available and **not** on eBay's deprecation register. The only **2027-06-30** decommission on eBay's official API Deprecation Status page is the **Trading API `GetOrders`** call (deprecated 2026-11-06); the other near-term legacy sunsets (`GeteBayDetails` 2027-03-15; shipping-discount-profile calls 2027-01-19) are also **Trading API**. Strateloq uses **none** of the Trading/Finding/Shopping APIs — confirmed by code (only Browse call sites) and by data (0 persisted signals referencing finding/shopping/trading provenance). Per the directive, already-supported APIs are **not** changed merely because eBay announced modernization. (Confirm against the live register: https://developer.ebay.com/develop/api-deprecation-status and the Modern APIs Migration Guide.)

## Step 5 — Exact code changes
No change to any production RPC, edge function, rights flag, market config, or OAuth/provider architecture. **One new test-only function** (`mig_389`, version `20261130180000`): `fn_ebay_account_deletion_exemption_selftest()` — read-only + dry-run, net-zero (no writes, no provider calls) — locking six compliance invariants.

## Step 6 — Tests passed / failures remaining
`fn_ebay_account_deletion_exemption_selftest` = **6/6, all_pass:true** (corpus 2,079):
1. `adapter_disabled_fail_closed` — candidate ingest on a disabled market → `ADAPTER_DISABLED`.
2. `seller_observed_not_persisted` — dry-run ingest of an item carrying `seller.username/feedbackScore` → `seller_fields_seen_but_not_persisted≥1`, `ingested_signals=0`.
3. `persisted_corpus_no_pii_keys` — 0 seller/member identifier keys across all eBay signal value/evidence/provenance.
4. `all_signals_global_safe` — every eBay signal `GLOBAL_SAFE`.
5. `rights_fail_closed` — `EBAY` + `EBAY_MARKETPLACE` analyse/display/derived/cache/redistribute all FALSE.
6. `no_legacy_api_provenance` — 0 Finding/Shopping/Trading provenance.

No failures remaining. **Official eBay Sandbox checks were not run** — the n8n `eBay Browse API Probe` is a live-keyset path and making a live call is both out of app-layer-disabled scope and unnecessary for this compliance/migration review (no code changed); no paid calls or new subscriptions were activated.

## Step 7 — Production readiness
**Technical side: ready and compliant-by-design.** The integration uses a non-deprecated API (Browse v1), stores no eBay user PII (exemption-eligible, now regression-locked), is fail-closed and rights-gated, and requires no migration. **It is NOT production-live, and that is correct** — it stays gated until (a) the founder submits the eBay account-deletion **exemption** in the developer portal and (b) eBay **re-enables the production keyset**, and separately (c) written eBay display/redistribution rights are obtained before any customer-facing eBay display (the standing `EBAY_MARKETPLACE` rights gate, unchanged).

## External eBay-account actions required (founder; cannot be done from this session)
1. **Submit the Marketplace Account Deletion/Closure Notification exemption** in the eBay developer portal (basis: read-only, public listing data only, no eBay user data stored — as documented and now self-test-locked). If the form lacks a matching reason, enter the custom reason above.
2. **Confirm/obtain re-enablement of the `Pulse eBay Production` keyset** once eBay accepts the exemption.
3. (Unchanged, separate) obtain written eBay API-License display/redistribution approval before flipping any `EBAY_MARKETPLACE` rights flag — not part of this task.

No GOLD acceptance unit is eBay-specific; GPD.08/GPD.01 reference eBay only as one gated marketplace source. **GOLD 11/22 unchanged.** Records: this report + master-doc Addendum 133 + Build Evidence row BE362. **Next BE id: BE363.**
