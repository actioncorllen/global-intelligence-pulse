# BE388 — Unified Supplier Architecture Completion (B.1/B.2/B.3 fixes + E controls + C shortlist)

**Executed:** 2026-12-06 · Continues BE388-USA (commit `4b36707`, mig_406, Addendum 166). **Reuse-first; no duplicate architecture; no live provider call this phase ($0); no image search, orders, upgrades, rights bypass, weakened security.** Leather patch preserved as **technical evidence** (genuine OUT_OF_STOCK), **not** pursued as the commercial acceptance candidate. **GPD.16/19 remain OPEN.** GOLD 11/22 unchanged.

## A. Preserved
BE388-USA work is intact: mig_406 (supplier-first state seam), the leather patch EXACT_VARIANT_VERIFIED binding, fresh CJ stock/GB-freight, Addendum 166. The leather patch keeps its genuine OUT_OF_STOCK status and is kept only as technical evidence.

## E. CJ controls reconciled (no reuse of expired authorization)
- `cj_live_calls_enabled = false` (master switch OFF); `fn_discovery_is_stopped() = false` (emergency stop inactive, normal).
- `provider_call_budget` for CJ: **all rows `active = false`** — both BE388 CJCZ1190110 budgets and the gate-selftest ZZ budget are closed. **No active CJ budget.**
- The BE388-EXEC CJCZ1190110 gated calls appear in `cj_execution_audit` (edge-gate path). The **3 BE388-USA leather-patch calls** (auth + stock/queryByVid + freightCalculate) went through the reused n8n workflow, **not** the Supabase edge gate — enforced instead by the workflow's structural endpoint allowlist (only those 3 CJ endpoints exist in it), a verified-OFF emergency stop, and the free daily points pool ($0, 40/50,000 used that day). This is the documented n8n-path posture ("the Supabase gate does not automatically control n8n").
- **All temporary budgets/switches are closed.** No new live CJ call was made this phase. A minimum budget is presented below for founder authorization before any further live call.

## B.1 — Supplier-first economics unified with the canonical engine (mig_407, applied)
The canonical `fn_resolve_supplier_economics` reads the confirmed SKU from `commerce_concrete_supplier_resolution` (the market-first pathway) and the per-variant stock/freight from `supplier_enrichment->variant_evidence->by_vid`. A genuinely verified **supplier-first** EXACT binding lived only in `commerce_cross_supplier_identity` and never populated the canonical resolution — so supplier-first products fell to a CANDIDATE_LISTING basis.

**Fix (no separate CJ calculator; no rewrite of the 17.7k-char customer-facing engine):** `fn_materialize_supplier_first_resolution(tenant, product, market)` projects a genuinely `EXACT_VARIANT_VERIFIED` + variant-verified binding (with its research variant designation) into the **same canonical `concrete_resolution`** the economics + supplier-state engines already read. Both pathways now converge on one canonical table (the directive's requirement). **Strictly fail-closed:** requires tenant ownership, a bound `EXACT_VARIANT_VERIFIED`/variant_verified cross-identity, a designated SKU present in the supplier catalogue, AND a fresh authoritative re-confirmation via `fn_cross_supplier_exact_variant_check` (exact=true, 30-day window). Country-isolated (per-market). Nothing weakened — the exact + founder-recorded-URL gates in `fn_product_supplier_state` are untouched.

**Verified on the leather patch (seed tenant, GB):** materialization → `concrete_resolution` is now `CONCRETE_RESOLVED / bound / EXACT_VARIANT_VERIFIED`, `selected_sku=CJYD309911501AZ`, `selected_variant={Black-50X68CM, vid 2608261145001631600}`, `origin=SUPPLIER_FIRST_EXACT_BINDING`; `fn_product_bound_supplier_identity` → `has_bound_supplier=true`; the economics engine now reads `v_confirmed_sku` + `variant_verified` + the fresh per-variant stock/GB-freight (`sp.vev`) for supplier-first products. `fn_supplier_first_resolution_selftest` 2/2 fail-closed (unknown product refused; non-EXACT ski-mask binding refused). `fn_product_supplier_state_selftest` still 5/5 (no regression).

## B.2 — Tenant-projection / publication pathway: EXISTS and is reused (no new architecture)
The structural disconnect (supplier-first products not in the per-tenant `fn_product_explorer` feed, which filters `cp.user_id = auth.uid()`) is resolved by an **existing, secure, rights-gated pathway** that both pathways share:
1. `fn_catalogue_publish(product_id, market)` → shared `platform_catalogue`, **fail-closed on `catalogue_source_rights.display_derived_cleared`** (CJ=true); the derived opportunity intelligence is published, images only when `display_cache_images_cleared` + `publishable_present` (else `PENDING_AUTHORIZED_MEDIA`).
2. `fn_catalogue_browse_markets()` / `fn_catalogue_browse(market,…)` → entitlement-gated customer browse of the **shared** catalogue (the "Supplier/Market Discovery" surface) — not per-tenant private records.
3. `fn_catalogue_adopt(catalogue_id)` → entitlement + read-time-rights gated; creates a **TENANT_PRIVATE** working copy owned by the adopting customer (`auth.uid()`), source identity preserved → the product now lives in that tenant's own Product Discovery / research / save / monitor, using the **same canonical architecture**.
This preserves tenant isolation (each customer adopts their own private copy; the shared catalogue holds only rights-cleared derived intelligence), does not expose other tenants' private seed records, and does not grant unrestricted GLOBAL_SAFE access. `platform_catalogue` currently has **0 rows** (unexercised) — a supplier-first product is published to it only after the commercial-product verification (C) under founder-authorized live CJ; the FE Supplier Discovery surface (D) then wires `browse`/`adopt`.

## B.3 — Product identity resolution via authorized market intelligence (investigation)
- Authorized market intel **does** carry authoritative source identifiers: `dataforseo_merchant` products hold `native_identity_kind = google_product_id` + `dataforseo_merchant_product_id` + `merchant_seller_name` in `extended`. But the ingestion builds `product_identity` from the **name** (`candidate:name:dataforseo_merchant:<title>`), so the authoritative merchant id is not used as the canonical identity — a demonstrated mapping gap.
- However, a `google_product_id` is a **listing-specific** identifier (per merchant/seller), **not** a universal product key. Cross-supplier EXACT (market↔CJ) needs a shared universal identifier (GTIN/UPC/EAN/MPN); CJ exposes **none** (established BE250/BE258/BE270), so the market↔CJ bridge stays blocked on the CJ side regardless.
- **Finding:** normalized names are NOT sufficient for EXACT (confirmed); CJ-native products are **not permanently** the only exact-resolvable kind — a market-intel product could reach exact identity *within its own merchant namespace* if ingestion preserved the merchant-native id and a provider call confirmed the variant (a merchant-direct path, not a CJ-supplier path). **Smallest recommended enabling change (not applied — avoids an untested change to the live merchant ingestion with limited cross-supplier value):** preserve the merchant-native authoritative id in `product_identity` when present. Cross-supplier EXACT to CJ remains externally blocked by CJ's missing GTIN. Strict identity preserved throughout.

## C. Commercially suitable replacement candidate — shortlist (screened; no credits spent)
Screened all 1,317 cached CJ products: 359 are lightweight (≤400g) + dropship-cost ($1–25) + on sale. Top suitable **generic, problem-solving, low-freight** candidates (listing counts are supplier signals only — **never** used as demand):

| # | CJ pid | Product | Cost | Weight | Ship |
|---|---|---|---|---|---|
| 1 (rec.) | `2053309935553925122` | Phone Camera Macro Lens Clip (52mm, CPL) | $7 | 150g | free, US |
| 2 | `2098330031293169666` | COB LED Magnetic Flashlight Keychain | $13 | 72g | free, US |
| 3 | `2084490822904827906` | Pet Dog Sunglasses / Goggles | $10.50 | 88g | free, US |
| 4 | `2104518362322178049` | Portable Facial Steamer (Nano-Ion) | $11.70 | 155g | free, **GB** |

All are generic, lightweight (cheap freight — avoiding the leather-patch oversize mistake), on sale, with clear product identity and a genuine use-case. **Market demand and net profit are NOT verified and must not be assumed** — they are researched after verification. Avoided: oversize/heavy items, the dash cam and leather patch, branded items, liquids/aerosols with shipping/compliance risk.

**Minimum live-verification budget (per candidate), presented for founder authorization — the previous 5-request authorization is closed and NOT reused:**
- `getAccessToken` (free) + `product/query` (identity, variants, current price; ~10 pts) + `product/stock/queryByVid` (designated variant; ~10 pts) + `logistic/freightCalculate` (destination landed cost; free/low). **≈3 chargeable calls, ~20–30 points from the free 50,000/day pool, $0, no paid overage.**
- Controls on execution: reuse the existing n8n CJ credential + the allowlisted workflow (auth/stock/freight only), verify emergency stop OFF, open a scoped CJ budget via `fn_provider_budget_open` and close it after, audit each call, no founder-attestation-guard bypass for any URL.

On authorization: verify the chosen candidate through the same engine (designate variant → exact-variant check → bind → ingest fresh stock/freight → materialize into the canonical resolution → economics), research its country market demand, publish to `platform_catalogue`, and (D) wire + signed-in-browser-verify the Supplier Discovery → adopt → research/save/compare/monitor journey.

## D. Frontend (assessment; dependent work honestly scoped)
- **Market Discovery** already exists (the deployed Product Discovery / `fn_product_explorer`, per-tenant). The supplier-state FE renders all four states and gates `viewSupplierUrl` on `view_supplier_allowed` (BE388-USA verified; mig_406/407 produce existing states).
- **Supplier Discovery** backend exists (`fn_catalogue_browse_markets`/`browse`/`adopt`). The outstanding FE is a "Supplier Discovery / Catalogue" entry point calling `browse` → `adopt`. It depends on (a) at least one **published** catalogue product (which requires the founder-authorized commercial-product verification in C) and (b) a **signed-in browser session** for genuine verification (historically unreachable from this session: published host proxy-403, preview 401, no credentials). Per the directive ("do not report FE completion from source inspection; obtain actual signed-in browser verification"), the FE build + browser verification are deferred to when the catalogue has a verified product and a signed-in session is available — not claimed complete.

## F. Acceptance — GPD.16/19 OPEN (unchanged)
Levels after this phase: architecture implemented ✓; supplier integration operational ✓; exact supplier identity verified ✓ (leather patch, technical evidence) + **now unified into the canonical economics + supplier-state engines (mig_407)**; publication/tenant-projection pathway confirmed+reused ✓; market opportunity independently validated ✗; customer journey PARTIAL (backend unified; FE + signed-in browser + a viable published product pending). **GPD.16 NOT ACCEPTED; GPD.19 NOT ACCEPTED** — kept OPEN until their original criteria are genuinely satisfied with a commercially suitable product. GOLD 11/22 unchanged.

**Remaining dependencies (separate from completed engineering):** (1) founder authorization of the minimum CJ budget above to verify the shortlisted candidate; (2) founder-verified official supplier URL (founder-attestation-gated); (3) fresh paid market-intelligence validation of demand/sellers/prices; (4) a signed-in browser session to verify the Supplier Discovery → adopt journey.

**Records:** this report + master Addendum 167 + GOLD GPD.16/19 annotated (OPEN, no duplication) + Build Evidence `BE388-COMPLETION` + `mig_407`. Branch `claude/sharp-archimedes-n0l0tl`. BE389 not started.
