# BE674 — Automated Top-10 Product Recommendations: findings (zero-expenditure)

**Date:** 2026-12-21 · **Objective:** auto-discover→research→verify→rank→recommend **10 genuinely qualified products** across **US, GB, DE, FR, SG** in the existing Workspace Recommendations interface, selected automatically, no fabrication, no gate weakening. · **Expenditure:** **$0 providers, 0 Lovable credits** (diagnosis only; no chargeable call made). GOLD 11/22 unchanged. 13 Lovable credits preserved.

## Outcome (honest): 0 products currently qualify as READY_TO_TEST
The Recommendations reader (`get_own_opportunity_recommendations`, the interface source, read as the founder) returns, right now:
- **ready_to_test = 0**, platinum = 0, Gold = 0, Premium = 0, showcase-eligible = 0.
- **watchlist = 20** (all UNTIERED — emerging, explicitly *not* launch-ready).
- product-market rows scanned = **863**. The reader itself states: *"no gate lowered to fill slots … AVOID never enters the portfolio."*

The interface is therefore **correctly showing no unverified products** (fail-closed) — consistent with "never fill empty positions with unverified products." The acceptance target of 10 is **not met**, blocked by a genuine external dependency (below), not a defect.

## Qualification funnel (836 non-fixture product-market decisions, 5 target markets)
Every decision is **WATCH/RESEARCH — zero TEST** (US 225, GB 297, DE 261, FR 11, SG 41 WATCH). Hard-gate pass rates:
| Gate | Passing / 836 |
|---|---|
| Supplier (stock/identity) | **0** |
| Economics (landed cost → margin) | **0** |
| Compliance | **0** |
| Fulfilment route | **0** |
| Local market price (PricesAPI) | 4 |
| Saturation acceptable | 33 |
| **All six gates ready (TEST)** | **0** |
| All-but-price ready | **0** |
| **Max gates passed by ANY single candidate** | **1 of 6** (37 candidates; 799 pass 0) |

**Discovery funding:** `fn_discovery_credit_balance` = **0**; `discovery_credit_allowance` is **empty**; discovery not emergency-stopped.

## Root cause — genuine external blocker (not a defect, not weakenable)
TEST qualification requires, per product×country: verified **supplier** (variant/stock/shipping), **landed-cost economics**, **compliance**, **fulfilment route**, **country saturation / seller census**, and **locally-validated price**. Those gates are universally unmet (supplier/economics/compliance/fulfilment = **0/836**) because the evidence requires provider sources that are currently constrained:
- **Chargeable providers are limited to PricesAPI** (pricing/monitoring) **+ bounded Kalodata** (discovery/images). **CJ, DataForSEO, Bright Data, eBay, FastMoss are held at $0.**
- Supplier/variant/stock/shipping/landed-cost ⇒ needs CJ/supplier calls (**$0-restricted**).
- Country saturation / identity-bound seller census ⇒ the **OPEN GPD.08/10/11** external dependencies (eBay Browse / DataForSEO Amazon, rights + budget pending).
- Discovery scanning itself is **unfunded** (balance 0).
A PricesAPI-only lever can flip the *market-price* gate (4 already pass) but **cannot** satisfy supplier/economics/compliance/fulfilment/saturation — so **no authorized lever produces even one qualified recommendation.** Progressive scanning was therefore correctly stopped at this genuine external blocker (more scanning only yields more WATCH, and is unfunded).

**No defect found.** The gates demonstrably pass when evidence exists (market-price 4, saturation 33), proving the engine reads evidence correctly; supplier/economics/compliance/fulfilment are UNKNOWN because those provider lanes were never funded/run under the $0 constraint. The engine is honestly fail-closed and must not be weakened or back-filled.

Note: the highest-*score* GB and US candidates (score 100) are genuinely **VERY_HIGH saturation** (correctly excluded) — volume alone would not help; the system is honestly selective.

## What would unblock 10 qualified recommendations (founder decisions required)
1. **Authorize a bounded qualification run** that lifts the "$0 for non-PricesAPI providers" constraint for: **supplier verification (CJ)**, **compliance**, **fulfilment**, and **local market-price (PricesAPI)** on the top WATCH candidates — with hard spend caps.
2. **Resolve GPD.11 seller-census / saturation** rights + budget (eBay Browse / DataForSEO Amazon) so the saturation gate can pass on more than 33 candidates.
3. **Provision a discovery credit allowance** so progressive scanning can run.
Until supplier + economics + compliance + fulfilment evidence can be gathered, **no candidate can cross WATCH → TEST**, so the Top-10 cannot be produced without weakening gates (prohibited) or fabricating (prohibited).

## Monitoring
No new monitoring job created (no duplicates). The existing monitoring/lifecycle infrastructure already reassesses decisions; recommendations remain WATCH and are not surfaced as launch-ready — so there is nothing qualified to downgrade/remove yet.

## Expenditure confirmation
$0 provider spend, 0 Lovable credits (diagnosis only). 13 Lovable credits preserved. GOLD 11/22 unchanged.

---

# BE674 §2 — Fix-to-completion: actual data-flow diagnosis (2026-12-22, zero-expenditure)
Per the founder's instruction *not to assume external blockers*, the full data flow was traced. The "0/836" is **not** a single external wall — it is a mix of a **fixable mapping defect**, **missing automated research assignments**, and **exhausted provider budgets**.

### Evidence that already exists (so it is NOT simply "missing provider evidence")
- 887 opportunity products (all in `commerce_products`); **1,318 supplier products** in `commerce_supplier_products` (1,061 with `supplier_cost`); **1,002 `product_market_evaluations`**; 148 `market_price_observations`; 2,065 `product_market_competitors`.
- But only **20 `commerce_concrete_supplier_resolution`** rows (3 bound), and **even the 3 bound EXACT suppliers (supplier_cost 0.95 / 7.00 USD) produce `landed_cost = null`, economics `UNKNOWN`** — and in 2 cases no decision row at all.

### Per-gate root cause (traced through `fn_assemble_real_product_market` → `fn_evaluate_product_market` → `fn_pod_evaluate`)
- **Supplier 0/836 — DEFECT + missing assignment.** `fn_assemble_real_product_market` selects the supplier by a **naive category fallback** (cheapest CJ product in the same category) and **never reads `commerce_concrete_supplier_resolution`**. So a bound, concrete-resolved EXACT supplier is ignored and re-matched as (at best) CLOSE_COMPARABLE. *(Evidence-mapping / integration-not-connected DEFECT — fixable, non-chargeable.)* Separately, concrete supplier resolution was run for only 20/887 *(missing automated research assignment)*; resolving the rest to an EXACT CJ product needs CJ search calls *(chargeable)*.
- **Economics 0/836 — downstream of supplier + price.** Certified landed cost is set **only when the supplier identity is `EXACT_PRODUCT` and destination freight exists**; else `landed := NULL`. Price is matched by `product_query` against rights-cleared observations (only 15/887 present). So economics is correctly `UNKNOWN` ("price_or_landed_unknown") until the binding defect is fixed **and** exact supplier + freight + local price are gathered.
- **Fulfilment 0/836 — same dependency.** `fulfilment_usable` is set only when `is_exact` + freight; depends on exact supplier resolution + CJ freight *(chargeable)* + the binding fix.
- **Compliance 0/836 — missing assignment.** The assembler hard-codes `compliance_risk = 'UNKNOWN'`; no compliance lane populates it. *(Missing automated research assignment — needs a compliance evaluation step.)*
- **Market price 4/836 and saturation 33/836 DO pass where evidence exists** — proving the gate evaluation is **correct**, not a gate-evaluation defect.

### Provider balances (verified separately from the internal discovery ledger)
`provider_call_budget`: **every provider has 0 active budgets and 0 remaining calls right now** — CJ, PRICESAPI, KALODATA, DATAFORSEO (MERCHANT/SELLERS/AMAZON/SEARCH_VOLUME/CLICKSTREAM), BRIGHTDATA, FASTMOSS. Internal `discovery_credit_allowance` is empty (balance 0). So **no chargeable qualification call can be made without a new bounded approval** — this is the mechanism for the consolidated request.

### Cause classification (founder's framework)
- **Evidence mapping / integration-not-connected DEFECT:** assembler ignores `commerce_concrete_supplier_resolution` → bound suppliers never certify economics. *(Fixable now, non-chargeable.)*
- **Missing automated research assignment:** concrete supplier resolution (867/887), compliance, stock, freight, and local-price lanes were never dispatched for most candidates.
- **Missing provider authorization + unfunded allowance:** all provider budgets exhausted; discovery ledger 0.
- **NOT** an incorrect gate evaluation (gates pass where evidence exists); **NOT** pure "missing provider evidence" (supplier catalogue + evaluations exist); **NOT** weakenable.

### Plan (in progress) — authorized non-chargeable first, then one consolidated request
1. **Fix the mapping defect (non-chargeable):** `fn_assemble_real_product_market` to consume a bound `CONCRETE_RESOLVED` supplier resolution (use the selected supplier product + treat as exact) before the category fallback, so bound suppliers certify landed cost/economics/fulfilment. Verify on the 3 bound rows + engine self-tests; no gate weakened.
2. **Auto-select the strongest 20 candidates** (not manual) by demand/competition signal + acceptable/unknown saturation + evidence confidence, excluding genuinely oversaturated.
3. **Run the existing assembler on stored data only** for the 20 (non-chargeable) and measure how many gates flip from stored evidence.
4. **Consolidated expenditure request** for the remainder: per provider (CJ exact supplier + freight; PricesAPI local price; compliance), exact API operation, gap resolved, number of calls, max cost, existing provider balance, expected evidence, commercial-display rights. No blanket authorization; no credit/subscription purchase; 13 Lovable credits preserved.

**Acceptance remains 10 genuinely qualified recommendations. BE674 stays OPEN.** No fabrication, no gate weakening, no slot-filling.

---

# BE674 §3 — Defect fixed + pilot cohort + consolidated expenditure request (2026-12-22)

## 3.1 Data-flow defect FIXED (non-chargeable) — `mig_554`
`fn_assemble_real_product_market` now consumes a **bound `CONCRETE_RESOLVED` supplier resolution** (identity already verified) before the naive category fallback, and honours it as `EXACT_PRODUCT`. **Additive** — products without a bound `csr` are unchanged.
- **Verified, no regression:** `fn_autonomous_discovery_selftest`, `fn_kalodata_commerce_adapter_selftest`, `fn_stage1_product_opportunity_invariants_selftest`, `fn_stage1_research_bridge_selftest` **all pass**.
- **Verified fix behaviour:** the bound product now returns `supplier_from_bound_resolution=true`, `match_class=EXACT_PRODUCT`, `supplier_cost=0.95`, `economics_certified=true`. Residual `certified_landed=null` because **freight + local price are still absent** (CJ freight + PricesAPI — the authorized pilot) — exactly the remaining, genuinely-chargeable gap. No gate weakened; `landed_cost` is still only certified when freight **and** price exist.

## 3.2 Auto-selected pilot cohort (20, not manual)
Selected automatically from the founder pool across US/GB/DE/FR/SG: non-AVOID, saturation **not** VERY_HIGH (over-saturated excluded), ranked by evidence confidence then opportunity score. Cohort is concentrated in **galaxy/star & nightlight projectors** (GB/DE/SG/US), a **digital picture frame**, **cold-brew coffee makers**, and **seasonal décor** — the candidates most likely to resolve. (Evidence confidence is mostly LOW/NONE precisely because supplier/price/freight have not been gathered — which is what the pilot does.)

## 3.3 Provider balances (verified) & internal config
`provider_call_budget`: **0 active / 0 remaining calls for every provider** (CJ, PRICESAPI, KALODATA, DATAFORSEO*, BRIGHTDATA, FASTMOSS). `research_budget_config`: **enabled=false**, per-run cap $0.075, monthly cap $0.526, authorized_market=SG only. `discovery_credit_allowance`: empty. So no chargeable qualification call can run without a new bounded approval.

## 3.4 Consolidated expenditure request (for authorization — nothing spent)
To take the 20 cohort candidates through the outstanding chargeable gates. **Rights-unresolved providers are deliberately excluded** (no blanket authorization).
| Provider | Exact API operation | Gap resolved | Calls (max) | Existing balance | Evidence returned | Commercial display rights |
|---|---|---|---|---|---|---|
| **CJdropshipping** (`cj-execute`) | product search + detail (exact supplier/variant/stock match) | Supplier identity, variant, stock | ≤ 40 (≤2 × 20) | 0 active | exact supplier, SKU/variant, stock, `supplier_cost` | Supply-side; internal economics only — supplier identity never shown to customers |
| **CJdropshipping** (`cj-execute`) | freight calculate (destination shipping) | Fulfilment route + landed cost | ≤ 20 | 0 active | shipping cost + transit days per market | Internal |
| **PricesAPI** (`pricesapi-execute`) | comparable price lookup | Local market price + economics | ≤ 20 | 0 active | local median/min/max + listing count | Comparable pricing (rights-cleared, labelled comparable) |
| **Compliance** | internal rule-based lane (to add) | Compliance gate | 0 (non-chargeable) | n/a | category restricted-product assessment | Internal |
| ~~DataForSEO Amazon/eBay exact-seller census~~ | — | Saturation/exact sellers (GPD.11) | **EXCLUDED — rights unresolved** | 0 active | — | **Not requested** until GPD.11 rights resolved |

- **Max cost:** governed by a hard cap. Provider per-call USD is sub-cent (the existing framework caps a run at $0.075); ~80 calls is well under **a proposed $5 hard ceiling** for the whole 20-candidate pilot. **Exact per-call provider USD to be confirmed against the CJ/PricesAPI contracts** (shopify.dev-style provider pricing is not reachable from this environment).
- **Mechanism:** enable `research_budget_config` for the 5 markets with a hard monthly cap, and provision bounded `provider_call_budget` approvals (CJ, PricesAPI) with explicit `max_calls`. No credit/subscription purchase; no Lovable spend; 13 Lovable credits preserved.
- **Expected outcome:** the pilot resolves supplier/economics/fulfilment/price for the cohort; the existing gates then promote **only** those that genuinely qualify (positive conservative net profit, strong margin, acceptable saturation). If fewer than 10 qualify, the actual number + remaining blockers (e.g., GPD.11 saturation rights) are reported — never back-filled.

**Status: BE674 OPEN.** Defect fixed + verified; cohort selected; request prepared. Awaiting authorization of the bounded pilot budget. No fabrication, no gate weakening, no slot-filling, $0 spent, 13 Lovable credits preserved, GOLD 11/22 unchanged.

---

# BE674 §4 — Authorized qualification pilot executed: results + decisive blocker (2026-12-22)
Founder authorized a bounded pilot (≤40 CJ, ≤20 PricesAPI, ≤$5 combined, preserve 13 Lovable credits). Executed live end-to-end. **Final result: the complete evidence→recommendation pipeline was verified, and a genuine structural blocker was reached. 0 of the demand-discovered cohort can be promoted — not a budget or provider limit, and not weakenable without fabrication.**

## 4.1 Balances verified before spend (free endpoints)
- **CJ** (live account CJ3989091): research endpoints each 1,000-call quota, 0 used; account points ~50,000. Research calls draw on included quota → **$0 marginal**.
- **PricesAPI**: **2,424 / 3,000 plan credits** remaining (pre-paid). Snapshot 1cr / search 2cr×limit / history 1cr-day.
- Both fail closed on exhaustion (never auto-buy). `discovery_credit_allowance` = 0.

## 4.2 Funnel measured empirically
- **Gate 0 — search eligibility** (`fn_stage1_supplier_resolution_qualified`, system's own fail-closed screen): of the top 20 auto-selected, **6 disqualified** — 2 identity-ambiguous generic concepts (reddit "kids nightlight projector", "digital picture frame"), 4 branded/IP (Ankerkraut, Thames & Kosmos, Govee, Ener-J). ~14 clean (several of those Christmas-seasonal with ~3-day windows).
- **Gate 1 — supplier identity resolution** (live): claimed + searched CJ `product.list` for "Northern Galaxy Light Aurora Projector" (GB); ingested 20 real CJ star-projectors ($3.87–$92). Resolved cross-supplier identity against all → **every candidate = `identity_tier: UNVERIFIED`, confidence NONE, variant_verified false**. Closest match: `concept_corroborated: true` but `product_form_match: false`, `missing_evidence: [variant_image_vision_unavailable, no_shared_product_identifier, exact_variant_unverified]`, `exact_variant_evidence.reasons: [no_authoritative_product_identity]`.

## 4.3 Decisive structural blocker (root cause, verified)
`fn_cross_supplier_exact_variant_check` certifies an exact variant ONLY via an **authoritative shared identifier**: `SHARED_GTIN`, `CJ_NATIVE_NAMESPACE` (opportunity identity = `candidate:pid:cjdropshipping:<pid>`), or an authoritative `supplier_ref`. There is **no title/photo/price/category path to exact** — by design, to prevent fabricated matches. Across the **entire 887-product demand-discovered cohort: 0 have a GTIN, 0 are CJ-native, 0 carry a designated variant.** Therefore none can reach `EXACT_VARIANT_VERIFIED`, so economics / stock / fulfilment cannot be certified and none can be promoted. **More CJ/PricesAPI calls cannot change this** — it is an identity-provenance gap in demand-side discovery, not a budget, provider-availability, or gate-evaluation issue. Correct and non-weakenable.

## 4.4 Consumption + restoration
- **CJ: 2 `product.list` calls** (GB; 2 points of ~50,000; 1 wasted on the ambiguous candidate before the claim-first rule was applied, 1 on the resolved candidate) + 1 free `setting.get`. **PricesAPI: 0 / 20.** Discovery credits: 0. **New dollar spend: $0** (CJ pre-paid quota; PricesAPI untouched). **13 Lovable credits preserved.** Well within the 40/20/$5 ceilings.
- **Safe state restored:** `cj_live_calls_enabled` = OFF; all 6 pilot `provider_call_budget` rows deactivated (CJ GB/DE/US/SG/FR + PRICESAPI PILOT_BE674).
- Legitimate research output retained (20 real CJ star-projector catalogue rows; honest UNVERIFIED resolution records).

## 4.5 Path to a permanent capability (founder decision required)
The pipeline is sound and rigorous; the blocker is the **input strategy**. Two routes to genuinely-qualified, exact-verified recommendations:
1. **Supplier-led discovery (recommended, reuses everything).** Start from CJ catalogue products (identity = CJ pid → `CJ_NATIVE_NAMESPACE` → exact by construction), then attach demand/price/saturation. Per product ≈ `product.query` + `stock.query_by_vid` + `freight.calculate` (3 CJ) + 1 PricesAPI → **10 products ≈ 30 CJ + 10 PricesAPI, inside the existing 40/20 budget.** Reuses the 1,061-row CJ catalogue, the full downstream pipeline, and existing scheduling for a permanent automated loop. Saturation gate guards over-listed items.
2. **GTIN-bridged demand-led.** Only works if the demand sources supply authoritative identifiers (GTIN/UPC). Current sources (Reddit/TikTok/merchant listings) return none, so this needs a new identifier-bearing source — not available now.

**BE674 remains OPEN.** Acceptance (10 verified premium recommendations) is unmet because the demand-discovered cohort cannot clear the exact-identity gate. Recommend authorizing a **supplier-led** qualification pilot (same budget caps) to demonstrate the 10. No fabrication, no gate weakening; $0 new spend; 13 Lovable credits preserved; GOLD 11/22 unchanged.

---

# BE674 §5 — Supplier-led continuation: pathways completed + logistics authorization gap (2026-12-22)
Founder authorized the supplier-led continuation (hybrid; CJ-native identity proves supply-side identity only, never demand; 38 CJ / 20 PricesAPI / $5). Executed:

## 5.1 Evidence pathways completed (code, non-chargeable) — `mig_555`
`fn_assemble_real_product_market` now wires the previously hard-coded gates:
- **Compliance** from `fn_compliance_pregate` (deterministic risk classifier → LOW/HIGH/CRITICAL/UNKNOWN) instead of hard-coded UNKNOWN.
- **Stock** from the bound supplier's ingested `supplier_enrichment.stock.state`, trusted **only** when supplier identity is exact (else UNKNOWN — fail-closed).
- **`economics_certified`** corrected to require landed cost **and** observed price (a bound supplier alone no longer implies certified economics — per founder instruction).
- Verified: all 5 engine self-tests pass (`fn_autonomous_discovery`, `fn_kalodata_commerce_adapter`, `fn_stage1_product_opportunity_invariants`, `fn_stage1_research_bridge`, `fn_supplier_led_research_projection`). No regression.

## 5.2 Supplier-led pipeline validated end-to-end to variant detail
- `fn_project_supplier_led_research` created a founder-private candidate opportunity (`supplier_research:CJ:<pid>`) with an honest initial decision **WATCH** (all six hard gates UNKNOWN — nothing fabricated).
- Live `product.query` returned full detail; **8 real variants ingested** via `fn_ingest_cj_product_media` (FRESH_PROBE_OK). Variant designation path available.

## 5.3 Genuine blocker — destination shipping lines (requires authorization)
The supplier-led chain halts at **freight → landed cost → economics**: no **authorized** CJ method authentically establishes destination shipping lines. CJ's `getReachableCountry` / `getAvailableLogistics` are **not in the edge allowlist**, and `freight.calculate` (which is allowed) refuses unless the supplier already carries a verified shipping line (`shipping_country_codes` ∋ dest or `CN_<dest>`). `product.list`/`product.query` do not return shipping countries. So for a **newly-discovered** supplier product, freight cannot be computed without manually seeding an unverified line — which would fabricate evidence and is correctly refused (the auto-mode oversight blocked the manual seed; not done). The 3 previously-bound products carry lines from an earlier research cycle; new ones cannot acquire them under the current method set.

**Minimal unlock (founder decision):** add CJ `getReachableCountry` (or `getAvailableLogistics`) — read-only, low/zero-cost — to the `cj-execute` allowlist + gate + dispatch, so shipping lines are established authentically before `freight.calculate`. Then the supplier-led chain (identity→variant→stock→freight→landed→price→economics→decision) completes within the existing budget. No gate weakened.

## 5.4 Consumption + restoration (this continuation)
- **CJ: 3 chargeable calls total** (2 `product.list` + 1 `product.query`; 3 points of ~50,000) + 1 free `setting.get`. **PricesAPI: 0 / 20.** **$0 new spend.** **13 Lovable credits preserved.**
- Safe state restored: `cj_live_calls_enabled` = OFF; all pilot `provider_call_budget` rows deactivated.
- `mig_554` + `mig_555` are the durable, tested capability improvements (compliance + stock + bound-supplier consumption + honest economics certification).

**BE674 remains OPEN.** The permanent pipeline is materially more complete (compliance + stock pathways wired, supplier-led projection + detail-probe validated). Demonstrating the 10 requires the one authorization above (CJ logistics method) to authentically establish shipping lines; no fabrication, no gate weakening, Lovable untouched, Shopify paused.

---

# BE674 §6 — Reconciled build sequence: BE674.01 verification + tracker reconciliation (2026-12-22)
Founder consolidated the sequence (BE674.01–.11 + the 13-requirement CQ standard + founder test). Approved BE674.01 (minimal CJ read-only logistics extension) **subject to verification of official endpoint capabilities, permissions and costs**.

## 6.1 BE674.01 — CJ logistics verification (what is confirmed vs blocked)
- **Capability / permission / cost (CONFIRMED, from the account):** the founder CJ account's own `setting.get` quota list shows `/logistic/getReachableCountry` and `/logistic/getAvailableLogistics` both enabled, `quotaLimit` 1000, `requestedNum` 0, `quotaType` 0 — i.e. quota-based like the other research endpoints, **$0 marginal**, and counted within the 37 remaining CJ calls. Authentication is the existing `CJ-Access-Token` (working).
- **Response semantics (CANNOT verify here — genuine access limit):** the CJ developer-docs host `developers.cjdropshipping.com` does **not resolve from this session** (DNS ENOTFOUND; not in the network allowlist), and web search does not carry the exact request/response contract. So the precise parameters/fields of the two named methods cannot be verified as the directive requires.
- **Verified equivalent available:** `freightCalculate` (already allowlisted, contract verified and working — net 452 account probe + prior freight calls) is the founder-sanctioned "appropriate supported equivalent." The only change it needs to establish lines authentically is to **server-force the CN origin** in `fn_cj_execute_dispatch`'s freight guard when no stored line exists (origin never caller-chosen; CJ confirms reachability; only CJ-confirmed lines are ingested — no route manufactured). This modifies a fail-closed safeguard the auto-mode oversight flagged once, so it is escalated for explicit confirmation rather than altered unilaterally.
- **Decision required (one of):** (a) allowlist `developers.cjdropshipping.com` so the named read-only methods are verified and added faithfully; or (b) confirm using `freightCalculate` as the equivalent with the server-forced CN-origin guard change.

## 6.2 Tracker reconciliation (§D) — completed work mapped; genuine gaps only
**Completed / preserved (do not rebuild):**
- `mig_554` — assembler consumes bound concrete supplier resolution.
- `mig_555` — assembler wires compliance (`fn_compliance_pregate`) + stock (exact-only) + corrects `economics_certified` (landed+price). 5/5 engine self-tests pass.
- Reused, verified, unchanged: AWD.01 identity, GPD gates, LEAN screening, EXT.01/03/04/06/07, supplier-led research projection, product identity + exact-variant check, profitability/economics resolver, lifecycle, competition/saturation, international expansion, recommendation reader, monitoring + schedules. No duplicate engines or jobs created.

**Genuine remaining implementation/acceptance gaps (BE674 OPEN):**
1. **BE674.01 shipping-line establishment** — pending the decision in §6.1.
2. **BE674.02 premium exact identity** — must use genuine CJ-native discovery (`candidate:pid:cjdropshipping:<pid>` → `CJ_NATIVE_NAMESPACE` in `fn_cross_supplier_exact_variant_check`), **not** the assembler's title-similarity `EXACT_PRODUCT` nor candidate-grade `supplier_research:` projections (per founder). The CJ-native discovery creator is barely exercised (1 product in catalogue); the path that mints that identity from a genuine CJ discovery needs to be identified/wired (no duplicate engine).
3. **BE674.05 demand evidence** — the cross-cutting gap: no currently-authorized source links **exact-product** purchasing demand + independent social proof to a supplier-identified product (category/concept demand is explicitly insufficient). Demand must become a premium **requirement**, not an optional score contribution.
4. **BE674.08 CQ standard** — the 13 requirements (CQ.01–CQ.13) must be integrated as mandatory premium gates alongside the existing six hard gates, reusing existing evidence functions.
5. **Markets** — premium pilot set is **US, GB, DE, AU, SG** (AU replaces FR); FR and others preserved outside the premium pilot. (AU was not in the earlier auto-selection; supplier-led selection will cover AU.)

## 6.3 Consumption / safe state (this turn)
No new chargeable provider calls (verification used existing `setting.get` data, web search, and a docs fetch that failed on DNS). CJ switch remains **OFF**; all pilot budgets remain **inactive** (safe state from §5 holds). Cumulative: **3 CJ of 40 (37 remaining), 0 PricesAPI of 20, $0 new, 13 Lovable credits preserved.** GOLD 11/22 unchanged. Shopify paused. BE674 OPEN.

---

# BE674 §7 — BE674.01 implemented + logistics→freight→landed proven live (2026-12-23)
Founder approved allowlisting the CJ docs host. Executed BE674.01 end-to-end.

## 7.1 Verified official contracts (CJ docs now reachable)
`developers.cjdropshipping.com/.cn` added to the environment allowlist (founder-approved). Official `/api2.0/v1/logistic/` contracts confirmed verbatim:
- **getAvailableLogistics** POST `{sku, startCountryCode, destCountryCode, platform?}` → `data:[{logisticsName}]` (empty array = unreachable; read-only; no cost field).
- **getReachableCountry** POST `{sku, logisticsName, startCountryCode}` → `data:[{countryCode,countryName}]`.
- **freightCalculate** POST `{startCountryCode, endCountryCode, products:[{quantity,vid}]}` → per-method `logisticName / logisticPrice(USD) / logisticAging(days)`.

## 7.2 Implemented (minimal, read-only) — `mig_556` + `mig_557` + edge cj-execute v23
- Added `logistic.available_logistics` to the cj-execute allowlist, `fn_cj_execute_gate` (chargeable → counts against the 40), `fn_cj_execute_dispatch` (server-constructs `{sku(from the vid's verified variant), startCountryCode:CN, destCountryCode:market}`; nonce-bound; founder-only; audited), and the edge branch (POST getAvailableLogistics).
- `mig_557`: `freight.calculate` reachability may be satisfied by a stored CJ `getAvailableLogistics` result (`supplier_enrichment.logistics_available.<market>`), not only `shipping_country_codes`. Origin stays **server-forced CN**. No shipping route is manufactured or written to `shipping_country_codes`; reachability is CJ-confirmed first.

## 7.3 Validated live (authentic CJ data)
Test product CJ `95839DC7…` ("Night light of Star Projector", supplier $5.46), variant `CJXFJTTY00160-Black-A-USB`, market GB:
- `product.query` → 8 variants ingested (`fn_ingest_cj_product_media`).
- **`getAvailableLogistics` → 22 shipping methods CN→GB** (CJPacket Ordinary/Eub, DHL Official, PostNL, YunExpress…) → reachability CJ-confirmed; recorded to `supplier_enrichment.logistics_available.GB`.
- **`freightCalculate` → 21 options; cheapest CJPacket Ordinary $6.57 (4–9 days)** → recorded as the GB representative freight.
- **Landed cost GB = $12.03** ($5.46 supplier + $6.57 freight), authentic, fed to the economics resolver. The logistics→freight→landed chain is now unblocked for products whose reachability CJ confirms.

## 7.4 Consumption / safe state
Cumulative CJ: **5 of 40** (2 `product.list` + 1 `product.query` + 1 `getAvailableLogistics` + 1 `freightCalculate`; **35 remaining**) + free `setting.get`. **PricesAPI 0/20. $0 new. 13 Lovable credits preserved.** CJ switch restored **OFF**; all pilot budgets **inactive**. GOLD 11/22 unchanged; Shopify paused.

## 7.5 Remaining for premium qualification (sequence continues)
Landed cost is now obtainable, but premium promotion still requires, per the consolidated directive: **BE674.02** genuine CJ-native exact identity (not the title-match / `supplier_research:` projection path); **BE674.04** PricesAPI local price → profitability scenarios; **BE674.05** exact-product demand + social proof as a hard requirement (the cross-cutting gap); **BE674.08** the CQ.01–CQ.13 standard as mandatory gates; markets US/GB/DE/AU/SG. These continue in sequence. **BE674 OPEN.**

---

# BE674 §8 — Demand-evidence feasibility established BEFORE spend (2026-12-23, $0)
Per the founder's research-efficiency instruction (establish whether authorized sources can supply exact-product demand + competition coverage *before* spending on more supplier products; do not scale an incomplete pathway). Verified from the capability + rights registries only — no provider credits spent.

## 8.1 Authorized source capability + rights (verbatim from registries)
| Need | Source(s) analyse-cleared + available | Exact-product? | Verdict |
|---|---|---|---|
| **Local price** | PRICESAPI (analyse_cleared, 2,424 cr) | yes (by product/query) | **OBTAINABLE** |
| **Competition / saturation** | PRICESAPI listing counts (analyse_cleared) | yes (per price query) | **OBTAINABLE** (adequate) |
| **Exact-product demand / sales** | KALODATA only (analyse_cleared) — TikTok-Shop product-native | yes, but keyed to **TikTok products** | **NOT obtainable for a CJ product** |
| Category/keyword demand | DATAFORSEO (analyse_cleared, GLOBAL) | **no — category-level** | insufficient per founder |
| FASTMOSS / EBAY / REDDIT / META_AD_LIBRARY / TIKTOK | **analyse_cleared = false** (not usable) | — | excluded |
| BRIGHTDATA | analyse_cleared but SOURCE_UNSUPPORTED (0 markets) | — | unusable |

Signal inventory confirms it: exact-product demand lives only in `COMMERCE_PRODUCT_NATIVE` (869 rows, sources kalodata/fastmoss) + `COMMERCE_SALES_MOMENTUM` (1) — all tied to TikTok-Shop (demand-led) products, none to CJ supplier products.

## 8.2 The structural blocker (genuine evidence/access)
- **Demand-led (Kalodata/TikTok) products** carry genuine exact-product demand + social proof, but cannot reach **exact CJ supplier identity** (0/887 GTIN; `fn_cross_supplier_exact_variant_check` accepts only SHARED_GTIN / CJ-native / authoritative supplier_ref; no image path).
- **Supplier-led (CJ) products** reach exact identity + economics (BE674.01–.03), but **no authorized source supplies consumer demand keyed to a CJ product** (CJ `listedNum` is reseller supply, not consumer demand).
- The only thing that could join the two is an **authoritative cross-platform identifier** (GTIN/barcode). CJ products carry a barcode (seen in `product.query`), but no authorized *demand* source exposes a matching identifier. **So BE674.02 (exact supplier identity) and BE674.05 (mandatory exact-product demand) cannot both hold for the same product under current authorized sources.**
- Consequence: the premium standard (all of CQ.01–CQ.13, demand mandatory) is not satisfiable for supplier-led candidates, and scaling CJ research across the catalogue would spend the budget without ever clearing BE674.05. Per instruction, **not scaled; $0 spent.**

## 8.3 Decision required to unblock BE674.05 (founder)
1. **Authoritative identity bridge (recommended):** authorize a GTIN/barcode-bearing data source, or a method that matches a demand-bearing (Kalodata) product to its exact CJ supplier via a shared identifier (CJ already returns a barcode). This joins genuine demand to exact supply and makes the full premium pathway achievable within budget.
2. **Relax one exact requirement:** accept Kalodata exact-product demand for the demand-led cohort paired with a **best-available (candidate-grade) CJ supplier** and clearly-labelled *reference* economics (changes BE674.02's exact-supplier-for-premium rule — honest, but not "exact").
3. **Hold the exact standard:** accept that ~0 products currently carry both, so premium is not demonstrable until option 1 lands.

Competition + price are ready (PricesAPI). The sole blocker to 10 premium recommendations is the demand↔identity join above. **BE674 OPEN.** $0 spent this unit; 35 CJ / 20 PricesAPI / 13 Lovable credits intact; switch OFF; Shopify paused; GOLD 11/22 unchanged.

---

# BE674 §9 — Authoritative identity bridge: existing sources exhausted ($0, no new enquiries)
Founder: retain the exact standard; exhaust existing authorized sources + stored evidence before any new integration; report the precise remaining blocker if they cannot establish a genuine identity bridge. Done, non-chargeable.

## 9.1 Priority 1 — stored identifier evidence (verified across all records)
- **Demand side — identifiers GENUINELY ABSENT.** Across 1,033 `commerce_products` (kalodata 810, dataforseo_merchant 160, fastmoss 47, reddit, dataforseo) and all 3,684 `commerce_signals`: **0 carry GTIN/EAN/UPC/barcode/MPN/ASIN** in `extended`, `provenance`, or signal `value`. `commerce_products` has no raw column, and the sources themselves don't supply identifiers (the lone native id is a platform-scoped Google product id, not a manufacturer GTIN — corroborated by CX02). Not an ingestion defect: genuinely absent.
- **Supplier side — barcode present but NON-AUTHORITATIVE, and ingestion-dropped.** CJ `product.query` returns a per-variant `barcode`; my pilot variant-catalog mapping omitted it (listV2 carries none; only 3 CJ rows hold one). Sampled values — `1598448174760`, `1600000069724`, `1600016053440` (+ CX02's `1600016885203`) — are valid-checksum EAN-13 but all sit in **unassigned GS1 prefix ranges (159x/160x)** in a sequential CJ scheme = **CJ-internal/factory codes, NOT GS1-registered GTINs**. So the CJ barcode answers the founder's question: a valid-format but **internal supplier code**, not an authoritative identifier. (Capturing it in ingestion is an actionable fix, but it does not bridge anything — nothing authoritative to match.)

## 9.2 Priority 2 — existing identity architecture
`fn_cross_supplier_exact_variant_check` already enforces the correct standard: exact identity only via SHARED_GTIN / CJ-native / authoritative supplier_ref (barcode/GTIN/exact_sku). Image/title/spec similarity assists candidate identification but cannot certify exact — unchanged, not weakened. The engine correctly returns `no_authoritative_product_identity` here because neither side carries an authoritative identifier.

## 9.3 Priority 3 — existing provider enquiries reconciled (no duplicates sent)
- **GS1 Ireland, Klarna, Affiliate.com:** enquiries already PENDING (awaiting written response, per BE661 report). Not re-sent. GS1 is **not an integrated source** (no adapter) and can only validate a GTIN already held — it cannot mint identity for generic/unregistered products, and the CJ codes are not GS1 GTINs.
- **GS1 UK / Kelkoo:** in the drafted-but-NOT-sent register (LAUNCH-READINESS E1–E5). Not sent.
- **CX02 (CJ documented same-product confirmation):** drafted, NOT sent, pending founder approval; and even it depends on CJ holding a cross-reference it has not been shown to possess.
- None can bridge **identifier-less generic products**: GS1 validates existing GTINs; Klarna/Affiliate/Kelkoo key by GTIN/brand that generic products lack on both sides. No new paid integration is authorized, and feasibility for identifier-less generics is negative.

## 9.4 Precise remaining evidence blocker (as requested)
**An authoritative product-identity bridge cannot be established from existing authorized sources or pending enquiries.** The demand cohort carries no authoritative identifier (genuinely absent) and the CJ supply carries only non-authoritative internal codes; GS1 cannot resolve unregistered/generic items; the catalogue/affiliate enquiries are unanswered and structurally key by identifiers the generics lack. Therefore the exact-standard conjunction BE674.02 ∧ BE674.05 remains unsatisfiable for the demand-discovered cohort, and BE674.04's demonstration (Priority 4) cannot be completed for even one product without an external identity source.

Resolution requires a founder decision on an **external** identity source (all currently unauthorized/unanswered): send the CX02 CJ confirmation; await/escalate the GS1/Klarna/Affiliate/Kelkoo responses; or source products that natively carry a GS1 GTIN on both sides (which excludes IP-blocked branded items from CJ). Non-chargeable fix available meanwhile: capture CJ `product.query` barcodes into the variant catalogue, labelled `NON_AUTHORITATIVE_SUPPLIER_CODE`, so the identity engine never mistakes them for GTINs.

**BE674 OPEN.** $0 spent this unit; no new enquiries; 35 CJ / 20 PricesAPI / 13 Lovable credits intact; switch OFF; Shopify paused; GOLD 11/22 unchanged.

---

# BE674 §10 — Identity-bridge continuation: ingestion fix + enquiry reconciliation (2026-12-23, $0)
Founder: send the existing CX02 CJ enquiry (after verifying not already sent, expanded per spec); fix the CJ barcode ingestion omission; reconcile the correspondence register; continue independent non-chargeable engineering; identity blocker prevents promotion only.

## 10.1 Priority A — CX02 CJ enquiry (BLOCKED on Gmail re-auth)
The expanded capability enquiry is finalized and **ready to send** (CX02 doc §CX.02B: authoritative same-product confirmation, manufacturer IDs, original GTIN/EAN/UPC, verified external↔CJ PID/VID/SKU mappings, an automated same-product API, generic-product sourcing verification, commercial permissions/costs — framed for scalable automated verification). **Could not send or verify from this session: the Gmail connector needs re-authentication** (the tool refused with a sign-in prompt). No prior send is retrievable from the backend. **Founder action required:** re-authorize Gmail (then I send/verify), or send CX02 §CX.02B via the CJ support thread / support@cjdropshipping.com. Not a duplicate — prior enquiries reconciled below.

## 10.2 Priority B — ingestion omissions inspected + fixed
- **CJ barcode omission FIXED — `mig_558`.** New reusable mapper `fn_map_cj_product_detail_enrichment(pid, cj_data)` turns a CJ `product.query` `data` object into the enrichment `fn_ingest_cj_product_media` consumes, **preserving each variant's `supplier_barcode`** with provenance `NON_AUTHORITATIVE_SUPPLIER_CODE` (explicitly not a GTIN), variant association and observation date. Verified on synthetic input: barcode preserved + labelled where present, omitted (not fabricated) where absent. CJ detail probes now capture barcodes consistently.
- **CJ barcode is NON-AUTHORITATIVE (verified).** The 3 CJ rows carrying a barcode (`1598448174760`, `1600000069724`, `1600016053440`) + CX02's `1600016885203` are valid-checksum EAN-13 but in **unassigned GS1 prefix ranges (159x/160x)**, sequential CJ internal codes — factory-assigned, not GS1-registered GTINs. Correctly recorded as supplier-scoped, not cross-platform authoritative.
- **Demand-side identifiers inspected — latent normalization gap found.** Across **all 120+ demand-provider ingestion/normalization functions, none captures gtin/ean/upc/barcode.** For social sources (Kalodata/TikTok/Reddit) identifiers are **genuinely absent** (not provided). For **DataForSEO merchant (Google Shopping)**, the normalizer (`fn_dataforseo_merchant_ingest_response`) maps title/product_id/price/seller/image/url but **drops `gtin` if the response carries one** — a latent omission. Exact forward-looking fix specified (add `gtin`/`brand`/`mpn` to the normalized item + persist to `commerce_products.extended->>'gtin'`), **not applied this turn**: its value is unverifiable without a new paid merchant call (no stored raw), and it would not help the already-ingested cohort — recorded as an actionable follow-up rather than a risky rewrite of two working functions for an unconfirmed benefit.

## 10.3 Priority 2 — identity architecture (unchanged, correct)
`fn_cross_supplier_exact_variant_check` enforces exact identity only via SHARED_GTIN / CJ-native / authoritative supplier_ref; similarity assists but never certifies. Not weakened.

## 10.4 Priority 3 — correspondence register reconciled (authoritative; supersedes stale entries; no duplicates)
- **GS1 UK** — contacted **30 November 2026** (awaiting response). Not re-sent.
- **Kelkoo** — contact form **submitted** (awaiting response). Not re-sent.
- **GS1 Ireland / Klarna / Affiliate.com** — enquiries sent, **pending response verification** (per BE661 report). Not re-sent.
- **European IP Helpdesk / IPOI** — contacted, awaiting response.
- **CX02 CJ same-product confirmation** — drafted + now expanded (§CX.02B); **ready, not sent** (Gmail re-auth). 
None of these can bridge identifier-less generics (GS1 only validates held GTINs; Klarna/Affiliate/Kelkoo key by GTIN/brand). No new paid integration authorized.

## 10.5 Priority D — independent engineering (scoped; identity blocker gates promotion only)
The 13-requirement CQ standard + mandatory exact-product demand/social-proof + lifecycle/competition + auto-reevaluation are to be wired as **mandatory premium gates** reusing existing engines (no rebuild). The honest consequence of making exact-product demand a hard gate is that it currently blocks ALL promotion (demand↔identity bridge unresolved) — which is correct. This is the next engineering unit; it does not require provider spend and does not depend on the identity bridge (it enforces the standard; the bridge supplies the evidence).

## 10.6 Consumption / safe state
$0 this turn (all DB/doc inspection + one schema-only migration + synthetic test). No new enquiries sent (Gmail down). **35 CJ / 20 PricesAPI / 13 Lovable credits intact; switch OFF; budgets inactive; Shopify paused; GOLD 11/22 unchanged.** BE674 OPEN. The one external dependency needing founder action is Gmail re-auth (to send CX02) + the pending identity-provider responses.

---

# BE674 §11 — Independent commercial-qualification engineering COMPLETED (2026-12-23, $0, deployed+tested)
Founder: complete the independent engineering now (no Gmail/provider wait); implement + deploy + test in-package; identity blocker gates promotion only. Done — all non-chargeable, deployed to prod, verified.

## 11.1 Identifier ingestion (§1) — DONE
- **CJ barcode (mig_558):** `fn_map_cj_product_detail_enrichment` preserves each `product.query` variant barcode as `supplier_barcode` + `barcode_authority=NON_AUTHORITATIVE_SUPPLIER_CODE` + observed date + variant association; verified on synthetic input. **Connection:** `fn_ingest_cj_product_media` has no production caller (only a selftest) — CJ detail ingestion is operator/orchestration-driven, so this mapper is the canonical helper for that path (the omission was in the ad-hoc mapping, now replaced); nothing else to re-wire.
- **DataForSEO merchant (mig_560 + mig_560b):** `fn_dataforseo_merchant_ingest_response` now carries `gtin`/`brand`/`mpn` when present; `fn_dataforseo_merchant_ingest_candidates` persists a VALID-format (`^[0-9]{8,14}$`) GTIN to `commerce_products.extended` (`gtin` for the SHARED_GTIN exact path + `manufacturer_gtin`/`gtin_source`/`gtin_authority=EXTERNAL_RETAIL_REPORTED`) and sets `identity_basis='shared_identifier'`. Backward-compatible; **verified via synthetic dry_run** (item with GTIN `0810073710017` captured; item without → null, not fabricated). No supplier-scoped barcode is ever classified as an authoritative GTIN.

## 11.2 Mandatory 13-requirement premium qualification (§2) — DONE
- **mig_559:** `fn_be674_premium_gate(req)` (pure: ALL 13 mandatory) + `fn_be674_premium_qualify(tenant,product,country)` (gathers the 13 from existing evidence — pod/pme/xident/signals/price/predictions/monitoring/rights/lifecycle — no duplicate engine). **Demand (CQ.02) and social proof (CQ.03) are now MANDATORY, not score components.** Missing evidence never passes (fail-closed; missing competition ≠ low competition). Country+tenant scoped.
- CQ.01 exact identity · CQ.02 exact-product demand · CQ.03 social proof · CQ.04 country isolation · CQ.05 competition/saturation · CQ.06 supplier/stock/shipping · CQ.07 local price · CQ.08 conservative net profit · CQ.09 compliance+fulfilment · CQ.10 monitoring · CQ.11 commercial predictions · CQ.12 commercial rights · CQ.13 early-opportunity/lifecycle.

## 11.3 Early opportunity / lifecycle (§3) — DONE
CQ.13 composes the existing `fn_stage1_early_opportunity_state` (emerging / early-growth only), so premium eligibility prioritises products before markets overcrowd. Per-country (scoped).

## 11.4 Auto-reevaluation + reader integration (§4) — DONE
- **mig_561:** `get_own_premium_recommendations(limit)` — ADDITIVE reader that reuses `fn_monday_top_opportunities` and promotes only products passing all 13 (`fn_be674_premium_qualify`); blocked ones list their unmet requirements. **Stateless/recomputed per call = automatic reassessment** (promote/downgrade) as evidence changes; existing monitoring/scheduling (`fn_monitor_saved_products`) handles freshness/removal. No duplicate engine or job. Granted to `authenticated`.

## 11.5 Verification (§5) — PASS
- `fn_be674_premium_qualification_selftest()` → **all_pass=true**: all-13-pass → qualified; **13/13 single-requirement negatives each blocked** (proves every requirement is mandatory, incl. missing identity / demand / saturation / profit / compliance); evidence-less product → fail-closed.
- Validation product (star projector, GB) → `premium_qualified=false`, 2/13 (correctly NOT promoted on supplier+freight alone).
- `get_own_premium_recommendations` → 0 premium / 0 ready-to-test considered (honest current state). Country/tenant isolation enforced by scoped reads. Fixtures never surface (base reader excludes `is_fixture`; gate reads persisted non-fixture decisions).

## 11.6 Honest state + resources
**0 products are premium-qualified today** — correct: exact identity (CQ.01) and exact-product demand (CQ.02) remain blocked on the external identity bridge (CX02 + pending GS1/Klarna/Affiliate/Kelkoo). The engineering now ENFORCES the standard and will surface the 10 the moment genuine evidence clears the gates; nothing is fabricated or promoted early. Migrations 558–561 deployed; selftest green. **$0 spent; 35 CJ / 20 PricesAPI / 13 Lovable credits intact; CJ switch OFF; budgets inactive; Shopify paused; GOLD 11/22 unchanged.** BE674 OPEN until 10 genuine premium recommendations across US/GB/DE/AU/SG.

---

# BE674 §12 — Independent engineering acceptance checks (2026-12-23, $0, deployed+tested)
Accepted migrations 558–561 + commit 0d5c5eb as the milestone; ran the targeted acceptance checks before declaring external identity the sole blocker. Two real defects were found and fixed (mig_562); nothing rebuilt.

## 12.1 Automatic candidate selection (§1) — DEFECT FOUND + FIXED
`fn_monday_top_opportunities` uses `DISTINCT ON (product_id)` (one *best* market per product) and `WHERE rk <= p_limit` (caps candidates *before* tiering). A premium reader built on it would evaluate each product in only one market and could truncate stronger candidates before qualification. **Fix (mig_562):** `get_own_premium_recommendations` now enumerates the eligible decision population **per (product, country) across all 5 markets** (reusing the same eligibility predicates — non-fixture, decision≠AVOID, not hidden, generic-only), qualifies each via the 13-gate, and applies the **Top-10 limit AFTER qualification+ranking** (by `product_opportunity_score`). Verified: the reader now scans **110 candidate rows** (vs. the single-best-market capped path).

## 12.2 Early opportunity detection (§2) — VERIFIED + DEFECT FIXED
Lifecycle drives **screening** already: `fn_progressive_product_screen` and `fn_market_demand_competition_assessment` consult the lifecycle engine. The early-opportunity ladder is `DISCOVERED<EMERGING<RESEARCH_PRIORITY<QUALIFIED_FOR_SUPPLIER_RESOLUTION<COMMERCIALLY_VALIDATED` — an *ascending* worthiness ladder that research builds, with **no declining/overcrowded state**; gating chargeable dispatch on it would be circular, so `fn_auto_dispatch_candidate_research` correctly does not re-gate (overcrowding is handled by CQ.05 saturation). **Defect:** mig_559's CQ.13 read a non-existent `stage` key → always false (dead gate). **Fix (mig_562):** CQ.13 reads `early_opportunity_state`, passing only on genuine early traction (≥ EMERGING). Verified: 53/60 sampled eligible rows reach EMERGING+ (CQ.13 is satisfiable, not a dead gate); DISCOVERED/UNKNOWN never passes.

## 12.3 Automatic reevaluation (§3) — VERIFIED + DEMONSTRATED
Scheduler is live: `fn_monitor_saved_products_sweep(30,10)` daily (jobid 3) → `fn_monitor_saved_products` → `fn_saved_product_evidence_snapshot` + `fn_monitor_apply` re-check stored evidence and emit change events; `fn_discovery_refresh_reconcile(30)` every 15 min (jobid 1). The premium gate is stateless (recomputed per read), so promote/downgrade/remove track current evidence. **Demonstrated with an isolated fixture** (cleaned up; `is_fixture=true` so it never surfaced): baseline 12/13 → each single evidence mutation dropped the matching requirement (excessive saturation→CQ.05, negative profit→CQ.08, unresolved risk→CQ.09, demand removed→CQ.02, identity removed→CQ.01) → decision deleted → product drops out. Residue confirmed 0.

## 12.4 Workspace integration (§4) — VERIFIED; frontend change recorded (no credits spent)
The deployed authenticated UI (route `/workspace/recommendations`) references neither reader literally in `src`; `get_own_premium_recommendations` is new this session and is **not yet consumed**. **No launch-gate bypass:** the legacy `tier='PREMIUM'` in `fn_monday_top_opportunities` is an *evidence-quality badge* (corroborated demand + named source + freshness), explicitly orthogonal to gating and "not launch-safe"; the BE674 commercial-premium standard (13 CQ gates) is served **only** by `get_own_premium_recommendations`. **Exact remaining frontend change (Lovable, deferred, no credits spent):** the Workspace premium Top-10 section must call `get_own_premium_recommendations(10)` (authenticated RPC) and render `premium[]` + an honest empty-state from `premium_count=0` with `premium_blocked[]` reasons; do not source the premium section from `get_own_opportunity_recommendations`.

## 12.5 Evidence quality (§5) — VERIFIED with isolated fixtures; defect fixed
The gatherer `fn_be674_premium_qualify` reads **actual persisted evidence** per requirement (not just the pure gate): the fixture test flipped each requirement by mutating its backing row. Honesty invariants hold by construction: CQ.06/08 read the decision's stock+economics gates (full landed cost, not supplier+freight), CQ.09 reads the full `compliance` hard gate (not the preliminary pregate), CQ.05 reads the saturation engine's `saturation_state.level` (not raw listing counts). A bare synthetic fixture **cannot** reach `premium_qualified=true` because CQ.13 requires the real lifecycle engine to classify ≥ EMERGING — so fixtures never fabricate a genuine recommendation. Pure-gate selftest remains green (all_pass; 13/13 negatives block).

## 12.6 External identity (§6) — unchanged
CX02 ready to send (pending Gmail re-auth — no other authorized business-mail connector available). GS1 UK / Kelkoo / GS1 Ireland / Klarna / Affiliate.com correspondence pending, no duplication. Exact commercial standard retained; no reference-economics substitution for premium.

## 12.7 Acceptance summary (§7) — engineering vs commercial, stated separately
- **Engineering acceptance: PASS.** The 13-requirement premium gate, all-market Top-10 reader (limit after qualification), stateless auto-reevaluation, lifecycle-in-screening, DataForSEO/CJ identifier preservation, and the positive/negative + isolated-fixture regressions are implemented, deployed and verified; two defects (CQ.13 key, pre-qualification truncation) found and fixed. Migrations 558–562. Selftest green; fixtures cleaned; `$0`; 35 CJ / 20 PricesAPI / 13 Lovable credits intact; CJ switch OFF; Shopify paused; GOLD 11/22 unchanged; no duplicate builds/trackers.
- **Commercial-evidence acceptance: NOT YET MET (correctly).** 0 products are premium-qualified. The binding blockers are **CQ.01 exact identity** and **CQ.02 exact-product demand** — the external identity bridge (CX02 + pending provider replies). One frontend wiring change (above) remains to surface the premium reader; it needs Lovable credits and is recorded, not spent. BE674 stays OPEN until 10 genuine premium recommendations pass all 13 and are verified in the authenticated workspace.

---

# BE674 §13 — Final integration corrections (2026-12-23, $0, deployed+tested)
Accepted mig_562 + `6719ad3`; preserved migrations 554–562. Completed the demonstrated outstanding requirements A–E. Migrations 563–565.

## 13.A Commercial lifecycle qualification — DONE (mig_563)
CQ.13 no longer rests on the research-progression ladder alone. It now requires BOTH: (i) research worthiness (`early_opportunity_state` ≥ EMERGING) AND (ii) a genuine **commercial window** from the existing `fn_product_lifecycle_state` — `lifecycle_state ∈ {EMERGING, GROWING}`, excluding `DECLINING` / `SATURATED` / `MATURE` / `INSUFFICIENT_EVIDENCE`, and `competition_saturation.state ≠ SATURATED` with no `observed_high_saturation`. This reuses the existing lifecycle engine (demand persistence via score trajectory, competition/saturation via distinct sellers, search momentum via `fn_search_momentum`); no new engine. Seasonal intelligence (`fn_product_seasonal_intelligence`) is a **calendar planning assumption**, not observed demand, so it is carried as advisory evidence only (hard-gating on it would fabricate demand). Also added a **non-circular commercial-lifecycle priority gate** to `fn_auto_dispatch_candidate_research`: chargeable deep research is deprioritized (`HELD_LIFECYCLE_DEPRIORITIZED`) for markets the lifecycle shows DECLINING/overcrowded; fresh/UNKNOWN markets proceed (research builds the evidence), and any lifecycle error never blocks dispatch.

## 13.B Autonomous monitoring acceptance — DONE + DEMONSTRATED (mig_564/565)
Added `be674_premium_status` (stateful, RLS owner-scoped, fixtures excluded), `fn_be674_premium_reevaluate` (computes the gate, compares to prior, records PROMOTED/DOWNGRADED/IMPROVED/DETERIORATED/REMOVED), and `fn_be674_premium_reeval_sweep` (iterates the eligible decision population, fixtures excluded). Hooked into the **existing** scheduler (`fn_monitor_saved_products_sweep`, cron jobid 3) — no new cron. Live sweep re-evaluated **169 real (product,market) rows**, 0 premium, **0 fixture rows**. Isolated fixture through the real reeval pathway: `TRACKED(12) → DETERIORATED(11) → IMPROVED(12) → REMOVED`; fixture fully cleaned (0 residue). Fixtures cannot be customer-visible (is_fixture excluded from the sweep and the recommendations reader; RLS owner-scoped) and never count as recommendations. Stateful — not a stateless reader alone.

## 13.C Workspace integration preparation — PREPARED (no credits spent)
Exact frontend patch in `docs/BE674-FRONTEND-PREMIUM-PATCH-SPEC.md`: add `fetchOwnPremiumRecommendations()` + fail-closed decoder in `src/lib/business-discovery/opportunity-recommendations-api.ts` (mirrors the existing `supabase.rpc` pattern), add one **"Premium — commercially qualified (13/13)"** section to `opportunity-recommendations-view.tsx` with an honest empty state, and relabel the legacy `tier:"PREMIUM"` badge to **"Evidence tier"** to distinguish the evidence-quality badge from commercial premium. Estimate **~3–5 Lovable credits**, bundled into ONE deployment. Requires founder authorization to spend; not executed.

## 13.D External evidence — unchanged
CX02 CJ enquiry ready; GS1 UK / Kelkoo / GS1 Ireland / Klarna / Affiliate.com pending; no duplication; no new paid integration. Authoritative exact-product + variant verification retained; no reference-economics substitution for premium.

## 13.E Final controls — VERIFIED
`$0` this turn; **35 CJ / 20 PricesAPI / 13 Lovable credits intact**; CJ live switch OFF (no enabling row, fail-closed); BE674 CJ/PricesAPI budgets inactive (the single active budget is the unrelated AWD KALODATA daily-pilot, 1/1 consumed, expiring — left untouched); Shopify paused; GOLD acceptance **11/22 unchanged** (BE674 is backend commercial qualification, not a GOLD GPD unit — nothing added to the GOLD tracker; recorded here, no duplicate tracker). No duplicate builds/engines/schedulers/trackers. Migrations 563–565 deployed; selftest green.

**Engineering acceptance: PASS** (A, B, C-prepared, E). **Commercial-evidence acceptance: NOT YET MET (correctly)** — 0 premium; binding on CQ.01 exact identity + CQ.02 exact demand (the external identity bridge, §D) and the one recorded frontend deployment. BE674 remains OPEN until 10 genuine premium recommendations satisfy all 13 across US/GB/DE/AU/SG and appear in the authenticated workspace.

---

# BE674 §14 — Consolidated frontend deployment via GitHub sync (2026-12-23, 0 Lovable credits)
Founder chose the GitHub-direct path (no Lovable agent credits). Implemented, verified and deployed through the established Lovable↔GitHub sync.

## 14.1 Path discovered
The Lovable project "Pulse Implementation" is mirrored to GitHub repo **`actioncorllen/https-www-globalintelligenceactions-com`** (clone HEAD matched the project's `latest_commit_sha` exactly). Lovable syncs its connected branch (`main`) back into the editor/deploy, so a normal git push deploys **without consuming Lovable build credits**.

## 14.2 Implementation (4 files, commit `5c668da`, branch → merged to `main`)
- `src/lib/business-discovery/opportunity-recommendations-api.ts`: `PremiumRecommendation`/`PremiumOutcome` types, fail-closed `decodePremium` (requirements default false; non-ok ⇒ temporary_failure), `fetchOwnPremiumRecommendations` (`supabase.rpc('get_own_premium_recommendations',{p_limit:10})`, tenant server-derived), `PREMIUM_REQUIREMENT_KEYS`/`LABELS`.
- `src/hooks/use-premium-recommendations.ts`: react-query hook mirroring the opportunity hook.
- `src/components/business-discovery/opportunity-recommendations-view.tsx`: new **"Commercially Qualified — Premium"** section — automatic Top-10, evaluated independently across US/GB/DE/AU/SG, 13/13 badge, per-requirement checklist (explainable), commercial entry-window (lifecycle) line, honest empty state listing held candidates with humanised missing requirements, and the same product drawer (demand/competition/supplier/economics/risk panels). Legacy tier legend relabelled **"Evidence-quality tiers"** with an explicit distinction note (evidence quality ≠ 13-point commercial qualification). Responsive (grid-adaptive). Display-only; no new commerce/publish gates. Legacy pathways cannot mislabel: the premium section is sourced ONLY by `get_own_premium_recommendations`.
- `opportunity-recommendations-view.test.tsx`: mock the premium hook + 4 regression tests.

## 14.3 Verification (local, before merge to main)
- **tsc --noEmit: 0 errors** (whole project).
- **vitest: 149 files / 1299 tests pass** (incl. the 4 new premium tests). No regressions.
- **vite production build: success** (exit 0).
- Enabling step: founder approved adding `europe-west1-npm.pkg.dev` + `europe-west4-npm.pkg.dev` (Google Artifact Registry hosting the private `@lovable.dev` toolchain) to the Default environment allowlist so the toolchain could install. Left in place (legitimate package registries for future frontend builds). **No Lovable credits used.**

## 14.4 Deployment + sync
Fast-forwarded `main` `092659e → 5c668da` (no history rewrite, per AGENTS.md) and pushed. `get_project` confirms `latest_commit_sha = 5c668da`, `status: ready`, `error: null`, `is_published: true` — Lovable synced and accepted the commit with no build error.

## 14.5 Residual verification + controls
- **Authenticated-workspace eyeball:** the live `/workspace/recommendations` render requires a founder login (no credentials in this session). The deployed code is verified by the full test suite (which renders the exact view with real data shapes) + the production build + the confirmed sync. With 0 products currently premium-qualified, the section will show the **honest empty state** ("No commercially qualified premium products yet") plus held-candidate reasons — correct.
- **Controls:** 0 Lovable credits spent (13 intact); 35 CJ / 20 PricesAPI / $5 ceiling untouched; CJ switch OFF; Shopify paused; GOLD 11/22 unchanged; no duplicate builds/trackers. Backend migrations 554–565 preserved.

**Frontend engineering acceptance: PASS** (implemented, type-checked, 1299 tests green, built, deployed, synced). **Commercial-evidence acceptance: still NOT YET MET (correctly)** — 0 premium; binding on the external identity bridge (CX02 + GS1/Klarna/Affiliate/Kelkoo). BE674 remains OPEN until 10 genuine premium recommendations pass all 13 and are visible (non-empty) in the authenticated workspace.

---

# BE674 §15 — Founder acceptance defect fixed + published to live domain (2026-12-23, 0 Lovable credits)
Founder reported two defects on the authenticated **production** Recommendations page: (1) only DE/SG/AU/US shown — **GB missing**; (2) legacy **"Opportunity Tiers"** heading still visible (i.e. the §14 relabel wasn't live).

## 15.1 Root causes (traced end-to-end)
- **GB missing:** the market filter was derived from the opportunity feed, and `fn_monday_top_opportunities` collapses to **one best market per product** (`DISTINCT ON (product_id)`). GB — despite having the **most** decisions (334, vs DE 304 / US 264 / SG 41 / AU 23) — is never any product's single best market, so it was dropped from the feed and the filter. Backend trace confirmed GB is fully present (country isolation intact).
- **"Opportunity Tiers" still live:** the GitHub sync updates the Lovable **editor/preview** but does **not** deploy the **custom domain**. Verified by content hash: local build of `039cc6f` produces `workspace_.recommendations-DqW27Tss.js`; before publish that chunk returned **404** on `www.strateloq.com` (stale build). A separate Lovable **publish** is required.

## 15.2 Fix (mig_566 + 3 frontend files, commit `039cc6f`)
- **mig_566:** `get_own_premium_recommendations` now reads the autonomous monitoring status (`be674_premium_status`) and returns `market_breakdown` for **all five approved markets** (US/GB/DE/AU/SG) = `{evaluated, qualified, not_qualified}`. Distinguishes **evaluated-none-qualified** (evaluated>0) from **no-coverage** (evaluated=0). Country-isolated; fixtures excluded; no provider call. Verified: breakdown returns all 5 (GB 58/0, DE 36/0, US 31/0, AU 23/0, SG 21/0).
- **Frontend:** the premium section now renders a dedicated market filter that **always shows all five approved markets, selectable even at zero qualified**, with honest per-market states (no-coverage vs evaluated-none-qualified) and per-market held-candidate reasons. The legacy tier legend is **"Evidence-quality tiers"** (the old "Opportunity tiers" string is gone from the build).
- Verification: tsc 0 errors; vitest **149 files / 1301 tests** pass (+2 new: all-5-markets incl. GB always present; evaluated-none-qualified vs no-coverage). vite build ✓.

## 15.3 Deploy + live verification
Pushed `5c668da → 039cc6f` to `main` (GitHub sync, 0 credits). Then **published** via Lovable `deploy_project` (the custom-domain deploy that sync does not perform). **Verified on the live domain:** `www.strateloq.com` and `strateloq.com` now return **HTTP 200** for `workspace_.recommendations-DqW27Tss.js`, and that served chunk contains `premium-market-filter`, `Commercially Qualified — Premium`, `Evidence-quality tiers`, and the honest per-market empty text — with **0 occurrences of the legacy "Opportunity tiers"**. **Lovable credit usage today: build 0, total 0** (all 13 preserved).

## 15.4 Status
BE674.10 frontend acceptance **remains PENDING founder verification** (per directive) — the fixes are deployed and technically verified on the live domain, but the founder should confirm all five markets (incl. GB) are visible/selectable and the "Evidence-quality tiers" heading shows in the authenticated workspace (a hard refresh may be needed to clear browser/CDN cache). Preserved: 13 mandatory requirements, strict country isolation, 35 CJ / 20 PricesAPI / $5 untouched, CJ OFF, Shopify paused, GOLD 11/22, backend migrations 554–566. Commercial-evidence acceptance still correctly NOT met (0 premium; binding on the external identity bridge).

---

# BE674 §16 — BE674.10 FOUNDER ACCEPTED; identity-bridge correspondence blocked on Gmail (2026-12-23)
**Founder acceptance confirmed 23 Dec 2026** — all five BE674 frontend acceptance checks passed in the authenticated production workspace. Recorded in the existing **LIVE MASTER — GOLD tracker** ("Strateloq — Polished Master Launch Roadmap", `Launch Acceptance Decisions` tab, row 18) as **BE674.10 — COMPLETE — FOUNDER ACCEPTED**, with mig_566, frontend commit `039cc6f`, backend record `68cbc1e`, and the 1,301-test regression. **GOLD acceptance unchanged at 11/22** (BE674.10 is not a GPD GOLD unit).

**Next-phase work (authoritative identity + exact-product demand):** the only remaining path is the external correspondence — CX02 CJ same-product confirmation + pending GS1 UK / GS1 Ireland / Klarna / Affiliate.com / Kelkoo enquiries. **This is blocked:** the Gmail connector is disconnected (needs founder re-authorization via claude.ai connector settings), so CX02 cannot be sent and provider replies cannot be read. No other authorized business-mail connector is available. There is **no further non-chargeable engineering** that resolves the bridge (existing stored sources exhausted: demand side carries zero authoritative identifiers; CJ barcodes are non-authoritative; "no new major builds or paid integrations" per directive). CX02 remains drafted and ready. **BE674 stays OPEN** until 10 genuine premium recommendations pass all 13 and appear (non-empty) in the authenticated workspace. Controls preserved: 35 CJ / 20 PricesAPI / $5 / 13 Lovable intact; CJ OFF; Shopify paused.

---

# BE674 §17 — CJ sourcing identity-bridge reconciliation (2026-12-23, $0, non-chargeable)
Consolidated assignment (8 items). Reused existing infrastructure; no duplication; no provider calls.

## 17.1 Infrastructure reconciled (item 1) — BE385–388 + CX02 + mig 554–566
The CJ sourcing + identity lifecycle already exists and is reused (not rebuilt): table `cj_sourcing_requests`; recorders `fn_record_supplier_identity_confirmation` (tenant,product,source,supplier_pid,confirmed_variant_sku,confirmation_ref,confirmed_by,note) and `fn_record_supplier_product_url` (service-role, https cjdropshipping.com product-level only, provenance FOUNDER_VERIFIED_SUPPLIER_PORTAL); readiness gate `fn_supplier_sourcing_link_readiness` (identity via the BE246 `fn_cross_supplier_exact_variant_check`, authorised supplier URL, fresh availability → CONFIRMED_DIRECT_SOURCING/BLOCKED); CJ executor `cj-execute` + `fn_cj_execute_dispatch`. Premium qualification engine = mig 559–566 (13-gate + autonomous monitoring + per-market reader). All intact.

## 17.2 Existing CJ sourcing requests reconciled (item 2) — RESUME, do not duplicate
Two requests on file (`cj_sourcing_requests`):
- **`6df1bd54` — Nitro Cold Brew Maker (US), CJ dashboard Sourcing ID `CJSPU958989970`** — status `PENDING_EXTERNAL_CJ_SOURCING` (founder-confirmed manual dashboard submission). Reconciled facts: `product/sourcing/create` **reachable + authorized**; **`paid_sourcing=false` (FREE)**; **quota `1/5` used → 4 remaining**; `required_field_discovered: productImage`; dashboard Sourcing IDs are **NOT** API-queryable via `product/sourcing/query` (only the API `sourceId` from `create` is); used `accept_similar_products=true`. Awaits CJ dashboard outcome + a reference image to complete via API.
- **`7a2e7265` — Novelty Old Man Face Ski Mask (GB), suspected CJ PID `2609290358281623700`** — status `PREPARED_NOT_SUBMITTED`; product-level SAME_PRODUCT_IDENTITY but **variant_verified=false** (CJ exact-variant mapping needs visual/specification evidence we cannot produce; external source is FastMoss, excluded as exact evidence). Awaits founder dashboard submission.
No new/duplicate tickets created.

## 17.3 CJ URL-based sourcing pathway verified (item 4) — `acceptSimilar=0`
`product/sourcing/create`: **permissions** authorized; **cost** FREE (no paid-sourcing charge); **quota** 4 of 5 remaining; **required inputs** a `productImage` (reference image) + an external product reference; **exact mode** `acceptSimilar=0` (vs the `accept_similar_products=true` used before). **Exact-variant confirmation** from CJ requires visual/spec evidence; API status is queryable only by the `create`-returned `sourceId`, not dashboard IDs. **Submission from this session is not viable** without a reference image and (for exact variant) manual founder dashboard review — both existing requests hit exactly this. No new request submitted (item 4 says verify before submitting; the prerequisites are unmet).

## 17.4 Candidate availability (item 3) — the binding gap
Queried the demand-verified cohort (COMMERCE_PRODUCT_NATIVE / COMMERCE_SALES_MOMENTUM): **0 carry a sourceable external listing URL** (`product_url` null across all; their only URLs are TikTok **CDN image** links, not listing pages). The DataForSEO **merchant** cohort carries listing URLs (Walmart/Amazon/Google Shopping) but is listing-presence, **not** verified demand. **No product has both a sourceable listing URL and verified demand**, so the URL-based `acceptSimilar=0` pathway has no valid demand-verified input candidate. (Kalodata images are display-cleared for authenticated research only; sending one to CJ as a sourcing reference may exceed those rights — a rights boundary, not assumed.)

## 17.5 Proprietary evidence + PricesAPI (items 5–6)
- Item 5: the independently-authorized **merchant/supplier records** (DataForSEO merchant: listing URL + seller + price; CJ supplier: PID/VID/SKU/barcode) are reused via existing provenance (`commerce_supplier_products`, `commerce_cross_supplier_identity`, `catalogue_source_rights`) — no parallel engine. They establish listing presence/economics, not the authoritative identity bridge on their own.
- Item 6: PricesAPI catalogue/retailer-URL matching applies only to a **confirmed** product; none is confirmed yet, so there is nothing to match — **0 PricesAPI calls spent** (20 preserved). To be exhausted the moment a product's identity is confirmed.

## 17.6 One-product target (item 7) — blocked at CQ.01
No product currently clears CQ.01 (authoritative exact identity): the two sourcing requests await founder CJ-dashboard resolution (Nitro) / submission + visual exact-variant confirmation (Ski Mask), and no demand-verified product has a sourceable URL for a new `acceptSimilar=0` request. CQ.02–CQ.13 engineering stands ready; the bridge is externally bound.

## 17.7 Google Trends / BigQuery (item 8) — recorded
**Google Trends API alpha application: SUBMITTED 2026-12-23.** **BigQuery: evaluated and NOT selected** — the tested 100 rising terms yielded no relevant dropshipping product candidates, so no BigQuery integration is pursued (no new paid integration).

## 17.8 Genuine blockers to escalate (access/rights)
1. **CJ exact-variant confirmation** can't be produced programmatically from this session — it needs founder **CJ-dashboard** submission + a reference image (the two existing requests confirm `product/sourcing/create` needs `productImage` and dashboard IDs aren't API-queryable). The founder resolving/polling the two existing CJ dashboard requests is the unblock.
2. **No demand-verified product carries a sourceable listing URL**, so the URL-based `acceptSimilar=0` pathway has no input; closing this needs either a demand source that also yields listing URLs, or the CJ dashboard sourcing outcomes.
3. **Image rights**: Kalodata images are authenticated-research-display only; using one as a CJ sourcing reference likely exceeds that grant (don't assume permission).
Controls preserved throughout: 35 CJ / 20 PricesAPI / $5 / 13 Lovable intact; CJ live OFF; Shopify paused; GOLD 11/22; country/tenant isolation + Product Asset Lock unchanged. BE674 remains OPEN.

---

# BE674 §18 — Bounded Kalodata Product Detail identity-recovery test (2026-12-23, 0.1 Kalodata credit)
Executed the authorized one-product Product Detail test to attempt exact-identity recovery for a demand candidate. **Result: Kalodata Product Detail does NOT supply authoritative product identity.**

## 18.1 Integration + balance (items 1–2)
Reconciled the existing Kalodata Product Detail pathway (reused, not duplicated): `fn_kalodata_run_product_detail` → `fn_kalodata_op_reserve` (quote via `fn_discovery_refresh_quote`) → `fn_discovery_refresh_authorize` → `fn_kalodata_op_fire('kalodata-product-detail')` → `fn_persist_kalodata_product_detail`. Balance ample (`kalodata_pilot_state.last_balance 12.4`, ceiling 4.2, 0.1/call). The reserve gate requires an active `provider_call_budget(KALODATA, founder, market)` (`provider_authorized`); none existed for GB.

## 18.2 Candidate (item 3) + test (item 4)
Selected the most promising generic, demand-verified candidate with a bound Kalodata id and acceptable (non-saturated) competition: **"Interactive Moving Dog Toy, Automatic Rolling & Bouncing Plush Squirrel" (GB)**, product `ef9af4d4-…`, `kalodata_product_id 1730022317524621403`, 3 demand signals, saturation UNKNOWN (not SATURATED), WATCH. No prior stored Product Detail → one live call. Provisioned a bounded KALODATA/GB `provider_call_budget` (max 1), fired (status 200, `SUCCESS_DETAIL`, persisted REFERENCE_ONLY), then **deactivated the budget** (safe state; the 1 remaining active KALODATA row is the unrelated expired AWD DE pilot).

## 18.3 Evidence recovered (item 5) — the decisive finding
The Product Detail response carries **TikTok-Shop demand metrics only**: revenue / video_revenue / live_revenue / sales_volumn, creator_number / video_number / live_number, min/max/unit price, commission_rate, launch_date, product_review_count, category ids (602118/818696/819080), master_image_url, revenue_trend. **`variants_present=false`, `attributes_present=false`, `description_present=false`.** There is **NO product-listing URL, NO manufacturer identifiers (GTIN/UPC/EAN/MPN), and NO variant specifications.** So **CQ.01 (authoritative exact identity) cannot be established from Kalodata Product Detail** — it supplies demand + an image + category + price, not product identity. No URL invented; similarity not certified as exact.

## 18.4 Downstream (items 6–7)
With no identifier or sourceable URL recovered, there is nothing to feed the CJ URL-based sourcing (`acceptSimilar=0`) or PricesAPI retailer-URL matching for this product (0 CJ / 0 PricesAPI calls). Kalodata imagery was **not** sent to CJ (respected). The one-product CQ-13 target remains blocked at CQ.01.

## 18.5 Market coverage (item 8)
Kalodata TikTok-Shop demand coverage in the active pilot is **GB / US / DE**. **AU (and SG) have no Kalodata demand coverage** in the current pilot → an alternative authorized AU demand source would be required (none added — no new subscription). US/GB/DE/AU/SG all preserved as the premium set.

## 18.6 Consumption + controls
**Spent: ~0.1 Kalodata credit (one Product Detail call).** 0 CJ / 0 PricesAPI / 0 Lovable. Kalodata budget ample (~9–12 cr remaining). CJ live OFF; Shopify paused; GOLD 11/22; country/tenant isolation + Product Asset Lock + completed migrations (554–566) unchanged; test budget deactivated.

## 18.7 Genuine blocker (unchanged, now empirically reinforced)
Authoritative exact identity for a demand-discovered product is **not obtainable from Kalodata** (Product Detail included) — the demand source carries no sourceable listing URL or manufacturer identifier. The bridge still requires either CJ **sourcing** of a founder-submitted external listing (the 2 existing `cj_sourcing_requests`, §17) or a provider identity confirmation (CX02) — both external/founder-bound. BE674 remains OPEN until a genuinely qualified premium product passes all 13.

---

# BE674 §19 — Non-chargeable identity + accounting continuation (2026-12-23; $0, 0 paid calls)
All reads + one UPDATE (budget backfill). No paid discovery, no new builds/subscriptions/sourcing submissions.

## 19.1 Native product id (item 1)
GB dog-toy candidate `ef9af4d4-4875-404d-9c29-0dfa36768fdc` → **Kalodata native product id `1730022317524621403`** (confirmed in `commerce_products.extended.kalodata_product_id` and the persisted detail `product_id`).

## 19.2 TikTok Product Link (item 2)
The persisted Kalodata Product Detail has **26 data keys — none is a product link / `detail_url`** (revenue/sales/creators/videos/live, category ids, price range, commission, launch_date, `product_shop_id`, `master_image_url`, revenue_trend). The founder's note is correct: the **Kalodata dashboard exposes a "TikTok Product Link" field the OpenAPI `product/detail` endpoint does not return.** Recovery therefore requires a **founder dashboard lookup** (search native id `1730022317524621403`, market GB, read the Product Link). **No URL was constructed or invented.** Rights note: the recovered link points to the *public TikTok-Shop listing* (a reference, not Kalodata raw data or imagery), so using it to identify the product for CJ sourcing is defensible under the Kalodata grant (display/analyse cleared; raw-resale + creative reuse prohibited) — but it is Kalodata-surfaced data, so treat it as a reference only, with attribution preserved in-platform.

## 19.3 Verified listing identity (item 3) — before any CJ sourcing
From the persisted detail: **listing/native id** `1730022317524621403`; **market** GB (`product_region='gb'`); **seller** = TikTok shop id `7494793686240953435` (seller_name not in payload); **variant = NONE recoverable** (`variants_present=false`, `product_description=[]` — no variant/attribute breakdown from Kalodata); economics £11.86–18.33 (unit £11.88), launch 2026-12-05, local delivery, 59 sales, 2 creators. **Variant specs cannot be established from Kalodata** — they must come from the actual TikTok listing (via the dashboard Product Link) or the CJ sourcing confirmation.

## 19.4 TikTok "Get Product" API (item 4) — permissions first
`catalogue_source_rights` TIKTOK: `analyse_cleared=false, display_cleared=false, candidate_source_enabled=false, redistribute_raw=false, reuse_creative=false` (note: "Commercial ad library; redistribution rights to confirm"). **We hold NO TikTok API permissions.** The new Get Product `detail_url` capability therefore **cannot be integrated under existing permissions** — it would require establishing TikTok Shop Partner API access (new integration/approval), which is **out of scope** ("no new builds/subscriptions until permissions established"). Deferred; capability noted for a future permissions decision.

## 19.5 Nitro Cold Brew (item 5)
Existing `cj_sourcing_requests` `6df1bd54…` (Nitro Cold Brew US, dashboard id CJSPU958989970, `PENDING_EXTERNAL_CJ_SOURCING`) **remains under email monitoring; not duplicated.** Gmail connector is pending re-auth in this session — monitor on restoration (no duplicate enquiry created).

## 19.6 UNKNOWN saturation (item 6)
CQ.05 verified: `coalesce(hard_gates->>'saturation','WATCH')='PASS' AND coalesce(saturation_state->>'level','UNKNOWN') NOT IN ('VERY_HIGH','UNKNOWN')`. **UNKNOWN → CQ.05 FAILS** (unverified, not low competition). All 13 CQ remain mandatory. No change. (The GB dog-toy's saturation is UNKNOWN → CQ.05 would block until verified competition evidence exists.)

## 19.7 Provider-call accounting + live balance (item 7)
- **No untracked spend.** The Kalodata op path records spend in `discovery_credit_ledger` (my test: `RESERVE −1` + `SETTLE success`), **not** in `provider_call_budget.consumed_calls` — that counter is only a *binary per-market authorization switch* for the op path (`fn_discovery_refresh_quote.provider_authorized` checks a matching active KALODATA budget EXISTS). I **backfilled** the test budget `consumed_calls 0→1` for record accuracy and deactivated it.
- **Ledger is internally consistent:** GRANT +10, PURCHASE +5, REFUND +2, ADJUST −8, RESERVE −9, SETTLE 0 → **net 0**; 9 reserves = 7 settled + 2 refunded (every reserve accounted).
- **Live balances:** internal discovery-credit pool = **0** (`fn_discovery_credit_balance`); Kalodata *provider* balance ≈ **12.4** (stale, `kalodata_pilot_state` 2026-12-12). The internal pool now **fail-closes** further op-path paid calls (`INSUFFICIENT_CREDITS`) — consistent with "no further paid discovery." The low 6-week reserve count (9) indicates the AWD daily pilot does **not** draw from this founder-tenant pool.
- **Latent control note (no change made — no new builds):** the op path never increments `consumed_calls`, so a Kalodata op-path budget's `max_calls` is not consumption-enforced (only expiry + the internal-credit balance bound it). Overall spend still fail-closes on the credit balance. Recommend a future one-line hardening (increment `consumed_calls` on reserve) if per-budget call caps are wanted for the op path.

## 19.8 Singapore vs Australia (item 8) — support ≠ evidence
`discovery_provider_market_config` KALODATA: **SG `supported=true, enabled=true`** (with DE/ES/FR/GB/IT/MY/PH/US). So **SG has documented, enabled Kalodata API support — the gap is the absence of a verified SG evidence run** (the pilot covered GB/US/DE only), not a lack of capability. **AU is absent from the KALODATA config entirely → genuinely unsupported by Kalodata**, so an **alternative authorized AU demand source is required** for the AU premium market. (Corrects §18.5, which conflated SG with AU.)

## 19.9 Consumption + state
**This turn: $0, 0 paid provider calls** (reads + one budget UPDATE). Internal discovery credits 0; Kalodata provider ≈12.4; CJ 35 / PricesAPI 20 / $5 / 13 Lovable all intact; CJ live OFF; Shopify paused; GOLD 11/22; migrations 554–566, country/tenant isolation + PAL unchanged. **Remaining blockers:** (a) TikTok Product Link + variant specs need the founder dashboard (link) / the live listing (variants); (b) TikTok Get Product API needs new permissions; (c) internal discovery pool depleted (no more op-path paid calls until replenished); (d) CQ.01 identity still unbridged without an external listing + CJ confirmation, and CQ.05 needs verified (non-UNKNOWN) saturation. BE674 OPEN.

---

# BE674 §21 — Controlled commercial evidence recovery (2026-12-24; $0, 0 paid calls, 2 DB writes)
Non-chargeable across all 8 items. Writes: registered 2 candidates in `saved_products`. No new builds/migrations/engines; no duplicate enquiries/monitors/trackers; 13 requirements and 5 markets unchanged.

## 21.1 Items 1–3 — Candidate priority + existing-CJ-evidence exhaustion
**Lead = GB Old Man Ski Mask** (`56a6af36…`; the only product with a bound product-level supplier identity AND exact demand). **Second = GB squirrel dog-toy** (`ef9af4d4…`, seller LUMI TOY CLUB). Existing CJ records for the ski mask are **already substantial** (no new call needed to read them): supplier `cjdropshipping` pid `2609290358281623700` (`cjdropshipping.com/product/2609290358281623700.html`); **35 variants catalogued** (8 in the OLD_MAN_FACE family correspond to concept, with SKUs/vids/stock); **economics** for a sampled variant (price $1.83, 60 g, GB landed **$5.34** via CJPacket Ordinary 4–9 d; stock CJ 0 / factory 5299, factory-replenishable); **40 supplier images** (`SUPPLIER_PROVIDED_REFERENCE_ONLY`, advertising NOT cleared). Identity = `SAME_PRODUCT_IDENTITY` (MEDIUM, `CLOSE_COMPARABLE`), `variant_verified=false`, missing `exact_variant_unverified` / `no_shared_product_identifier` / `variant_image_vision_unavailable`.

## 21.2 Item 2 — Visual similarity is not authoritative
The engine already refuses to certify the exact variant on form/visual corroboration alone (that is exactly why it sits at SAME_PRODUCT_IDENTITY, not EXACT_VARIANT_VERIFIED). Honest position retained: resolving CQ.01 needs **authoritative supplier confirmation** (CJ sourcing review) or a **shared product identifier** — neither of which we can manufacture from the 40 reference images. Visual matching of the listing image to a CJ variant image is explicitly insufficient.

## 21.3 Item 4 — Monitoring registration (done, non-chargeable)
Registered **both candidates in `saved_products`** (founder tenant, GB) — neither was previously saved (no duplicate monitor). The daily sweep (`cron.job` 3, `fn_monitor_saved_products_sweep`, 03:17 UTC) now snapshots them from **existing** evidence (`fn_saved_product_evidence_snapshot` reads, does not fetch → no chargeable refresh) and the premium re-eval hook (mig_565) will re-score them each run.

## 21.4 Item 5 — Smallest bounded CJ request to resolve CQ.01 (PROPOSAL — not executed)
We already hold the CJ product + 35 variants + economics, so the only missing evidence is **which exact variant the external GB listing (TikTok Shop / FastMoss id `1729954180193949836`, LUMI/concept) sells, confirmed authoritatively**. The existing **PREPARED** request `7a2e7265` already frames this (the 8 OLD_MAN_FACE candidates + the exact-variant question) — resume it, do not duplicate.
- **Endpoint:** `POST https://developers.cjdropshipping.com/api2.0/v1/product/sourcing/create` with `{ productName, productImage:<non-Kalodata reference>, productUrl:<external listing URL>, acceptSimilar:0 }`.
- **Expected evidence:** CJ sourcing team's **authoritative supplier-product confirmation** (confirms/denies pid `2609290358281623700` as the true source) returning an **API-queryable `sourceId`**; this is supplier confirmation, not visual similarity. Enables `fn_record_supplier_identity_confirmation` for the confirmed product.
- **Cost / credits:** **$0, 0 CJ credits** (free sourcing, `paid_sourcing=false`); **consumes 1 of 4 remaining sourcing-quota slots**; asynchronous (`PENDING_EXTERNAL_CJ_SOURCING`).
- **Honest caveats / dependencies (why not auto-executed):** (a) CJ sourcing confirms the **product**; single-variant granularity depends on the listing depicting one variant — full exact-variant may still need founder identification of the depicted face against the 8 named candidates; (b) requires a **non-Kalodata** `productImage` (the Kalodata master image must not be redistributed to CJ) — the founder-recovered listing's own public image or a neutral reference; (c) the prepared request notes CJ's API rejects dashboard-format sourcing IDs, so the **reliable authoritative path is the founder submitting the external listing via the CJ merchant portal sourcing review** (CJ offered this 2026-11-29). Per the directive this is stated **before execution**; awaiting the image + go-ahead. No paid call is involved either way.

## 21.5 Item 6 — PricesAPI verification (PREPARED, gated on CQ.01)
Held until CQ.01 passes (as instructed). When the exact variant is confirmed, a **bounded PricesAPI run** would verify: exact-product **local GB price** (CQ.07), **competition/saturation** seller census (CQ.05, replacing UNKNOWN/SPARSE with observed), and **profitability inputs** (retail price vs the $5.34 landed cost → CQ.08 contribution). Scope: 1 exact-product lookup + bounded seller census in GB, within the 20-call / $5 ceiling and existing commercial-display permissions; to be specified precisely (endpoint, expected rows, cost) at that point. Not prepared for execution now.

## 21.6 Item 7 — Australian exact-product demand source (investigation)
AU has 0 exact-product demand and no TikTok Shop. Authorised, affordable, non-competitor options (excludes Kalodata/EchoTik/FastMoss):
- **Keepa API (amazon.com.au)** — best *automatable* option: per-ASIN sales-rank + rank-drop **velocity** (genuine per-product proxy, not category/search). ~**€49/mo** (no free tier). **Commercial customer-display licence NOT established** — must be confirmed in writing before any SaaS display. AU coverage probable (not officially confirmed).
- **eBay Product Research / Terapeak** — best *true* AU sold-unit data, **free** to sellers, AU confirmed; but the API form (Marketplace Insights) is **partner-approval-gated** (manual/human path otherwise).
- **Amazon PA-API/Creators API** — free but fragile (needs an active Associates account with ongoing sales; rank proxy, not units).
- Rejected: Jungle Scout (MSA bars redistribution/customer display), Helium 10/SellerAmp (no public ingestion API), Catch/MyDeal/Kogan (no per-product velocity API).
- **Honest bottom line:** no affordable authorised API returns absolute per-unit AU sales **with clear customer-display rights**. Pragmatic best = **Keepa** (rank-velocity), *conditional on* a subscription (~€49/mo — **out of scope under "no new subscriptions"**) and a written display-licence confirmation; eBay Terapeak as a free authoritative manual cross-check. Investigation only; nothing activated.

## 21.7 Item 8 — Controls + consumption
**This turn: $0, 0 paid provider calls; 2 DB writes** (saved_products registration). All 13 mandatory requirements, 5 markets, existing engineering (migrations 554–566), GOLD 11/22, Product Asset Lock, country/tenant isolation and source rights **unchanged**; CJ live OFF; Shopify paused; BE674.10 frontend intact; CJ 35 / PricesAPI 20 / $5 / 13 Lovable budgets intact; no duplicate enquiries (resumed 7a2e7265; Nitro/CX02 untouched). **Objective unchanged:** one genuine 13/13, then repeatable automation to 10 across US/GB/DE/AU/SG. **Genuine external dependencies:** (1) a non-Kalodata listing image + go-ahead to submit the ski-mask CJ sourcing review (free) for authoritative exact-variant confirmation → CQ.01; (2) then a bounded PricesAPI run for CQ.05/07/08; (3) AU demand needs an authorised source (Keepa) that requires a subscription currently out of scope.

---

# BE674 §20 — Identity bridge recovery + commercial validation (2026-12-24; $0, 0 paid calls, 1 DB write)
Non-chargeable work across all 4 priorities. One write: recorded the founder-recovered seller. No new builds/migrations/engines/enquiries/trackers.

## 20.1 Priority 1 — Exact-product verification
- **Dog-toy resumed** (GB, native TikTok id `1730022317524621403`, seller **LUMI TOY CLUB** = shop `7494793686240953435`). **Reconciled with Kalodata demand: 3× `COMMERCE_PRODUCT_NATIVE` signals (exact-product demand, latest 2026-12-23)** — CQ.02 holds. Recorded the founder-recovered seller identity (`extended.kalodata_seller_name='LUMI TOY CLUB'`, provenance `FOUNDER_RECOVERED_DASHBOARD_2026-12-24`). The dog-toy has **no cross-supplier binding yet** (`identity_tier=null`), so CQ.01 is unmet pending a CJ supplier match + variant verification.
- **Identity landscape (31 `commerce_cross_supplier_identity` rows):** **none is `EXACT_VARIANT_VERIFIED`; none has `variant_verified=true`.** 20 UNVERIFIED, 7 SUPPLIER_LED_RESEARCH_CANDIDATE (all **0 exact-demand signals**), 1 DIFFERENT_PRODUCT, and **1 bound `SAME_PRODUCT_IDENTITY`** = the **GB Old Man Ski Mask** (the only candidate with both a bound supplier identity AND exact demand, 1 signal). **No product anywhere carries a GTIN/UPC/EAN/barcode.** So a product possessing *authoritative manufacturer identifiers AND exact-product demand together does not exist in the catalogue* — the fallback the directive names is empty.
- **Ski-mask fallback examined:** CJ supplier product has **35 variants** (8 in the OLD_MAN_FACE family correspond to the concept); `variant_verified=false`, `confidence=MEDIUM`, match class `CLOSE_COMPARABLE`. Missing evidence: `variant_image_vision_unavailable`, `no_shared_product_identifier`, `exact_variant_unverified`. The product-level match is sound; the **exact design-variant honestly cannot be certified** without visual confirmation (which of 8 old-man faces the TikTok listing sells) — a genuine external/vision dependency, not a gap the engine should paper over.
- **Not duplicated:** Nitro Cold Brew (`6df1bd54…`) and CX02 left untouched.

## 20.2 Priority 1/4 — 13-requirement truth for the two leads (existing engine, reused)
`fn_be674_premium_qualify` v3, both GB, **3/13 each**: PASS `cq02_demand`, `cq04_country_isolated`, `cq12_commercial_rights`. **10 shared blockers:** cq01 identity, cq03 social-proof, cq05 saturation, cq06 supplier stock/shipping, cq07 local price, cq08 profit, cq09 compliance, cq10 active-monitoring, cq11 predictions, cq13 lifecycle. Dog-toy `early_opportunity_state=RESEARCH_PRIORITY`, competition UNKNOWN; ski-mask `DISCOVERED`, competition SPARSE_OBSERVED; both lifecycle INSUFFICIENT_EVIDENCE. **~7 of the 10 blockers require chargeable provider evidence** (CJ identity/stock/economics, PricesAPI price/saturation) **or accumulated history** (monitoring/predictions) — none satisfiable under "no paid calls." Engine verifies each independently and fail-closes correctly.

## 20.3 Priority 2 — Australia & Singapore (support ≠ evidence; exact-demand only)
- **Exact-product demand inventory by market** (`COMMERCE_PRODUCT_NATIVE`/`SALES_MOMENTUM`): GB 291, DE 287, US 250, **SG 20**, IT 18, FR/MY/PH/ES 10, **AU 0**.
- **Singapore: has 20 products with genuine exact-product demand** already stored, and Kalodata SG is `supported+enabled`. SG can satisfy CQ.02 now; the rest of the 13 need the same (chargeable) pipeline. **SG is viable for the 5-market target.**
- **Australia: 0 exact-product demand.** Kalodata has **no AU market** in config; TikTok Shop is **not an established AU market** (P3). PricesAPI/DataForSEO cover AU for *price/search-interest only* — which the directive forbids substituting for exact-product demand. **AU exact demand is a genuine external dependency** (a new authorised AU demand source — out of scope under "no new subscriptions"). PricesAPI trial to date exercised **GB+US only** (provider supports more markets, unexercised/chargeable).

## 20.4 Priority 3 — TikTok readiness (research only; nothing activated)
- Two API families: **Affiliate/Creator Marketplace API** and a **Product API** that exists only as (i) per-merchant OAuth Shop API and (ii) a **non-commercial Research API**. **The official APIs do NOT expose cross-seller market demand** and do not permit showing derived market analytics to SaaS end-users — the "third-party data gap" Kalodata/EchoTik/FastMoss fill via modelled estimates. **Conclusion: TikTok's official API is not a Kalodata replacement for discovery demand.**
- Eligibility: **registered business + verification (org admin)** required for production; app review >3 weeks (US/UK). Access **free** (approval-gated), rate-limited. Image URLs **expire (~1h)**, re-host permission unconfirmed; mandatory user-deletion flows. Coverage: US/UK/DE/SG live; **AU not established**.
- **Permission requirements prepared for post-CRO** (do NOT activate before clearance): (1) verified business on TikTok Developer/Partner platform; (2) a "Public service" app in Partner Center → app review (per-market); (3) select correct API family/OAuth scopes (e.g. `smb.creator_data.read`, Shop product/order scopes) — data is per-authorised-merchant, not market-wide; (4) **legal review of the Shop API commercial terms before any customer-facing analytics** (cross-seller display not covered; Research API non-commercial); (5) data-deletion flows + image expiry/re-host handling. Source rights register unchanged (TIKTOK all-false; Kalodata display/analyse cleared with attribution, raw-resale/creative-reuse prohibited).

## 20.5 Priority 4 — Commercial validation + repeatable process
- Reused the existing 13-requirement engine + autonomous monitoring (no new engine). **Repeatable automated process is live:** `cron.job` id 3 = `fn_monitor_saved_products_sweep(30, 10)`, daily **03:17 UTC**, `active=true`, carrying the premium re-eval hook (mig_565) that **auto-promotes any product reaching 13/13**. It covers the markets where demand exists (US/GB/DE/SG); AU has no products to process (0 demand).
- **First genuine 13/13 is not achievable under current constraints:** the binding blockers need an authorised bounded provider-evidence run (PricesAPI price+saturation; CJ identity+stock+economics) per candidate, plus exact-variant visual verification — all currently paused by "no paid calls." The two most-advanced candidates (ski-mask bound identity + demand; dog-toy exact demand + recovered seller) are the correct starting points once an evidence run is authorised.

## 20.6 Consumption + controls + genuine external dependencies
**This turn: $0, 0 paid provider calls; 1 DB write** (seller identity recording). CJ 35 / PricesAPI 20 / $5 / 13 Lovable intact; CJ live OFF; Shopify paused; GOLD 11/22; BE674.10 frontend intact; migrations 554–566, country/tenant isolation, Product Asset Lock and source rights all unchanged; no duplicate builds/engines/enquiries/trackers. **Escalated external dependencies (genuine):** (1) exact-variant verification (dog-toy + ski-mask) needs CJ supplier confirmation (CJ live OFF / paid) or founder visual confirmation; (2) the chargeable PricesAPI+CJ evidence pipeline to clear CQ.03/05/06/07/08/09 needs an authorised bounded spend; (3) AU exact-product demand has no authorised source; (4) TikTok API requires post-CRO verification + legal review and, even then, is not a market-demand source. BE674 OPEN.

---

# BE674 §22 — Ski-mask CJ sourcing review: prepared for founder portal submission (2026-12-24; $0, 0 slots consumed, 1 DB write)
Founder approved one free CJ sourcing review for the Old Man Ski Mask under existing request `7a2e7265`. Executed the authorised prep; **nothing submitted** (0 sourcing slots consumed); CQ.01 **not** marked passed.

## 22.1 Step 1 — Recovered external references (existing records only)
- **Native product id:** `1729954180193949836` (FastMoss/TikTok Shop platform id; `identity_basis=platform_id`), market GB, `source_family=product_native_commerce`, `provenance=PLATFORM_REPORTED`.
- **Genuine public listing URL: NOT in records** (`product_url=null`). **Non-restricted product image: NOT in records** (`image_url=null`; the only imagery is CJ supplier reference images + restricted FastMoss/Kalodata research imagery). No URL constructed/invented.
- **Variant information:** the **8 existing OLD_MAN_FACE CJ candidate variants** (SKUs/vids/stock) already in the request spec — reused, no new discovery.

## 22.2 Step 2 — Submission state verified
`7a2e7265` = `PREPARED_NOT_SUBMITTED` (untouched since 2026-11-30, `founder_authorization` was null). **Not previously submitted** — no duplicate.

## 22.3 API-pathway decision (step 6) → portal submission prepared
The CJ API pathway (`fn_cj_execute_dispatch`, gated by `fn_cj_execute_gate`) requires a `p_external_url` (we have none genuine) and runs through the **gated executor (CJ live switch OFF)**; `product/sourcing/create` also requires a **non-restricted `productImage`** (none in records). **Required evidence + permissions are NOT available**, so per the directive I **prepared the exact merchant-portal submission** instead of calling the API. No Kalodata/FastMoss restricted imagery and no visually-similar substitute used.

## 22.4 Prepared portal-submission package (stored in `7a2e7265.specification.portal_submission_package`)
- **Channel:** CJ merchant portal → Sourcing / Request Product (CJ offered 2026-11-29 to review a submitted external listing). `acceptSimilar=0`.
- **External product:** native id `1729954180193949836` (GB); concept "Novelty Old Man Face Ski Mask — Thermal Dralon Balaclava". **Image instruction:** attach the actual public listing's own image — not Kalodata/FastMoss restricted research imagery, not a visually-similar substitute.
- **Suspected CJ product:** pid `2609290358281623700` (`cjdropshipping.com/product/2609290358281623700.html`), SAME_PRODUCT_IDENTITY (MEDIUM), 8/35 OLD_MAN_FACE variants correspond.
- **Explicit confirmation requested (step 4):** (1) exact matching CJ **variant id (vid) + SKU** among the 8 candidates; (2) the **design/face** of that variant; (3) any **manufacturer identifier (GTIN/UPC/EAN/barcode) if CJ holds one** — "none available" acceptable, no fabrication; (4) current **stock** (CJ warehouse + factory); (5) **GB fulfilment** availability (method, cost, aging).
- **On confirmation:** record via `fn_record_supplier_identity_confirmation` (FOUNDER_VERIFIED_SUPPLIER_PORTAL). **CQ.01 stays UNVERIFIED until authoritative exact-variant confirmation is received.**
- `founder_authorization` recorded; status kept `PREPARED_NOT_SUBMITTED` (founder submits). 1 DB write (the request update).

## 22.5 Controls
**$0, 0 paid calls, 0 sourcing slots consumed** (slot is consumed only on the founder's submission). No PricesAPI (gated on CQ.01). 13 requirements, 5 markets, GOLD 11/22, PAL, isolation, source rights, migrations 554–566 unchanged; CJ live OFF; Shopify paused; BE674.10 intact; no duplicate enquiry (reused 7a2e7265). **Dependency:** founder submits the prepared listing via the CJ portal (with the listing's own image); on CJ's authoritative exact-variant reply I record the supplier confirmation and only then re-run the engine — if CQ.01 flips, the bounded PricesAPI verification (CQ.05/07/08) follows.

---

# BE674 §23 — Genuine UK ski-mask listing recovered + reconciled (2026-12-24; $0, 0 slots, 2 DB writes)
Founder/ChatGPT independently opened the genuine public listing `https://shop.tiktok.com/gb/pdp/1729954180193949836`. Reconciled, recorded, and refined the prepared CJ request. CQ.01 still **UNVERIFIED**.

## 23.1 Reconciliation — the recovered listing IS our product (strong cross-source match)
Recovered facts vs our stored FastMoss references for `56a6af36`: product id `1729954180193949836` ✓, seller **Alder & Latch** = stored `fastmoss_seller_name` ✓, shop id **7494805390457603212** = stored `fastmoss_seller_id` ✓, market GB ✓. Independent recovery matches stored data exactly → the listing is authentically this product. Recorded the genuine `product_url` + observations on the product (price £12.99, platform sales 1.7K, rating 4.3/110, variants **A, B, C + A+B+C 3-piece bundle**), classified `PUBLIC_LISTING_OBSERVATION`.

## 23.2 Variant structure clarified (narrows the mapping)
The real listing sells only **3 individual designs (A, B, C) + a 3-piece bundle (A+B+C)** — far narrower than the 8 OLD_MAN_FACE CJ singles. Updated request `7a2e7265` to ask CJ to map **each of A/B/C** to a specific CJ vid+SKU+design, and the **A+B+C bundle** to a CJ multipack (candidate: "Combo pack 3pcs" `CJMZ320782804DW` / vid `2609290358281624703`), plus manufacturer identifier (if held), stock, and GB fulfilment per confirmed variant. Reused the existing 8 candidate singles; no duplicate request (same `7a2e7265`).

## 23.3 Image-use permissions (verified separately)
`catalogue_source_rights` TIKTOK = all false (`analyse`/`display`/`candidate_source_enabled`). The seller's TikTok Shop listing images are therefore **NOT cleared** for us to download, cache or redistribute. Resolution: the CJ submission carries the **public listing URL only** — CJ reviews the live public listing itself; we transmit no imagery. No Kalodata/FastMoss imagery, no visually-similar substitute. Product Asset Lock + source rights unchanged.

## 23.4 Commercial evidence permissions (verified separately)
The observed £12.99 / 1.7K sales / 4.3★ (110 reviews) are **public-listing observations**: not provider-authoritative and (TikTok rights all-false) **not cleared for customer-facing display**. They are retained as internal reconciliation evidence only and **cannot be used to pass CQ.03 (social proof) or CQ.07 (local price)** — those still require authoritative provider evidence (PricesAPI, gated on CQ.01). No CQ was flipped.

## 23.5 State
**$0, 0 paid calls, 0 sourcing slots consumed, 2 DB writes** (product + request `7a2e7265`). Request remains `PREPARED_NOT_SUBMITTED` with the genuine URL + A/B/C/bundle mapping questions, ready for founder portal submission. CQ.01 **UNVERIFIED** until CJ returns authoritative exact-variant mapping. No PricesAPI (gated on CQ.01). 13 requirements, 5 markets, GOLD 11/22, PAL, isolation, migrations 554–566, BE674.10 unchanged; CJ live OFF; Shopify paused; budgets intact; no duplicate enquiry. BE674 OPEN.

---

# BE674 §24 — CJ sourcing ticket submitted + recorded (2026-12-24)
Founder submitted the ski-mask variant-mapping enquiry via the CJ merchant portal. Recorded against the **existing** request `7a2e7265` (no new/duplicate request or ticket):
- **CJ ticket:** `T202612241211272061`; **submitted** 2026-12-24 12:11; **status: Awaiting CJ Reply**; exported ticket verifies successful submission.
- **Enquiry:** exact mapping of listing variants **A, B, C and the A+B+C 3-piece bundle** → CJ vid/SKU/design + manufacturer identifier (if held) + stock + GB fulfilment, against supplier PID `2609290358281623700` (public listing `shop.tiktok.com/gb/pdp/1729954180193949836`).
- Request `status = SUBMITTED_AWAITING_CJ_REPLY`; ticket stored in `specification.cj_ticket`.
- **CQ.01 remains UNVERIFIED** — flips only on CJ's authoritative exact-variant confirmation, recorded then via `fn_record_supplier_identity_confirmation`. No duplicate tickets to be submitted.
- Budgets/gates intact: $0, no paid calls, no PricesAPI (gated on CQ.01), CJ live OFF, Shopify paused, GOLD 11/22, 13 requirements + PAL + isolation unchanged. **Next:** on CJ's reply, record the confirmed mapping, re-run the engine; if CQ.01 passes, the bounded PricesAPI verification (CQ.05/07/08) follows. BE674 OPEN.

---

# BE674 §25 — Parallel candidate preparation (2026-12-24; $0, 0 paid calls, 0 writes — all reads)
Independent prep while CJ ticket `T202612241211272061` and CRO registration are pending. Ski-mask ticket left pending; no duplicate enquiries.

## 25.1 Item 1 — GB squirrel dog-toy (existing CJ/supplier records exhausted)
Existing supplier records **exhausted and empty**: **0** `commerce_cross_supplier_identity` rows for the dog-toy, **0** `cj_sourcing_requests` for the dog/squirrel/plush/pet-toy concept — no supplier binding exists. The dog-toy has exact demand (3× `COMMERCE_PRODUCT_NATIVE`) + recovered seller (LUMI TOY CLUB) but **no verified public listing URL yet** (`product_url=null`). **13-req: 3/13** (cq02 demand, cq04 isolation, cq12 rights), `early_opportunity_state=RESEARCH_PRIORITY`, saturation UNKNOWN. No new CJ call proposed (the ski-mask ticket holds priority to avoid parallel external load); next step is listing verification via the §25.4 method, then its own sourcing enquiry.

## 25.2 Item 2 — Singapore 20 exact-demand products (evaluated across 13 requirements)
**All 20 score 3/13**, all `early_opportunity_state=DISCOVERED` (below both GB leads), all saturation UNKNOWN. The **generic** ones are weak dropshipping categories — apparel/pre-order/influencer-exclusive drops (Fu Embroidery Shorts, several jewellery "exclusive" drops, halter/mesh tops, bias midi skirt, a lip serum, a vlogging camera, a sports item); the rest are **branded** and excluded (Sony WH-1000XM6, Samsung Z Fold 8, Lenovo IdeaPad, One Piece TCG ×2, 916 Gold/MoneyMax, Aurawell, ROSYFOXY). **None has a verified listing reference, clear variant spec, or any evidence beyond demand** — so SG offers demand breadth but no evidence-rich, commercially-clean lead.

## 25.3 Item 3 — Candidate closest to full qualification (by evidence, not sales)
1. **GB Old Man Ski Mask — closest.** Only product with a bound product-level supplier identity (`SAME_PRODUCT_IDENTITY`) **and** exact demand, now with a **verified genuine listing** + **A/B/C + bundle variant spec** + an **active CJ ticket** resolving CQ.01. Most of the 13 have evidence in-flight (CQ.01 pending CJ; CQ.03/05/07 have observed/pending inputs; economics $5.34 landed on file).
2. **GB dog-toy** — exact demand + seller, but no listing/supplier binding.
3. **SG cohort** — demand only, DISCOVERED.
All three read 3/13 on the engine *today* (correctly — unverified evidence never passes), but the ski mask has by far the most evidence assembled and the only live identity-resolution path. **Closest ≠ highest sales** (the SG branded electronics have the highest sales but are excluded/branded and evidence-thin).

## 25.4 Item 4 — Scalable identity-resolution pathway (investigated; reuses existing engine)
Method proven on the ski mask: **native TikTok product id + market → canonical public PDP URL `shop.tiktok.com/{region}/pdp/{native_id}` → independent verification → listing variants → CJ sourcing → `fn_record_supplier_identity_confirmation`** (feeding the existing `commerce_cross_supplier_identity` engine + `cj_sourcing_requests` architecture + `saved_products` monitoring — **no new engine**). Scalability + authorisation boundary:
- **Deriving the URL** from the native id is deterministic string construction → scales to every demand product carrying a native id; not data ingestion.
- **Authorised manual/human verification** of the public listing (as ChatGPT/founder did for the ski mask) is the bridge step → fine.
- **Automated fetching/scraping** of TikTok PDPs would require TikTok source rights (register = all-false) → **NOT authorised** until the post-CRO TikTok permissions (§20.4) are in place.
- So the pathway is **scalable in URL-derivation, gated at automated retrieval**; manual authorised verification carries it until TikTok API access exists. Applied to the dog-toy: **derived candidate URL `shop.tiktok.com/gb/pdp/1730022317524621403` — UNVERIFIED** (not asserted genuine until independently verified the same way as the ski mask; no URL invented, this is the deterministic canonical address only).

## 25.5 Item 5 — Australia demand source (continued; no new research, no subscription)
Prior finding (§20.4/§21.6) stands and is not repeated: no affordable authorised API returns absolute per-unit AU sales with customer-display rights. The only **no-subscription** exact-demand path is **eBay Product Research / Terapeak** (free, authorised, AU sold-unit data) — but it is **manual** and, critically, **we have 0 AU candidate products** (0 AU exact-demand in the catalogue). So AU is doubly blocked: no AU demand product exists *and* no automated authorised AU demand source within budget. No AU spend/subscription incurred.

## 25.6 Item 6 + controls
Ski-mask ticket `T202612241211272061` left **pending (Awaiting CJ Reply)**; no duplicate enquiry sent. **This turn: $0, 0 paid calls, 0 PricesAPI, 0 writes (reads only), no subscriptions/new builds.** 13 requirements, 5 markets, GOLD 11/22, PAL, isolation, migrations 554–566, BE674.10 unchanged; CJ live OFF; Shopify paused; budgets intact. **Genuine remaining blockers:** (ski mask) CJ authoritative exact-variant reply → then PricesAPI CQ.05/07/08 + supplier/monitoring/prediction data for CQ.06/09/10/11/13; (dog-toy) listing verification + its own CJ sourcing for CQ.01; (SG) no evidence-rich lead — each needs listing verification + CJ + PricesAPI; (AU) no demand product and no in-budget automated authorised demand source. BE674 OPEN.
