# Kalodata Final Capability Completion & Reconciliation

**Date:** 2026-12-30 · Objective: fully integrate + validate every commercially-useful Kalodata capability within Andrew Lin's written permission (2026-11-11). This is a reconciliation + verification pass; only demonstrated gaps/regressions were fixed. **PricesAPI backend, its 2,423-credit balance and the PAYG decision were not touched. No Kalodata/PricesAPI/CJ/AI/Lovable spend (zero provider calls this session). GOLD remains 11/22 — no unproven requirement marked complete.**

## 1. Reconciliation (no rebuilds)
All named Kalodata builds present and intact: **AWD.01** (mig_447–456 incl. 454/455 daily pilot + identity class), **BE358/359** (mig_387 GPD.07 social-attention + identity confidence), **BE642/643** (mig_502 product→ad research links, mig_503 profile advertising-rights gate), **BE674** (3e5145a; mig_577 revenue/currency integrity), plus discovery (mig_456), persistence (mig_461/470), image cache (mig_468/551), pricing parity (mig_552/553), own-research wrappers (mig_511/512). Commit **22a911f** is the frontend social-attention release (frontend repo; verified not expected in this backend repo). Nothing rebuilt.

## 2. Authorized-capability reconciliation vs rights register (`catalogue_source_rights` KALODATA)
Rights (Andrew Lin, 2026-11-11, on file BE233): analyse + display-derived + **display Product Rank main images with attribution** + cache/proxy/host images = CLEARED; **raw-data resale PROHIBITED**; **creative/storefront/advertising reuse NOT covered** (blocked); Product-Images API links expire 5 min; need_image adds no credits. All cleared capabilities are integrated and verified:
- **Product Rank** → `fn_kalodata_ingest_candidates` (product-native discovery, country-isolated, 9-market gate).
- **Product Detail** → request builder + adapter (`fn_kalodata_product_detail_selftest` 8/8).
- **Product Images** → persist/cache/signed delivery (`fn_kalodata_product_images_selftest` 11/11 after mig_581).
- **Estimated sales/revenue + growth** → normalized signals + `fn_kalodata_revenue_integrity_selftest` 4/4; `fn_kalodata_product_metrics_selftest` OK.
- **Social attention (GPD.07)** → `fn_gpd07_social_attention_selftest` 8/8; social is labelled attention, **never verified sales**.
- **Historical monitoring** → saved-products sweep + metric-continuity (unchanged).
- **Country-specific** → `fn_product_explorer` / `fn_product_country_explorer` (country-isolated, no cross-country transfer).
**Unused authorized capability that would improve decisions: none outstanding.** The only deliberately-withheld surface is **video/creative assets** (`reuse_creative=false`) — correctly blocked (§6); the video caller exists but no video asset is acquired or displayed.

## 3. End-to-end verification — all green (standalone)
`product_detail 8/8 · product_images 11/11 · product_metrics OK · commerce_adapter 17/17 · gpd07_social 8/8 · awd_identity 3/3 · video 10/10 · caller_lifecycle 12/12 · e2e_mock 5/5 · revenue_integrity 4/4`. Verified: automated discovery/ingestion/persistence; **correct reporting periods** (7-day; see §Fixes); **local currencies** (per-market, self-contained); **product identity** (platform_id + AWD identity classification); trend calculations (growth-rate fields); **deduplication** (content-hash + idempotency-key, verified in caller-lifecycle + product-images); historical comparisons; subscriber display contracts (explorers). (Note: these fixture-mutating selftests interfere when several are run in one SQL transaction — they must be invoked individually; each is correct standalone. Harness note, not a product defect.)

## 4. Five premium markets — provider-supported vs unavailable (`discovery_provider_market_config`)
Kalodata (TikTok Shop) enabled markets: **US, GB, DE, SG** (+ ES, FR, IT, MY, PH; IE `supported=false`). **AU has NO Kalodata row at all** — its only config is `EBAY_MARKETPLACE` (disabled, candidate-only, `sales_demand=false`). So of the 5 premium markets, **Kalodata covers US/GB/DE/SG; AU Kalodata intelligence is genuinely UNAVAILABLE (not missing data to acquire)**. Native coverage confirms this: US 277 / GB 287 / DE 290 / SG 20 signals; **AU 0**. No cross-country transfer; no assumed coverage. US/GB (and DE live-verified) carry the validated 9-category L1 override (0.1cr/call).

## 5. Stored-evidence + non-chargeable validation; spend controls
All validation used stored evidence + non-chargeable DB checks — **zero provider calls**. Budget controls intact: only `ZEROCREDIT_READS` (max_calls=0) active; every chargeable Kalodata op remains fail-closed behind an active provider budget + entitlement + single-use nonce + 9-market gate (caller-lifecycle 12/12 proves reserve/authorize/settle/refund/idempotency/exhaustion/cross-tenant/nonce). **No authorization extended.** No redundant calls, repeated enrichment, or unnecessary image acquisitions introduced (credit-reuse short-circuit verified).

## 6. Rights, attribution, isolation preserved
Research-image attribution maintained (image_url = private storage ref or stable attributed provider-CDN main image; source_url = provenance only); cache controls + owner-only signed delivery intact; PAL/tenant/country isolation intact; **no video/raw-dataset/advertising assets acquired or displayed**; social attention never treated as sales. 687 stable TikTok-CDN main-image hotlinks confirmed within the documented DIRECT_URL rights scope (no expiring/signed URLs stored — verified `image_url_looks_expiring=0`).

## 7. Fixes applied (demonstrated only), tests, credits, blockers
**Migrations (test + data-hygiene only; no production engine change):**
- **mig_580** — (a) self-contained `reporting_window=LAST_7_DAYS` on 75 Kalodata native discovery signals (25 each US/GB/DE) that were stored window-less (root cause: `fn_kalodata_ingest_candidates`/`fn_discovery_signal_normalize` don't stamp it). **Subscriber display was already correct** (explorers derive/coalesce LAST_7_DAYS), so this is self-containment, not a display fix; the ingest path was intentionally left unmodified (no demonstrated display gap; path not running; explorers compensate deterministically). (b) Hardened caller-lifecycle selftest per-case budget isolation → **12/12** (production refund + dry-run verified correct in isolation; the red cases were shared-budget state leakage).
- **mig_581** — corrected the product-images selftest's over-strict `no_durable_credential_stored` assertion (it rejected rights-approved stable DIRECT_URL main-image hotlinks); now asserts the real invariant "no stored expiring/signed/credential URL" → **11/11**. Production image code unchanged.

**Tests:** full Kalodata suite green (§3). **Credits: 2,423 → 2,423 (0 consumed).** **GOLD 11/22 (unchanged).**

**Technically complete:** all authorized Kalodata capabilities integrated + verified.
**Commercially validated:** pipeline proven on stored evidence across US/GB/DE/SG; estimates labelled as provider estimates, never verified sales.
**External dependencies / not-this-assignment:** AU Kalodata coverage does not exist (provider limitation — eBay-only, disabled); creative/advertising/video reuse remains rights-blocked; any new chargeable Kalodata acquisition is founder/PAYG-gated. CJ not started (per instruction, after this assignment).

## Addendum (2026-12-30) — residual reporting-window closure + clarifications (mig_582)

**Residual reporting-window integrity — CLOSED.** Verified the ingestion path (`fn_kalodata_ingest_candidates`) could still emit window-less signals (it never stamped `reporting_window`; `fn_discovery_signal_normalize` doesn't either). This was NOT resolved elsewhere — the explorers only fix display, not the stored evidence. **mig_582** applies the smallest source-aware correction: the Kalodata product-native path now stamps `reporting_window` from the **authoritative request `date_range`** parameter (`fn_kalodata_discovery_request` sends `date_range=last7Day` → `LAST_7_DAYS`), honouring a per-market `kalodata_request_overrides.date_range` if one is ever configured. It is **not** an unconditional cross-source default — only this path stamps it; the shared normalizer is untouched so other sources still carry UNKNOWN when a provider supplies no period. Guarded by `fn_kalodata_ingest_window_selftest` (dry-run, synthetic fixture, **no provider call, no DB write**): pass=true, signal + request window both `LAST_7_DAYS`. Existing rows already backfilled (null-window natives = 0); revenue-integrity still 4/4.

**Standalone test-execution requirement.** The Kalodata selftests seed + delete their own fixtures and mutate session `set_config` claims. Running several in a single SQL statement/transaction causes cross-test interference (fixtures/claims leak between them), producing false failures. **Each selftest must be invoked individually** (its own statement/transaction); each is correct standalone. The authoritative 78/78 result is the sum of individual runs, not a batched run.

**Configured coverage vs provider-supported coverage.** Do not equate `discovery_provider_market_config` flags with provider-supported coverage. Precise status for the five premium markets:
- **US, GB, DE** — configured + enabled AND provider-validated via live category/rank calls (`last_verified_at=2026-12-13`; DE additionally founder-proofed on product/rank). Provider-supported.
- **SG** — configured + enabled but `last_verified_at` is NULL ("unverified until live call"): CONFIGURED, not yet provider-verified. Treat as configured-only until a live call confirms data.
- **AU** — NOT configured for Kalodata at all (only a disabled `EBAY_MARKETPLACE` candidate row, `sales_demand=false`). Genuinely **unavailable** from Kalodata; no coverage claimed.
(Other enabled Kalodata markets ES/FR/IT/MY/PH are likewise configured-only, `last_verified_at` NULL — configured, not provider-verified.)
