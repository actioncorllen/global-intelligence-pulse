# Strateloq — Package 5 / BE389 Completion (non-chargeable)

**Date:** 2026-12-10. **Continues from** commit `c592e37`, Addendum 208, Build Evidence row 456.
**Branch:** `claude/sharp-archimedes-n0l0tl`. **Prod:** `nxaunmyihhjixxxljcqt`.
**Scope:** complete the existing Package 5 / BE389 as non-chargeable work. The authorized CJ trial is accepted as a completed research execution; **no Package 6**. No provider calls/points/credits/cash/Lovable; no duplicate audits/searches/migrations/integrations/tracker units; Packages 1–4 untouched. GOLD 11/22; BE389 OPEN; AWD.01 pinned.

---

## §1 Reconciliation of completed work

Preserved: the POCOCO research evidence, the CJ supplier record (`cjdropshipping` pid `1628625788713054208`), identity safeguards, stock + freight evidence, and the live metering results. Confirmed accounting for the authorized CJ run:

| Item | Value |
|---|---|
| Chargeable CJ requests | **4** (product.list, product.query, stock.query_by_vid, freight.calculate) |
| Provider-confirmed points | **80** (CJ `pointsInfo` usedToday 50→60→70→80) |
| Internal budget units | **4** (cj_execution_audit rows, all `allowed/authorized`) |
| Budget-consumption ledger entries | **4** (`provider_call_ledger`, stage `budget_consume`, 1:1 with calls) |
| Additional cash | **$0** |
| Active budgets | **0** |
| CJ master switch | **OFF** (`cj_live_calls_enabled=false`); emergency_stop false |

**Corrected figure:** the product-plus-freight **subtotal is $29.38** ($16.25 supplier unit cost + $13.13 cheapest CN→US freight for 1 unit), excluding all other costs. This is a **partial subtotal only — NOT a complete landed cost and NOT verified net profitability** (it excludes duties/import tax/VAT, payment fees, returns, advertising/CAC, platform fees). The stored economics note (`commerce_supplier_products.supplier_enrichment.pkg5_landed_cost_research_estimate`) was updated to this framing.

**Package 4 browser acceptance:** recorded as **founder-confirmed**. The production-domain signed-in checks are accepted; they are **not** requested again.

## §2 Research-candidate selection (corrected; no repeat of the branded-vs-generic search)

Screened all stored market products and the cached CJ catalogue (read-only; reused the existing market-first + supplier-first readers; the exact-identity gate was **not** weakened; CJ-internal pseudo-barcodes were **not** treated as GTINs).

- **Market products (372, all `candidate`; 243 GENERIC_OK; 12 markets): 0 carry any authoritative identifier** (GTIN/UPC/EAN/MPN). Sources: DataForSEO merchant 160, Kalodata 140, CJ 4, rest other.
- **CJ catalogue (1,318): CJ pid/SKU + CJ-internal "1600…" pseudo-barcodes only; `raw` carries no manufacturer identifier keys.**
- **No genuine same-generic-product multi-market corroboration** exists (the single apparent "2-market" family is a spurious null-family grouping).
- Only one market product shares a CJ pid with a supplier record — the CJ-native US star projector **`534d98bc`** (CJ pid `2610010255571606100`). Running the canonical engine on it (persist=false) reached `product_identity_method: CJ_NATIVE_NAMESPACE` but **still `exact:false` (`ambiguous_no_variant_designation`), `identity_tier UNVERIFIED`, `bound:false`** — and it is supplier-origin with **no independent market-demand evidence and no observed price**.

**Conclusion:** the strongest realistic within-system candidate does not clear the exact-identity gate, because no stored market product presents a manufacturer identifier the engine can verify against a supplier. This is a provider/endpoint data limitation (see §3), not a weakness to engineer around. Prioritisation therefore favours any future candidate that arrives carrying a GTIN/UPC/EAN/MPN (or is CJ-native with a designated concept-corresponding variant) — not branded products against generic suppliers.

## §3 Identity-evidence gap investigation (raw payloads vs ingestion mappings)

Inspected the endpoints, the ingestion mappers and the retained data:

- **Market endpoints in use:** DataForSEO `/v3/merchant/google/products/task_get/advanced` (Google Shopping) and `/amazon/products/advanced`, plus SELLERS and SEARCH_VOLUME. These **listing-level endpoints do not return GTIN/UPC/EAN/MPN.**
- **Mapper (`fn_dataforseo_merchant_ingest_candidates`):** captures title, native `product_id`/`asin` (→ `google_product_id`/`amazon_asin`), source, price, currency, position, seller, image, url. It already captures the **strongest identifier the listing item provides** (the native platform id). There is **no GTIN/spec field in the item being dropped** — the field is absent from the endpoint response.
- **Raw-retention:** `discovery_runs` keeps only ~877 B of run metadata; raw merchant item lists are not retained after ingest (so a "dropped identifier" cannot even be demonstrated from stored data), and re-fetching to inspect would be a chargeable call.
- **CJ:** `product.query` exposes only CJ pid/SKU + CJ-internal pseudo-barcodes (proven in the POCOCO run); these are now captured in `variant_catalog` but are **not** manufacturer GTINs.

**Conclusion:** **no ingestion omission is demonstrable.** The missing authoritative identifier is a genuine licensed-endpoint data limitation, not a mapping bug. Per the instruction to fix only demonstrated omissions and introduce no new provider integration, **no code change is warranted** (a speculative mapper change would be unverifiable and could only affect future runs; a richer endpoint would be a new/chargeable integration). Identity resolvers were reused unchanged.

## §4 Subscriber supplier-research execution pathway (verified — exists and is gated)

The prior report's "stored-evidence readers only" was **incomplete**. The actual mechanism:

- **Stored-evidence readers** (`fn_product_supplier_candidate`, `fn_supplier_candidate_lookup_stored`, `fn_resolve_supplier_economics`, `fn_product_competitor_evidence`, `fn_supplier_research_products`, `fn_supplier_identity_evidence_ledger`): all `auth.uid()`-scoped, **not** founder-gated → subscriber-readable, tenant/country-isolated.
- **Fresh-research execution entry point:** **`fn_own_request_product_market_research(product, market, freshness)`** — `authenticated`-callable, binds the tenant to **`auth.uid()`**, passes the **metered** `on_demand_user_request` trigger → `fn_research_request_core`.
- **`fn_research_request_core`** (not callable by `authenticated`/`anon` directly) enforces: **ownership** (`v_prod.user_id <> v_uid → NOT_AUTHORIZED`), **country isolation** (market + `ecommerce_market_universe`), **idempotency/cost boundary** (advisory lock + freshness-cache reuse + in-flight dedup → no double paid calls), and **plan-allowance metering** (`fn_feature_reserve('research_actions')`; `ALLOWANCE_BLOCKED` when exhausted → no run/dispatch/charge). Dispatch runs per `provider_capability_registry`; **the SUPPLIER live-CJ leg remains founder-only** (`cj-execute` gate), so subscribers cannot trigger live CJ.

**Conclusion:** the subscriber fresh-supplier-research execution pathway **exists and is correctly gated** — entitlement, country isolation, budget enforcement, rights gating and founder-only commercial actions are all enforced. **No gap; no fix; no founder privilege leaked; no chargeable request triggered.**

## §5 Problem-to-Product + monitoring acceptance (outstanding steps identified)

Verified founder-tenant state (read-only):

- Problem clusters **1** (linked to a product via `matched_product_id`); solution requirements **4**; solution candidate **1** — "over door shoe organizer", linked, `GOOD_MATCH`, `solution_status=PRODUCT_DECISION_AVAILABLE`, `OBSERVED_MARKET_PRESENCE`, `provisional=true`, genuine (not a fixture).
- **`commerce_problem_fit_assessments = 0`** → the fit-assessment step is **outstanding**.
- **`saved_opportunities = 0`** → the promote-to-opportunity step is **outstanding**.
- Monitoring: saved_products **6**, monitor_state **1**, monitor_events **2** (unchanged from baseline) → only **1 of 6** saved products is under active monitoring.

*(Note: the prior package observed a 1→2 problem-cluster increase; the current authoritative count is **1** founder cluster — the second was not persisted, likely a rolled-back selftest fixture. The present link-without-promote state — cluster linked to a product with 0 saved_opportunities — independently establishes that cluster creation/link is independent of Save.)*

**Exact remaining founder actions (non-chargeable to record; founder performs in the Problem Discovery surface):**
1. **Fit assessment** — record `fn_upsert_problem_fit` for the "over door shoe organizer" candidate against each of the 4 solution requirements (currently 0 rows).
2. **Promote** — `fn_problem_cluster_promote` and/or `fn_connect_candidate_to_pipeline` (deep research is plan-metered, not a new authorization), then Save as an opportunity (currently 0).
3. **Monitoring coverage** — enable monitoring on the other saved products (only 1 of 6 has a monitor_state). The *next* change-detection pass requires a monitoring refresh, which is chargeable and is **deferred** (not run here).

The link-and-promote mechanism is backed by the canonical P2P functions (`fn_request_problem_discovery` → cluster ensure → `fn_problem_cluster_link_product` → `fn_upsert_solution_candidate` → `fn_upsert_problem_fit` → `fn_problem_cluster_promote`) plus the P2P selftests. No chargeable monitoring refresh was triggered.

## §6 Consolidated BE389 commercial cost assessment

Distinguishes the categories the founder specified. **Budget-consumption records are an internal accounting of authorized call attempts — NOT a complete external settlement or financial record** (actual provider invoicing/settlement is external). Subscription prices are **not** finalised.

| Category | BE389 (pre-CJ-run) | Latest authorized CJ run | Consolidated |
|---|---|---|---|
| Actual external requests | 9 CJ chargeable (6 product.list + query + stock + freight) + 4 Kalodata discovery | 4 CJ (list/query/stock/freight) | 13 CJ chargeable + 4 Kalodata |
| Provider-confirmed points | 330 CJ points (6×50 + 10 + 10 + 10) | 80 CJ points (50+10+10+10) | **410 CJ points** |
| Internal budget units | 9 (CJ audit) | 4 (CJ audit) | 13 CJ internal units |
| Prepaid provider credits | Kalodata credits (4 discovery requests); CJ points are a prepaid free-tier pool | none additional | reused prepaid pools only |
| Additional cash | $0 | $0 | **$0** |
| Failed / unsuccessful sourcing attempts | prior branded/ski-mask attempts not exact | this run: no exact match (CLOSE_COMPARABLE) | exact match not achieved |
| Successful exact market→supplier matches | 0 | 0 | **0** |

**Authoritative `cj_execution_audit` reconciliation (whole program):** 33 rows total = **18 chargeable units** (allowed, points>0) + 6 free `setting.get` + 9 refused (gate denials / selftests). The 18 chargeable decompose as BE388 (5) + BE389 (9) + the latest authorized run (4). The **BE389-trial-scoped** portion is **13** (9 + 4); the remaining 5 are the earlier BE388 verification. Refused/free rows are not founder-chargeable commercial requests. `provider_call_ledger` carries 4 `budget_consume` rows for the latest run (1:1), plus the earlier reconstructed history (unchanged).

Cost-per-exact-match is **not reported** (none demonstrated). Prices remain the evidence base for Package 6, not finalised here.

## §7 Completion controls

- No additional provider calls/points/credits/cash/Lovable. No duplicate audits/supplier searches/migrations/integrations/tracker units. Packages 1–4 not reopened.
- Commercial-rights gates preserved (BrightData/DataForSEO display unresolved; CJ freight research-estimate distinction kept; no flag change). GOLD **11/22**; **BE389 OPEN**; **AWD.01 pinned**.
- **Exact verification and further acquisition:** closing GPD.16/19 genuinely requires a market-side product that carries a manufacturer identifier (GTIN/UPC/EAN/MPN) or a CJ-native product with a designated concept-corresponding variant — the currently-licensed market endpoints supply neither. **No consolidated authorization is requested**, because the founder's own instruction is not to spend to repeat an experiment whose expected result is already known (the POCOCO run proved the branded-vs-generic pattern). The precise missing evidence is named above; sourcing a GTIN-bearing market feed (or a supplier that shares an authoritative identifier) is a Package-6 provider-strategy decision, out of scope here.
- Package 5 / BE389 non-chargeable work is complete; **Package 6 not started.**
