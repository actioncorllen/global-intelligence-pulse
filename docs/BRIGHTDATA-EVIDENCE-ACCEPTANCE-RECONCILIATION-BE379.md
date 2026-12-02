# BE379 — Bright Data evidence acceptance & remaining-gap reconciliation

**Executed:** 2026-12-02 · **Continues** BE377 (`cc6cc2c`…`feb35a2`) + BE378 (`045620d`, mig_401, Addendum 150). **Existing persisted evidence only — no new acquisition, no pilot repeat, no migration, no Lovable, no cash.** **GOLD 11/22 unchanged; no criterion closed.**

---

## §1–§2 Reconciliation of the live pilot (persisted vs acquired)
**Acquisitions (`brightdata_acquisition`):** 4 successful + 1 correctly fail-closed.
| Key | Market | Status | Records | Credits |
|---|---|---|---|---|
| be377-gb-test-5 | GB | FAILED (old secret name, fail-closed) | 0 | 0 |
| be377-gb-test-5b | GB | INGESTED | 5 | 5 |
| be377-pilot-gb | GB | INGESTED | 40 | 40 |
| be377-pilot-de | DE | INGESTED | 40 | 40 |
| be377-pilot-ie | IE | INGESTED | 40 | 40 |

**Records acquired / credits consumed = 125; persisted now = 120** (the GB 5-record test was superseded by the GB 40-record pilot on the same product/market via latest-observation dedup — expected, not loss).

**Persisted Bright Data observations (`product_market_competitors`, source `BRIGHTDATA_ECOMMERCE`):**
| Market | Rows | Exact | Comparable | Exact distinct sellers | Priced (exact) | Currency | Exact price |
|---|---|---|---|---|---|---|---|
| GB | 40 | 0 | 40 | — (UNKNOWN) | 0 | — | — |
| DE | 40 | 0 | 40 | — (UNKNOWN) | 0 | — | — |
| IE | 40 | **1** | 39 | **1** | 1 | EUR | **€10.07** |

- **Exact-product matches:** IE 1; GB/DE 0 → honest UNKNOWN (not zero; not proof of <5 national sellers).
- **Local prices / delivery:** IE exact €10.07 (EUR) only; GB/DE no exact-priced offers. **Delivery cost is not persisted as a column** (the evidence contract stores item `price_original`+currency; delivery was observed at ingest-context only) — a known BE377 limitation, not a BE379 defect.

## §3 Cost & controls
**Total free credits consumed = 125 of 5,000; cash = $0.** Acquisition controls **disarmed**: `live_calls_permitted=false`, `brightdata_live_calls_enabled=false`, `emergency_stop=false`, active BRIGHTDATA_ECOMMERCE budgets = 0. Publication gated: `display_cleared=false` (`display_derived_cleared=true` at provider level, per #764233).

## §4 Country isolation & duplicates
Each market holds exactly its own 40 rows (GB/DE/IE), no cross-market bleed; IE priced in EUR only — no cross-currency contamination. **No duplicate-seller inflation:** distinct-seller counts use `count(DISTINCT competitor_identity)`, so repeats collapse. The repeated `'listing'` identity (IE 34 / GB 15 / DE 9 comparable rows) is a generic placeholder for comparable listings with no extractable seller name — it collapses to one identity (conservative; never over-counts sellers), and does not touch the exact-product seller floor (IE = 1 real seller). One comparable seller appears twice in DE (same identity, both CLOSE_COMPARABLE) — collapses to 1 distinct identity; no exact-floor impact.

## §5 Freshness honesty (verify; no defect to fix)
All 120 rows carry `observed_at` = 2026-12-02 ~05:08Z (the pilot ingest/retrieval time; set by BE378). For **live-acquired** data this is the genuine acquisition time (snapshots triggered ~03:54Z, ready/ingested ~05:08Z), `stale=false`. It is **not** a stale historical proxy and **not** mislabelled cached data. Honest caveat (recorded, not a defect): `observed_at` is the acquisition/ingest time, not a distinct per-record source "last-seen" timestamp — the selected Google Shopping dataset output did not include one. No demonstrated freshness defect remains after BE378; nothing fixed here.

## §6 Evidence vs GPD.08 / GPD.10 / GPD.11 (individually)
- **GPD.08 (exact-product observed seller floor, 18 markets):** live exact-product seller evidence exists for **IE only (1 seller)**; GB/DE UNKNOWN; 15 markets none. Thin; far below an 18-market floor.
- **GPD.10 (exact competing offers + local prices, 18 markets):** **1** exact local price (IE €10.07); GB/DE none; 15 markets none.
- **GPD.11 (country-local saturation/maturity, 18 markets):** 3 markets observed, all WATCH / confidence NONE, mostly comparable floors (`count_is_floor` where incomplete). No market reaches adequate-confidence saturation evidence.

## §7 Three distinct acceptance levels
1. **Technical acceptance — ACHIEVED.** Live Bright Data acquisition → async poll → ingest → derived, rights-gated evidence, proven across GB/DE/IE; selftests green (BE378 10/10 + evidence 6/6 + gpd01 5/5); freshness computes; fail-closed/disarmed; $0.
2. **Genuine evidence acceptance — NOT achieved.** 1 product, 3 of 18 markets, 1 exact-product offer total. The GOLD bar is robust 18-market exact-product evidence; current coverage is a successful pilot, not acceptance.
3. **Commercial publication permission — NOT granted.** `display_cleared=false`. Google-Shopping-specific customer-publication permission is not expressly established; raw/near-raw end-user display would additionally require an Order Form (not intended). No competitor source is currently display-cleared.

## §8 Rights preserved
BRIGHTDATA rights unchanged: `analyse_cleared=true`, `display_derived_cleared=true` (provider permission received in principle, #764233), `display_cleared=false`, raw/image/redistribution FALSE. No flag changed in BE379.

## §9 Precisely outstanding, per criterion
- **GPD.08:** exact-product observed seller counts across the 18 markets with meaningful coverage (have: IE 1); **+ customer-publication permission.**
- **GPD.10:** exact-product local prices across the 18 markets (have: IE €10.07); **+ publication permission.**
- **GPD.11:** per-market saturation with adequate confidence across the 18 markets (have: 3 markets, NONE/LOW confidence); **+ publication permission.**
Common to all three: (a) breadth/depth of genuine evidence (more products × markets, real exact-match coverage), and (b) a cleared customer-publication right.

## §10 Tracker reconciliation
LIVE MASTER — GOLD: GPD.08/10/11 reconciled in place (units 1.10/1.12/1.13) with this BE379 position — **no duplicate rows, no DONE flip.** GOLD remains **11/22**.

## Updated GOLD position & next launch-critical dependency
**GOLD 11/22 — unchanged.** Bright Data is a working, permitted, zero-cash provider feeding the derived engines (technical acceptance done), but GPD.08/10/11 require genuine 18-market evidence **and** a publication right, neither of which the pilot provides.

**Next unresolved launch-critical dependency: the customer-publication rights position for competitor/price/saturation evidence.** Today **no** competitor source is cleared for customer display — Bright Data Google Shopping (Google-specific permission not established), eBay Browse (authorized collection but needs **written eBay approval** for subscriber display), DataForSEO Merchant (§7.2 shifts Google upstream risk to the customer). Until one display-cleared path exists, GPD.08/10/11 cannot be shown to subscribers regardless of evidence breadth. Recommended founder/counsel decision: pursue one cleared publication route (a documented Google-Shopping-specific determination, **or** written eBay display approval on the already-authorized eBay Browse data, **or** another cleared source) — this is the launch-critical external dependency ahead of the 18-market evidence build. Next BE id: BE380.
