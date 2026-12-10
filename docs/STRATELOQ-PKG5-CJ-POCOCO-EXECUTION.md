# Strateloq — Package 5 Authorized CJ Run: POCOCO Galaxy Projector Exact-Variant Acceptance

**Date:** 2026-12-10
**Assignment:** Audit Correction Package 5 §10 — the ONE consolidated CJ authorization request.
**Founder authorization (2026-12-10, AskUserQuestion):** *"Authorize — POCOCO Galaxy Projector."* Run the bounded CJ research targeting the specific POCOCO Galaxy Projector from the discovery set; ≤4 CJ calls, ≤100 CJ provider points, $0 cash, CJ research-estimate rights; result recorded honestly.
**Branch:** `claude/sharp-archimedes-n0l0tl`. **Prod:** `nxaunmyihhjixxxljcqt`.

---

## 1. Outcome (headline)

**The independently-discovered market product (POCOCO Galaxy Projector) has NO exact CJ supplier-product + variant match.** The strict identity engine returned **CLOSE_COMPARABLE at the concept level, identity UNVERIFIED, NOT bound, NOT exact** — because there is **no shared authoritative product identifier** between the market side (POCOCO: brand name + a Google product id only) and any CJ generic (CJ pid/SKU + CJ-internal pseudo-barcode).

This is the honest, expected outcome the founder's option flagged ("semi-branded, so a generic CJ exact match is less likely"). **GPD.16 and GPD.19 remain OPEN. GOLD remains 11/22.** No GOLD criterion was flipped.

The run did produce genuine, reusable value: a live end-to-end discover→source→price pipeline demonstration on a real US market winner, and a genuine **CLOSE_COMPARABLE US galaxy-projector sourcing option** with a real landed-cost research estimate.

## 2. Target (market-discovered, unchanged)

`commerce_products` `20d03417-04c5-4169-8d98-63af0a794ea2` — **"POCOCO Galaxy Projector"**, observed $99.99 USD, US, source `dataforseo_merchant`/google_shopping. Native identity = **google_product_id `4221539235984653122` only** — no GTIN/UPC/EAN/MPN, no product_url. Seller `pococo.com` (a **brand**).

## 3. Controls (engaged, then disengaged)

- Opened ONE `provider_call_budget`: `af1c5159-4f8e-4aff-a594-b63b94e49a39`, provider CJ, user founder, market US, `max_calls=4`, 1h expiry, approval_key `PKG5-POCOCO-20d03417-2026-12-10`.
- Engaged master switch `discovery_orchestration_control.cj_live_calls_enabled=true` (founder), emergency_stop left false.
- Every call passed the fail-closed chain: `fn_cj_execute_dispatch` (founder-only, full-payload-bound nonce) → `cj-execute` edge → `fn_cj_consume_invoke_nonce` → `fn_cj_execute_gate` (switch + emergency-stop + founder + atomic budget consume + audit).
- **Teardown:** switch set back to **false**; budget **deactivated** (4/4 consumed); emergency_stop untouched; **0 active budgets** remain.

## 4. The 4 CJ calls (all authorized, all within bounds)

| # | Method | net_request_id | CJ `pointsInfo.usedToday` | CJ points this call |
|---|--------|---------------|---------------------------|---------------------|
| 1 | `product.list` (listV2, keyWord "galaxy projector", US, size 20) | 301 | 50 | **50** |
| 2 | `product.query` (pid 1628625788713054208) | 302 | 60 | **10** |
| 3 | `stock.query_by_vid` (vid 1628625788834689024) | 303 | 70 | **10** |
| 4 | `freight.calculate` (CN→US, qty 1, vid 1628625788834689024) | 304 | 80 | **10** |

**Total: 4 of ≤4 calls; 80 of ≤100 CJ provider points; $0 cash.** Internal audit = 1 unit/chargeable call (4 rows, all `allowed=true`/`authorized`); `provider_call_ledger` = 4 `budget_consume` rows (US), 1:1 with calls — no stage-double-charge.

## 5. Candidate selection (Call 1)

93 "galaxy projector" results (5 pages); page 1 (20 items) retrieved. Only **three** were POCOCO's product class (galaxy/starry décor projectors); the rest were video/home-theatre projectors and screens (unrelated). Selected the strongest analogue:

- **CJ pid `1628625788713054208`, SKU `CJTY1690998`** — "Night Light Galaxy Projector Starry Sky Projector 360 Rotate Planetarium Lamp…", supplier cost $16.25–22.22, **listedNum 7072** (by far the most-listed → strongest commercial proof), multi-mode/planetarium — the closest conceptual analogue to POCOCO.
- Alternative observed in the same search: CJ pid `1477820492730732544` (CJSN1392391, listedNum 1417).

Persisted to the canonical catalogue via `ingest_cj_supplier_products` (not a parallel path).

## 6. Product detail (Call 2) + identity verdict

- 7 variants, dimensioned by **Color × edition, all USB-powered** (no region-plug concern — US-compatible). Supplier cost $16.25–22.22. CJ `suggestSellPrice` $90.35–143.67 — **a CJ-suggested retail, explicitly NOT treated as a market price.**
- Each variant carries a `barcode`, but these are **CJ-internal "1600…"-series pseudo-barcodes** (CJ-assigned), **NOT** manufacturer GTIN/UPC/EAN — they identify the item only within CJ and cannot bridge to POCOCO.

**Strict identity engine (both paths run; persist=false — no binding written):**
- `fn_resolve_supplier_identity` (pure): `UNRELATED` / confidence `NONE` (token_overlap 0.333; 2 non-generic shared tokens "galaxy"/"projector" but below threshold with stored category tokens).
- `fn_resolve_cross_supplier_identity` (canonical stored-evidence orchestrator): `bound:false`, `identity_tier:UNVERIFIED`, `variant_verified:false`, `exact_variant_evidence:{exact:false, reasons:["no_authoritative_product_identity"]}`, concept-level `market_supplier_match_class:CLOSE_COMPARABLE`, missing_evidence includes `no_shared_product_identifier`. The engine **correctly refused to bind.**

Post-run integrity check: POCOCO `20d03417` still `candidate`/`platform_id`/TENANT_PRIVATE; 0 bound variants; 0 binding rows for the CJ candidate; supplier tier `null`. **No spurious binding.**

## 7. Supplier economics (Calls 3–4) — research estimate, clearly labelled

- **Stock (Call 3):** vid 1628625788834689024 → **cjInventoryNum 0** (no US/CJ-ready stock), **factoryInventoryNum 10,791** in the **China Warehouse (CN)**. Fulfilment is **China→US**; no immediately-available US-local inventory. This evidence-derived the shipping origin (`shipping_country_codes` set to `CN_US` from the China-warehouse evidence — not asserted).
- **Freight (Call 4):** server-constructed CN→US, qty 1 (~547 g) → 21 options. Cheapest **CJPacket SP Sensitive $13.13 (7–13 d)**; mid CJPacket Sensitive $14.78 (4–9 d); fast YunExpress $16.07 (4–7 d).
- **Landed-cost RESEARCH ESTIMATE (base White USB variant, 1 unit):** $16.25 cost + ~$13.13–16.07 freight ≈ **$29.38–32.32, mid ~$31.03/unit.** A **research estimate, NOT a transactional quote** (CJ terms 2026-11-22).
- Canonical `fn_resolve_supplier_economics` correctly returned `unauthorized/present:false` (tenant-auth + verified-binding gated) — it does **not** fabricate a landed cost without a verified binding.

**Profitability = UNKNOWN / unverified.** No product-specific US demand for this generic SKU (category-level only); it is a CLOSE_COMPARABLE generic, NOT the branded POCOCO; CJ suggested retail is not a market price; generic US galaxy-projector retail is typically ~$20–50, so POCOCO's $99.99 reflects a brand premium that does not transfer. **No HIGH_POTENTIAL claim.**

## 8. Metering + regression (post-run)

- Reconciliation: switch off; 0 active budgets; run budget 4/4 consumed & inactive; 4 audit rows authorized; 4 ledger `budget_consume` rows (1:1, no double-charge).
- Selftests: `fn_metering_integrity_selftest` **7/7**; `fn_cross_supplier_identity_selftest` **13/13**; `fn_exact_variant_verification_selftest` **11/11**; `fn_be256_ingest_failclosed_selftest` **7/7**. No regressions.

## 9. Rights

CJ research-estimate rights only: freight recorded as a **research estimate, not a transactional quote**; **no CJ images displayed/retained** (image search is not an allowed method and none was used). BrightData/DataForSEO display flags unchanged; no enquiries repeated; no commercial-rights flag changed.

## 10. What this means (for Package 6)

- The exact-match gap (GPD.16/19) **cannot** be closed for a branded market product (POCOCO) against CJ generics by identity logic alone — there is no shared authoritative identifier, and the engine correctly fails closed. Closing it would require either (a) a market product that itself carries a GTIN/UPC/EAN/MPN, or (b) a supplier who shares an authoritative identifier with the discovered listing.
- The run nevertheless yields a concrete, reusable **CLOSE_COMPARABLE US galaxy-projector sourcing option** (CJ `1628625788713054208`) with genuine stock + landed-cost research evidence (~$31/unit landed, China-origin, no US-local stock), recorded on the canonical catalogue and clearly labelled as unverified-identity. This is evidence input for Package 6 pricing/sourcing decisions — not a basis to flip any GOLD criterion.
- **GOLD 11/22; BE389 OPEN; AWD.01 pinned.** Stop before Package 6.
