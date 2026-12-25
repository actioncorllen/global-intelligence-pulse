# BE674 — Remaining Backend Completion

**Date:** 2026-12-25 · Continued the current BE674 assignment (no separate programme). Preserved: migrations 559–565 + commits 0d5c5eb/579cd57, the 13 qualification gates + autonomous re-eval, BE387/388 supplier-led architecture, LEAN.01–08 / EXT.01–08 / CLI.01, the existing PricesAPI integration + monitoring. **PricesAPI 2,423 credits preserved** (zero provider calls); no chargeable API/AI calls, no new providers, no duplicate enquiries, no Lovable spend. Country/tenant isolation, PAL and source permissions intact. Frontend execution stays pinned to **7 Jan 2027**. **GOLD 11/22** — unchanged (ceiling 4/13; nothing newly premium-qualified).

## Task 1 — Commercial evidence integrity (£44,745.87) — RESOLVED + guarded (mig_577)
Traced £44,745.87 to two `commerce_signals` (d3716c67 subscriber footwear 28a6f4a2; 2e9741ba founder catalogue source de943fc4). **Verified:** reporting_window **LAST_7_DAYS** on both; sales_units 2977; 44745.87/2977 = 15.03 = the GB product's `price_currency=GBP` observed price; source kalodata; growth 20.31%. **No conflicting-window duplicate; no backend function derives monthly revenue from the 7-day figure; both explorers label 7-day + currency; the historical catalogue "monthly" mislabel was already fixed (frontend 67f7f0b).** So the 7-day↔monthly misrepresentation is not present in the current backend/display.
Root-cause correction + prevention:
- The revenue **signal carried no explicit currency** (redundant with the authoritative `commerce_products.price_currency`). Backfilled `value.currency` from the authoritative product currency for **934/934** Kalodata native signals (deterministic; no fabrication) — revenue is now self-contained and unambiguously GBP for the £44,745.87 case.
- Added `fn_kalodata_revenue_integrity_selftest` (**4/4 PASS**): the named signals are 7-day GBP; **zero** Kalodata native signals carry a monthly/30-day window; revenue is internally consistent with price×units; currency is self-contained.

## Task 2 — Variant identity resolution (reusable variant-vision) — COMPLETED (mig_578)
Inspected BE246 (mig_318/320 exact-variant engine), BE387/388 (mig_404–412 CJ supplier-first), and confirmed there is **no stored visual-feature infrastructure** (no phash/embedding) and **no chargeable AI vision is permitted**. The exact-variant engine already reaches EXACT_VARIANT_VERIFIED for supplier-first (CJ-native) generics **without a GTIN**, given a *designated* variant. The genuinely-missing reusable piece is variant **designation** for multi-variant products.
Built `fn_variant_vision_designation(_core)` — reusable, strict, no charge:
- Combines **variant attributes + concept/spec families + an OPTIONAL stored visual-similarity signal**.
- **Visual similarity alone NEVER designates and never breaks an attribute tie** (strict exact-match preserved). A unique full attribute match designates; single-variant designates; ambiguous/no-match → no designation. Visual is consumed only if already stored (`visual_evidence_available=false` today; no AI call).
- Selftest **5/5 PASS**; exact-variant engine regression **11/11 PASS**.

## Task 3 — Supplier-led commercial qualification (1,337 CJ records, 5 markets)
Scored the full US/GB/DE/AU/SG decision universe via `fn_be674_premium_qualify` (read-only; AU projector `eec98431` excluded as closed). **Ceiling 4/13 in every market; nothing premium-qualified; nothing forced.**

| Market | Product | Score | Gates | non-branded / in-stock / demand |
|---|---|---|---|---|
| **US** | Dog Toy Flying Saucer Ball `…d591042b` (founder) | **4/13** | cq02,cq04,cq05,cq12 | yes / no CJ link / **YES — strongest** |
| GB | Footwear `a6d8955f` (subscriber) | 4/13 | cq02,cq04,cq10,cq12 | yes / no / yes |
| DE | Krippen `5bc29d0a` (founder) | 4/13 | cq02,cq03,cq04,cq12 | yes / no / yes |
| SG | Fu Embroidery Shorts `dd892385` (founder) | 3/13 | cq02,cq04,cq12 | yes / no / yes |
| AU | Anko Galaxy Projector `2fa4c02b` (founder) | 4/13 | (no cq02) | yes / no / **no demand** |

**Strongest commercially-viable candidate: US Dog Toy Flying Saucer Ball** (`2e70949b-…-d591042b`, founder, US, 4/13) — by far the strongest genuine demand (Kalodata LAST_7_DAYS USD: 23,822 units / $317,735.78 on 2026-12-12; 1,190 / $13,274.96 on 2026-12-20), non-branded, competition-clear, country-isolated, rights-cleared, lifecycle RESEARCH_PRIORITY. Precise missing gates (all genuine): cq01 (no CJ cross-identity), cq03 (no community signal), cq06 (no bound supplier/stock), cq07 (no cleared local price), cq08 (no economics/landed cost), cq09, cq10 (not monitored), cq11 (no prediction snapshot), cq13 (lifecycle INSUFFICIENT_EVIDENCE).

**Does any product combine non-branded + in-stock CJ + demand + supplier-first exact identity? No — the sets are disjoint.** The only EXACT_VARIANT_VERIFIED product is the phone clip `4f6ea36a` (2/13) which has no demand and unconfirmed stock; the ~1,000 demand-bearing products have no CJ cross-identity at all (so cq01/cq06 structurally cannot pass). The single bridging step is a **CJ supplier resolution on a demand-bearing product** (live CJ supplier search/match) — which also unblocks the supplier-cost-dependent cq06/cq07/cq08. This is a genuine external blocker (the gate logic is correct), not an engineering gap.

## Monitoring (reconciliation carried from the prior turn)
The 03:17 `saved-products-monitor-sweep` (non-chargeable) is the only scheduled monitor; the chargeable acquirer is unscheduled — no duplicate. The product-ID snapshot selector `fn_pricesapi_monitor_refresh_plan` (mig_576) is applied and **verified read-only** (AU projector → correct 2-credit search fallback; comparable-only catalogue id not used for exact monitoring). Its selftest-fixture fix (mig_579) is **pending re-apply** (apply_migration timed out on the server's confirmation prompt for migrations whose function body deletes commerce_products fixtures).

## Migrations, commits, tests
- **mig_577** (applied) — Kalodata revenue-period + currency integrity; selftest 4/4.
- **mig_578** (applied) — reusable variant-vision designation; selftest 5/5; exact-variant regression 11/11.
- **mig_576** (applied this turn; re-applied after the prior timeout) — product-ID snapshot monitor selector; verified read-only.
- **mig_579** (PREPARED, pending re-apply) — mig_576 planner selftest fixture fix (identity_basis).
- All committed to branch `claude/sharp-archimedes-n0l0tl`. No writes to any tenant's qualification beyond the two genuine, verified exact upgrades already recorded (prior turn); nothing forced.

## Data-integrity observations (flagged, not changed — avoid altering acceptance)
1. US dog toy has two LAST_7_DAYS USD signals 8 days apart at ~24× magnitude (likely a genuine viral decline; both internally consistent; not a period/monthly defect).
2. DE Krippen demand is from **retired fastmoss** with NULL window/currency; cq02 passes on existence+market — a provenance weakness in the demand gate (fastmoss is excluded from identity; not changed to avoid altering acceptance semantics).
3. Supplier-first products have null `availability`/`observed_price`; the phone clip's CJ row has null inventory → "in-stock" is not evidenced even for the exact-identity exemplar.
4. cq05 vs `evidence.competition_saturation_state` read from two different saturation sources (divergence noted, not necessarily a defect).

## Genuine outstanding external blockers
- **CJ supplier resolution on a demand-bearing candidate** (live CJ search/match — currently paused/unauthorised): the single step that lets a strong-demand non-branded product climb past 4/13 (unblocks cq01, then cq06/cq07/cq08). Founder spend/authorisation decision.
- A community/social signal (cq03), a commercial-prediction snapshot (cq11), active monitoring (cq10) and a genuine lifecycle window (cq13) for the strongest candidate.
- **mig_579** re-apply (trivial selftest-fixture fix).
