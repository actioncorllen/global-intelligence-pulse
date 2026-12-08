# BE389 — Official CJ Freight Contract: Finalization & Single Live Verification

**Status:** Freight-verification objective COMPLETE. BE389 remains **OPEN** (founder review). AWD.01 pinned.
**Date:** 2026-12-08 · Repo `global-intelligence-pulse` · Supabase prod `nxaunmyihhjixxxljcqt` · Branch `claude/sharp-archimedes-n0l0tl`
**Scope:** Replace the unrestricted caller-supplied freight payload with a **validated, server-constructed** request on the official CJ contract; run **one** live `freightCalculate`; persist via the unified supplier-economics architecture; compute landed cost where inputs exist; restore controls.

---

## 1. Official contract implemented (founder-provided, Section 1.1)

`POST /api2.0/v1/logistic/freightCalculate`
Body: `{"startCountryCode":<origin>,"endCountryCode":<market>,"products":[{"quantity":N,"vid":"…"}]}`
Official point cost: **10 points / request** (CJ points reference). `freightCalculateTip` (a different schema) is **not** used.

Countries are **not hardcoded** — they are derived/validated per request (below).

## 2. Server-constructed, fail-closed dispatch (no duplicate engine)

**`mig_421_be389_freight_server_constructed_dispatch.sql`** extends the existing single chokepoint `fn_cj_execute_dispatch` (SECURITY DEFINER, founder-only, JWT-subject guard, single-use nonce, edge gateway). For `freight.calculate` it now **ignores any caller-supplied geography/products** and constructs the request itself:

| Field | Source (server-side) |
|---|---|
| `endCountryCode` | the authorized research market `p_market`, validated `^[A-Z]{2}$` |
| `startCountryCode` (**origin**) | **derived from verified supplier warehouse evidence** — the bound product's stored `commerce_supplier_products.shipping_country_codes` (genuine CJ listV2 field). Domestic line present (code == market, e.g. `US`) → origin = market; else verified cross-border line `CN_<market>` → origin = `CN`; else **FAIL CLOSED** (no China assumption) |
| `products` | exactly one line = the **nonce-bound** `vid` + a validated positive-integer `quantity` (1–1000) |
| vid ownership | the vid **must** belong to that supplier product's stored `variant_catalog`, else fail closed |

**`cj-execute` edge v7** (function version 10) changes the freight handler from a pass-through to a **strict whitelist**: it forwards **only** `{startCountryCode, endCountryCode, products}` (each validated; `products` length exactly 1; each `vid` non-empty; `quantity` integer 1–1000) and additionally enforces that every product `vid` equals the nonce-bound vid (product-substitution defense in depth). Nested/extra keys are dropped. Unknown fees remain UNKNOWN; shipping estimate ≠ guaranteed delivery.

The master switch (`cj_live_calls_enabled`), founder-only gate, emergency stop, provider budget and audit (`fn_cj_execute_gate`, mig_408) are unchanged and still run before any CJ HTTP call.

## 3. Non-chargeable regression (switch OFF) — all PASS, $0

| # | Manipulation attempted | Result | Side effects |
|---|---|---|---|
| R1 | quantity `"abc"` (non-integer) | RAISED `cj_freight_bad_quantity` | none |
| R2 | quantity `0` (out of range) | RAISED `cj_freight_bad_quantity_range` | none |
| R3 | vid not in any catalogue | RAISED `cj_freight_no_verified_supplier_product_for_vid` | none |
| R4 | destination `JP` (no verified line; China **not** assumed) | RAISED `cj_freight_no_verified_shipping_line_to_destination` | none |
| R5 | market `USA` (malformed) | RAISED `cj_freight_bad_destination_market` | none |
| R6 | empty vid | RAISED `cj_freight_vid_required` | none |
| R7 | non-founder uid | RAISED `cj_dispatch_founder_only` | none |

Nonce rows **116→116** and audit rows **24→24** across R1–R7 → **no nonce minted, no edge call, no CJ call** on any manipulation path.

**R8 — switch-OFF end-to-end** (valid params): dispatcher server-constructed the request, minted a nonce and posted to the edge; the edge gate **refused** with `cj_live_calls_disabled`, `points_consumed=0`. Confirms the master switch is the final barrier; $0.

## 4. The single live verification (US → US)

Reused the BE388 macro-lens supplier-catalogue product (no re-discovery):
PID `2053309935553925122` · VID `2053309935667171329` · SKU `CJSY287601001AZ` · $7.00 · 150 g.
**Verified origin evidence:** stored `shipping_country_codes = ["CN_US","US"]` → the standalone `"US"` line is a genuine US-domestic dispatch route → `startCountryCode="US"` (evidence-derived, **not** assumed).

- Bounded control: CJ/US budget `max_calls=1` (so at most one chargeable call could ever succeed), master switch ON for the window only.
- **Server-constructed request (echoed by the edge):** `{"startCountryCode":"US","endCountryCode":"US","products":[{"vid":"2053309935667171329","quantity":1}]}`
- **CJ result:** code 200 Success. Two US-domestic options:
  - **USPS US to US** — `logisticPrice 0`, `totalPostageFee 0`, `taxesFee 0`, `clearanceOperationFee 0`, aging **3–7** days
  - **FedEx US to US** — same ($0, 3–7 days)
- Audit: one `freight.calculate` row, `allowed=true`, market US. Budget `consumed 1/1` (exhausted → a second freight would be refused `budget_exceeded`).
- **Closeout:** master switch **OFF**, CJ budget **deactivated** (0 active), emergency-stop false.

This independently re-verifies the BE388 observation (US warehouse, $0 US shipping, 3–7 days) through the **official** `freightCalculate` endpoint, and corroborates the US origin (US→US returned valid domestic logistics).

## 5. Metering reconciliation (honest)

This GENERAL-tier account's `setting.get` exposes **per-endpoint request quotas** (`quotaType 0`, `quotaLimit 1000`, `requestedNum`) and **no `pointsInfo` balance block**. `requestedNum` read `0/1000` for `/logistic/freightCalculate` both before and after the call — and `0/1000` for `listV2`/`setting.get` despite many calls today — so that counter is a **static entitlement display, not a live meter** on this account. The authoritative internal consumption record is therefore `cj_execution_audit`: **exactly one** chargeable `freight.calculate` request this window.

- CJ cash: **$0** (freightCalculate is an API endpoint within the account's quota entitlement; the CJ wallet is untouched — this endpoint does not debit the wallet).
- Lovable: **$0**. No new Kalodata / DataForSEO / Bright Data. No ordering / image-search / upgrades.
- Published point cost (CJ docs): 10 points/request; the account surfaces no live points balance to confirm the draw independently, so consumption is evidenced by the internal audit (1 chargeable request), not by a provider points delta.
- Chargeable-request count this trial day: 8 prior (positive-trial) + **1 freight** = 9 (≤ 15 cumulative cap).

## 6. Persistence (unified supplier-economics architecture) + landed cost

Freight evidence written into `commerce_supplier_products.supplier_enrichment` for the macro lens, in the exact shape `fn_resolve_supplier_economics` consumes (existing keys preserved):

- `freight.US.representative` = `{shipping_cost "0", logistic "USPS US to US", est_min_days 3, est_max_days 7, destination US, origin US, sampled_vid, method freightCalculate, source "CJ official", observed_at}` + `logistics_options[USPS,FedEx]` + `landed_cost_us` + `request` echo + estimate disclaimer + provenance (net_request_id 298).
- `variant_evidence.by_vid.2053309935667171329.shipping.US` = `{available true, shipping_cost_usd 0, logistic, 3–7 days, origin US, basis SKU_EXACT_FREIGHT, observed_at}`.

Associated with **supplier variant** (vid), **origin** (US), **destination** (US), **timestamp** (2026-12-08). Verified through the unified engine `fn_supplier_economics`:
- with live freight: `landed_cost_original = 7`, `shipping_known = true`, `landed_basis = RESEARCH_FREIGHT_ESTIMATE`, `margin = null`.
- without freight: `state = UNKNOWN` (*"shipping unknown → never assume 0"*).

**US landed cost = $7.00** (supplier product cost $7.00 + CJ US-domestic shipping $0.00). **Excludes and leaves UNKNOWN:** import duties, VAT/sales tax, customs clearance, payment processing, advertising/CAC, returns, platform fees. CJ returned `taxesFee 0` / `clearanceOperationFee 0` for US domestic specifically — recorded as known-zero for that estimate only; all other fees remain UNKNOWN (never zero).

## 7. Seven evidence states — kept strictly separate

1. **Supplier catalogue product verified** — ✅ macro lens (BE388), live CJ.
2. **Exact product identity verified** — supplier catalogue product; identity is the product's own candidate record (no fabricated exact-tenant binding created).
3. **Factory inventory** — distinct; not asserted here.
4. **CJ warehouse inventory** — distinct; `shipping_country_codes` shows a US line but a live per-vid stock count was not re-probed this turn (reuse constraint).
5. **Destination shipping + delivery** — ✅ **this turn**: US→US, $0 via USPS/FedEx, 3–7 days (estimate, not guaranteed delivery).
6. **Independent market demand** — ❌ NOT asserted (no demand evidence produced this turn).
7. **Landed cost + net profitability** — landed cost known ($7.00 to US); **net profitability UNKNOWN** (no selling price, no ad/CAC, no demand).

## 8. Signed-in customer journey (founder/founding-member)

**Problem-to-Product (P2P) — independent of Save:**
1. Sign in → **Product Discovery** → open any research candidate's detail (Product Card).
2. **Problem Clusters** panel → **Link to problem cluster** → choose/create a cluster (`fn_problem_cluster_ensure` / `fn_problem_cluster_link_product`). Linking accepts any `commerce_products` research candidate — **no Save required**.
3. **Promote** a cluster to a tracked problem (`fn_problem_cluster_promote`); read via `fn_problem_clusters_read`. All RPCs are `auth.uid()`-tenant-scoped.

**Monitoring — after Save:**
1. On the Product Card → **Save** (adds to `saved_product`).
2. **Saved / Monitoring** → the saved item is monitored via `fn_monitor_saved_products` (operates on `saved_product`; this is the only Save-dependent step).

## 9. Honest distinction (founder acceptance)

**A successful supplier-first freight verification is NOT a fully validated market opportunity.** This turn proves, for the macro lens: the supplier product is real, the US dispatch origin is evidence-derived, and US-domestic shipping is $0 / 3–7 days via the official freight endpoint, giving a $7.00 US landed cost. It does **not** establish independent market demand, competition, a selling price, advertising cost, or net profitability — all of which remain required (and UNKNOWN) before any commercial opportunity claim.

## 10. Controls at closeout

| Control | State |
|---|---|
| `cj_live_calls_enabled` | **OFF** |
| Active CJ budgets | **0** (BE389-FREIGHT-US-SINGLE deactivated, consumed 1/1) |
| Emergency stop | false (normal) |
| Chargeable CJ requests this turn | 1 (freight) |
| CJ cash / Lovable / other providers | $0 / $0 / none |

## 11. Artifacts

- `supabase/migrations/mig_421_be389_freight_server_constructed_dispatch.sql` (applied)
- `supabase/functions/cj-execute/index.ts` v7 (deployed, function version 10)
- `commerce_supplier_products.supplier_enrichment` (macro lens) — freight + per-vid shipping evidence persisted
- Audit: `cj_execution_audit` one `freight.calculate` authorized row (2026-12-08)
