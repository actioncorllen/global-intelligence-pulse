# Supplier-Led Commercial Candidate Qualification

**Date:** 2026-12-25 · **Scope:** PricesAPI integration assignment closed; pivoted to supplier-led qualification from existing authorized CJ catalogue records. **0 credits consumed this turn** (pure analysis over existing data); balance **2,423**; chargeable budgets inactive (only the no-spend `ZEROCREDIT_READS` authorization active). No new providers, no PricesAPI subscription, no CJ transactional freight, no duplicate enquiries; CJ ticket **T202612241211272061 preserved**. Strict exact-product/exact-variant matching preserved — no comparable substitution, no cross-market evidence transfer. GOLD remains **11/22**; the 13 premium requirements preserved.

## §1 CJ catalogue inventory (existing authorized records)
`commerce_supplier_products`: **1,337 CJdropshipping products**, all carrying authoritative supplier identifiers — `source_product_id` (CJ SPU) + `sku` (variant SKU) on 1,337/1,337; `supplier_cost` on 1,069; `weight_grams` on 1,055; plus `raw` holding SPU/`productSku`/`variant_count`/`variantInventories`/verified-inventory/warehouse/`shippingCountryCodes`/CE-cert/delivery-cycle. **No manufacturer GTIN/UPC/EAN field exists** (CJ generics are white-label; identifiers are CJ-internal SPU/SKU only).

## §2–3 Supplier-led candidates + engine behaviour
The identity/supplier engines **work on supplier-led inputs**: `commerce_cross_supplier_identity` holds **3 bound SAME_PRODUCT_IDENTITY** + 7 SUPPLIER_LED_RESEARCH_CANDIDATE; `commerce_concrete_supplier_resolution` holds **11 CONCRETE_RESOLVED**. Scored against the 13 requirements (tenant-scoped, strict matching):

| Candidate | Mkt | Identity tier | Supplier | Passed | Note |
|---|---|---|---|---|---|
| **Novelty Ski Mask `56a6af36`** (founder) | GB | **SAME_PRODUCT_IDENTITY** (bound) | CJ matched, landed cost computed | **4/13** | demand+monitoring+country+rights; strongest viable |
| Beleuchtete Krippen `5bc29d0a` (founder) | DE | — | CONCRETE_RESOLVED | 4/13 | demand+rights; no bound identity |
| Shark PowerPro IZ383H `50e1b04e` (founder) | US | — | CONCRETE_RESOLVED | 4/13 | **brand/IP-held-out** — not a viable CJ dropship |
| EcoFlow Delta 4 `44643cdb` (founder) | US | — | CONCRETE_RESOLVED | 3/13 | **brand/IP-held-out** |
| Leather Patch `2f6f6101` | GB | SAME_PRODUCT_IDENTITY (bound) | CJ supplier **bound** | 1/13 | strong identity+supplier but **no demand** (cq02 fail) |
| Phone Camera Clip `4f6ea36a` | US | SAME_PRODUCT_IDENTITY (bound) | CJ supplier **bound** | 1/13 | strong identity+supplier but **no demand** |

**No candidate exceeds 4/13.** `variant_verified = false` for **all** rows — cq01 (exact identity) is unmet everywhere.

## §4 Does supplier-led starting resolve the Kalodata cross-provider matching difficulty? — PARTIALLY
Starting from an authoritative CJ supplier identity genuinely advances matching beyond the Kalodata-only ceiling:
- It yields **SAME_PRODUCT_IDENTITY** (product_form_match + concept_corroborated) where Kalodata-native products had a **null identity tier**.
- It attaches real supplier economics: for the ski mask, CJ product `2609290358281623700` ("Realistic Winter Ski Face Mask", SKU CJMZ320782833GT), unit **$1.83**, weight 60 g, **GB landed $5.34** ($3.51 CJPacket freight, 4–9 days) — from a prior authorized `CJ_FREIGHT_CALCULATE` (not re-run here).
- **But it does NOT reach EXACT_VARIANT_VERIFIED.** The ski mask's `missing_evidence` is `[no_shared_product_identifier, exact_variant_unverified, variant_image_vision_unavailable]`. CJ generics lack a GTIN too, so there is **no shared identifier on either side**, and the only remaining verification path (variant-image vision) is unavailable. 8 of 35 CJ variants correspond, but the exact variant is unconfirmed.
- The supplier variant is also **OUT_OF_STOCK** (CN factory-only, 0 CJ warehouse, 5,299 factory-replenishable) → cq06 fails on stock.

**Conclusion:** supplier-led discovery resolves *supplier identity + concept-level product identity + landed-cost economics* — a real improvement — but the **exact-variant ceiling persists** for TikTok-native generics because neither the Kalodata nor the CJ side exposes a universal shared identifier.

## §5 Strict matching preserved
All assessments used each product's own country + tenant; no comparable product was substituted for an exact requirement, and no evidence was transferred between markets. SAME_PRODUCT_IDENTITY is reported as such (not as exact); landed cost is attributed to the specific CJ variant.

## §6 Strongest viable candidate — GB Novelty Ski Mask `56a6af36`
**4/13 passed:** cq02 demand ✓, cq04 country-isolated ✓, cq10 active monitoring ✓, cq12 commercial rights ✓. It uniquely pairs genuine demand + monitoring with a supplier-led SAME_PRODUCT_IDENTITY binding and a computed landed cost; non-branded (not IP-held-out). **Remaining gaps (9):**
- **cq01 exact identity** — `variant_verified=false`; blocked by no shared identifier + exact-variant unverified + variant-image vision unavailable.
- **cq06 supplier stock/shipping** — the bound CJ variant is OUT_OF_STOCK (factory-replenishable only); needs an in-stock variant/supplier.
- **cq07 local price** — no cleared local GB retail price (PricesAPI EXACT returns 0 for this generic; catalogue COMPARABLE only).
- **cq08 conservative profit** — landed cost $5.34 exists but no local sell price → `contribution_after_reserve` null.
- **cq03 social, cq05 saturation, cq09 compliance, cq11 predictions, cq13 lifecycle** (DISCOVERED / INSUFFICIENT_EVIDENCE) — unmet.

## §7 Smallest necessary evidence-acquisition test (strongest candidate)
**Variant-image vision verification** — the single piece the engine explicitly flags missing (`variant_image_vision_unavailable`), and the highest-leverage step (lifts cq01 SAME_PRODUCT_IDENTITY → EXACT_VARIANT_VERIFIED):
- **Call:** one AI vision inference over **existing stored images** — the founder product image vs the CJ variant images for the 8 corresponding of 35 variants — to confirm the exact variant. Uses the existing AI-vision path (as used by the commercial-image functions); **no PricesAPI/CJ credit** consumed.
- **Permissions:** analyse-cleared (CJ `analyse_cleared=true`); internal inference only, **not display** → Product Asset Lock preserved.
- **Cost:** one vision inference (AI-inference cost only; 0 provider credits; 0 PricesAPI credits).
- **Caveat:** even if cq01 passes, **cq06 (in-stock supplier)** and **cq07 (cleared local price)** remain — so this test alone does **not** achieve premium.

## §8 CJ controls
CJ sourcing ticket **T202612241211272061 preserved**; no duplicate enquiry opened; **no CJ transactional freight endpoint activated** (the landed cost used is the previously-recorded computation). CJ live switch remains paused.

## §9 Safe technical gaps
No gate can be correctly flipped on existing data (every remaining blocker requires genuine new evidence) — flipping any would be fabrication, so none were changed. The one buildable capability using existing infrastructure is the **variant-image vision matcher** (§7), presented as the recommended evidence test rather than executed, because it requires a vision inference and careful analyse-only rights handling. The identity, supplier-resolution and profitability engines themselves are verified working.

## Consolidated answer
- **Strongest viable candidate:** GB Novelty Ski Mask `56a6af36` — 4/13; SAME_PRODUCT_IDENTITY + landed cost ($5.34 GB); demand + monitoring + country + rights.
- **Remaining evidence gaps:** exact-variant verification (cq01), an in-stock CJ supplier variant (cq06), a cleared local GB price (cq07) → profit (cq08), plus social/saturation/compliance/predictions/lifecycle.
- **Precise next action toward genuine premium:** (1) variant-image vision to verify the exact variant (smallest, 0 provider credits); (2) resolve an in-stock CJ variant (the current match is factory-only — a bounded free CJ stock read, gated on CJ read authorization); (3) a cleared local GB price — which has **no EXACT PricesAPI match for a generic**, so it remains blocked without a GTIN-bound source (excluded). 
- **Structural finding:** genuine premium qualification is **out of reach for TikTok-native generics** via existing providers — exact identity needs a shared identifier neither side has; the products that could qualify (real GTIN, in-stock, priced) are brand-IP-restricted from CJ dropship. The supplier-led pipeline's durable value is SAME_PRODUCT_IDENTITY + landed-cost intelligence, not full premium qualification for this product class.
- **Credits:** 0 consumed; balance **2,423**; chargeable budgets inactive. **GOLD 11/22**, unchanged.
