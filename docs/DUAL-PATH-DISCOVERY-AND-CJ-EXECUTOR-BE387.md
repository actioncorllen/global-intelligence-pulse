# BE387 — Dual-path product discovery implementation + CJ execution resolution

**Executed:** 2026-12-06 · **Continues** BE384/385/386. **Founder-authorized implementation of genuinely-missing components.** **Migration `mig_404` + new edge `cj-execute` (fail-closed). No duplicate builds, no new provider, no unapproved API expenditure, no image-search activation, no orders, no account upgrade, no production rights change, no Lovable spend, $0 (no live CJ call — fail-closed). GOLD 11/22 unchanged; no original criterion accepted.**

## §4 Keystone: server-side CJ execution infrastructure (the genuinely-missing component) — BUILT + DEPLOYED, fail-closed

BE386 established this session cannot reach CJ (proxy 403) and has no CJ caller. The authorized fix: a **server-side executor edge** (runs on Supabase infra, not Claude's blocked network). Implemented reusing the `dataforseo-execute`/`brightdata-mi` pattern — **no duplication**:
- **`cj-execute` edge** (deployed ACTIVE v1, `verify_jwt=true`): resolves the caller uid, calls the DB gate BEFORE any CJ HTTP, and refuses to call CJ without the credential secret. Endpoint allowlist: `setting.get`, `product.query`, `stock.query_by_vid`, `sourcing.create`, `sourcing.query_list`. **Image search is NOT in the allowlist (disabled).** Credentials are server-side env only (`Strateloq_CJ_ACCESS_TOKEN` or `Strateloq_CJ_EMAIL`+`PASSWORD`), never returned to the client.
- **`fn_cj_execute_gate`** (mig_404) enforces the 9 controls, reusing existing infra: secure server-side creds (edge env), free `setting.get` points check, endpoint allowlist, points-budget enforcement (`fn_provider_budget_try_consume('CJ',…)` — chargeable methods only; `setting.get` free), rate/volume limit (the budget's `max_calls`), request dedup (`cj_sourcing_requests` non-terminal rows), audit logging (`cj_execution_audit`, RLS-on), founder-authorization for sourcing submissions (`fn_is_founder_uid`), and emergency stop (`fn_discovery_is_stopped`) + a `cj_live_calls_enabled` master switch (default **OFF**).
- **Fail-closed verified:** `fn_cj_execute_gate_selftest` **6/6** — image search → `method_not_allowed`; a CJ catalogue URL → `invalid_sourcing_input_cj_catalogue_url`; empty input → rejected; a valid external URL and `setting.get` both → refused (`cj_live_calls_disabled`). With no credentials + switch OFF + no budget, **no CJ call can occur**.
- **No live point-consuming call** happens until the founder (1) sets the CJ credential secret, (2) sets `cj_live_calls_enabled=true`, (3) opens a CJ points budget (`fn_provider_budget_open('CJ',…)`). Not done here ($0).

## §5 URL-sourcing support — wired, fail-closed; pending request preserved
`sourcing.create` + `sourcing.query_list` are implemented in `cj-execute`, reusing the existing `cj_sourcing_requests` lifecycle (records the API-native `sourceId` on success). The gate **rejects a `cjdropshipping` catalogue URL** and empty inputs (only a genuine external URL is accepted), and **dedups** against non-terminal requests. Image search stays disabled. The pending **Nitro Cold Brew `CJSPU958989970`** (PENDING_EXTERNAL) is untouched and preserved for ingestion when CJ completes it. No duplicate request created.

## §2 Supplier-first discovery — reused over the cached catalogue; no auto-qualify
Using the existing supplier-first pathway (`fn_supplier_candidate_lookup_stored` / `fn_supplier_candidates_from_canonical` / `fn_supplier_backed_scan`) over the **1,317 cached CJ products** (no acquisition), **5 suitable products** (sufficient SKU + supplier cost + category + listing data) selected as the validation set:

| CJ source_product_id | Title | SKU | Supplier cost | Category | Listings |
|---|---|---|---|---|---|
| 1408008062874292224 | Small Eye Dash Cam Car DVR | CJCZ1190110 | $29.85 | DVR & Dash Camera | 1682 |
| 1584455452488904704 | Office Household Small Glass Electric Kettle | CJCF1595403 | $41.04 | Kitchen Appliances | 794 |
| 7CBB83CF-…-FC569F4C7970 | Hidden type of dash cam | CJQCQCCZ00088 | $6.48 | Vehicle Camera | 649 |
| 47DCC190-…-A993935CAC36 | Dash cam Night vision FHD1080P | CJQCQCCZ00017 | $30.66 | Vehicle Camera | 522 |
| 1410465286938824704 | Travel Pot For Water Cup RV Plus Kettle | CJCF1198102 | $7.64 | Kitchen Appliances | 435 |

**No-auto-qualify proven:** all 5 have **0 bound opportunities with independent market evidence** (verified). They are **supplier CANDIDATES, not high-potential opportunities** — opportunity in a country remains **UNKNOWN** until independent, country-isolated market evidence (demand/competition, from the market-first providers) exists for the same product. The **cached-vs-fresh distinction is preserved**: these are cached supplier-side records (supplier cost, CJ listing counts — not customer demand), never presented as verified fresh opportunity evidence.

## §3 Market-first discovery — preserved; URL extraction NOT permission-supported
Kalodata + other authorized market-first pathways retained unchanged. **No external product URLs are available to persist:** across 333 opportunities only 2 carry any URL (a Reddit thread + a t3n article — not product URLs); the DataForSEO-Merchant links are **deliberately unstored** (`observed_product_url` NULL by the rights-safe GPD.01 design — display/link rights uncleared). Persisting/using them is **not permission-supported**, so **no URL extraction was implemented** (never inventing URLs; never substituting CJ catalogue URLs). Where no external URL exists, discovery continues via the existing authorized **keyword/specification/candidate matching** (the supplier-first pathway + strict identity engine).

## §6 Unified frontend — pinned (no Lovable spend)
Both pathways use the existing Product Discovery workspace + canonical cards (supplier-first candidates surface through the existing supplier-state readers; market-first via `fn_product_explorer`). A **"Market Discovery / Supplier Discovery" selector** is a frontend enhancement **pinned with the existing 7 December Lovable builds** (no credits consumed now). Research/Save/Compare/Monitor workflows preserved.

## §7 Verification (non-chargeable; genuine cached records + synthetic tests clearly distinguished)
- **Synthetic regression (fail-closed/logic):** `fn_cj_execute_gate_selftest` **6/6**; `fn_cross_supplier_identity_selftest` **13/13**; `fn_exact_variant_verification_selftest` **11/11**; `fn_product_supplier_state_selftest` **5/5** (supplier-unknown states A/B/C/D). No demonstrated defect → no further code change; strict matching **not weakened**.
- **Genuine cached-record evidence:** 5 real CJ catalogue products selected; 0 auto-qualify (no bound market evidence). Country isolation + tenant isolation + Product Asset Lock preserved (no change to those paths). Budget controls proven by the gate selftest (no point-consuming call without founder + budget + switch).

## §8 Acceptance & reconciliation (original GPD criteria)
- **GPD.16 — NOT ACCEPTED.** Supplier-first discovery + a CJ executor being implemented does **not** satisfy the original exact-SKU-via-authoritative-identity criterion. The executor is **infrastructure readiness**, not evidence. Acceptance still requires a genuine authoritative exact product+variant match (founder-authorized sourcing submission → `queryList` → strict engine EXACT, or the sourcing REVIEW for the ski-mask).
- **GPD.19 — NOT ACCEPTED.** Still needs a verified-supplier-positive journey + signed-in browser sighting.
- **GPD.17 — NOT ACCEPTED + out of current launch scope** (unchanged; `stock/queryByVid` is now callable via the executor, but verified economics still need an exact variant + US stock/freight + price).
- **GOLD 11/22 unchanged.** No criterion accepted merely because supplier-first/executor was implemented.

## Remaining external dependencies (escalated — genuine)
1. **CJ credential secret** (`Strateloq_CJ_ACCESS_TOKEN` or email+password) — founder sets it so `cj-execute` can authenticate (free `setting.get` then works).
2. **`cj_live_calls_enabled=true`** (founder master-switch flip) + an **opened CJ points budget** (`fn_provider_budget_open('CJ',…)`) before any point-consuming call.
3. **A genuine external product URL + founder authorization** to run `sourcing.create` for a specific opportunity (the ski-mask has none; use its merchant-portal sourcing REVIEW instead).
4. **Lovable credits (7 Dec)** for the Market/Supplier Discovery selector.

**Restrictions honoured:** no duplicate build/migration/integration/sourcing request; no new provider subscription; no unapproved API expenditure (fail-closed, $0); no image-search activation; no orders/account upgrade/production-rights change; PAL + country/tenant isolation + commercial permissions + founder-only store/ad controls preserved. Records: this report + master Addendum 160 + Build Evidence BE387 + `mig_404` + `cj-execute` edge + GOLD GPD.16 annotated. Next BE id (if needed): BE388.
