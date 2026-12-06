# BE388 — Final Unified Supplier Architecture Acceptance

**Executed:** 2026-12-06 · Continues BE388-LIVE (commit `f141aca`, mig_408–409, Addendum 168). Branch `claude/sharp-archimedes-n0l0tl`.
Product: canonical **4f6ea36a-9b26-45f8-813f-56af57edf057** / CJ **2053309935553925122** (Phone Camera Macro Lens Clip).
**No live CJ call this phase ($0).** Reuse-first; no duplicate architecture; no BE389; no new replacement product. **GPD.16/19 remain OPEN.** GOLD 11/22 unchanged.

---

## 1. Independent US market validation — no reusable evidence; precise authorization request

**Inspection (reuse-first):** the lens clip carries **zero** market-intelligence evidence — `commerce_product_opportunities` 0, `product_opportunity_decisions` 0, `market_price_observations` 0, `product_market_competitors` 0; no Kalodata/DataForSEO rows. It is purely supplier-first (CJ-native), never market-discovered, so there is nothing to reuse. The independent US validation must be acquired fresh.

**Spend state:** `research_budget_config` is **disabled** (`enabled=false`) and scoped to **SG** (`authorized_market='SG'`, `authorized_product_id=null`); monthly research cap ≈ $0.50 (`research_spend_month` micro). No enabled, US-authorized budget exists, so nothing was spent and the config was **not** altered. Authorized executors available (budget-enforced, reusable): `dataforseo-execute`, `kalodata-discovery` (+ detail readers), `kalodata-credit-balance`, `brightdata-mi`.

**Precise authorization request (for founder; `$` = DataForSEO list price):**

| Required signal | Provider · endpoint (US) | Est. calls | Est. cost |
|---|---|---|---|
| Demand + growth | DataForSEO **Keywords Data — Google Ads search volume (live)**, 4–6 keywords ("phone camera lens clip", "52mm cpl phone filter", "clip on phone lens", "phone macro lens") + 12-mo history | 1 task | ~$0.05–$0.075 |
| Comparable products + observed US retail prices + distinct sellers (30d) + competition/saturation | DataForSEO **Merchant / Google Shopping products (live advanced)**, 1–2 queries | 1–2 | ~$0.004–$0.012 |
| Net profitability (evidence-backed) | **Derived** from landed $7 (verified) + observed retail prices − platform/ad cost | 0 | $0 |
| (Optional) social demand + TikTok-Shop sellers (30d) | Kalodata `kalodata-discovery` / product-detail (US) | 1–2 | ~1–2 credits |

**Minimum: 2–3 DataForSEO calls; est. total ~$0.06–$0.09; maximum authorized cost ≤ $0.15** (one broader-term retry). Founder actions to enable: set `research_budget_config.enabled=true`, `authorized_market='US'`, `authorized_product_id='4f6ea36a…'`, and (only if a single search-volume task exceeds the $0.075 per-run cap) raise `per_run_cap_micro` to ~150000 ($0.15). **CJ `suggestSellPrice` ($26.32) is NOT used as market evidence** — it is a supplier suggestion only.

## 2. Official CJ supplier URL — founder-gated (identified; not fabricated)

- Current state: `fn_resolve_cj_product_url('cjdropshipping','2053309935553925122')` = **UNRESOLVED / no_verified_url_recorded**; the resolver's own policy is *"record a founder-verified CJ portal URL via fn_record_supplier_product_url (never invent/construct)."* The CJ `product/query` ingestion captured **no** official URL (`product_url_captured=false`) — CJ's product-detail endpoint does not return a canonical page URL.
- **Founder instructions (no fabrication):** in the CJ account (CJ3989091), open the product by **PID 2053309935553925122** or **SKU CJSY287601001AZ** (name: "52mm Professional Phone Camera Clip With Macro Lens CPL…", supplier **Handan Katelu Electronic Equipment Sales Co., Ltd.**, $7, single **Black** variant). Confirm it is the exact product, copy the browser URL of the official CJ product page, and provide it.
- **On genuine founder confirmation**, record via the authorized pathway (service-role; execute_sql is correctly forbidden from recording): `fn_record_supplier_product_url('cjdropshipping','2053309935553925122','<founder-copied URL>','founder','<note>')`, then verify `fn_resolve_cj_product_url` → RESOLVED and `fn_product_supplier_state` → **VERIFIED_SUPPLIER** (exact=true already holds, so recording the URL flips the state and the official link becomes available — for the founder tenant and, via the carry in §3, for adopters too).

## 3. Catalogue adoption journey — demonstrated gap FIXED (mig_410) + verified

**Genuine verification (not assumed from unauth-denied):** `fn_product_supplier_state` takes an explicit tenant/product argument, so adoption resolution was tested directly. The EXACT_VARIANT_VERIFIED binding + canonical economics live on the **global/platform** source product (4f6ea36a, owner = `00000000-0000-4000-8000-000000000001`); a founding-member tenant correctly **cannot** read it cross-tenant (`fn_product_supplier_state(member, 4f6ea36a) = PRODUCT_NOT_FOUND` — isolation holds). An adopted product is a **new product_id** in the adopter's tenant with no binding → it surfaced **SUPPLIER_NOT_YET_VERIFIED**, losing the verified supplier evidence. **Demonstrated defect** for GPD.19's "retain canonical identity and verified supplier evidence."

**Fix — `mig_410` (reuse-first, tenant-pure, isolation-safe):** on a genuine adoption, `fn_catalogue_adopt` now calls `fn_adopt_carry_supplier_binding`, which carries the platform-verified supplier identity into the **adopter's own tenant** (a tenant-scoped `commerce_cross_supplier_identity` row + the designated variant + an authoritative `supplier_refs` entry); the existing **mig_408 trigger** then materialises the adopter's own `commerce_concrete_supplier_resolution`. Both `fn_product_supplier_state` and `fn_resolve_supplier_economics` then resolve **tenant-pure** — no cross-tenant read; each tenant owns its binding; the official URL (tenant-agnostic) applies for adopters once recorded.

**Strict guards (fail-closed):** carry runs ONLY when (a) the source is **platform/global-tenant-owned** (never another customer's private product — the isolation guarantee), (b) a **currently-published, non-withdrawn** catalogue row with `display_derived_cleared` exists, (c) the new product belongs to the adopting tenant, and (d) the source has a genuinely **bound EXACT_VARIANT_VERIFIED + variant_verified** binding. Any failure → nothing carried (product shows SUPPLIER_NOT_YET_VERIFIED). The exact-check still re-verifies fresh variant catalogue + designated variant + required attributes; no gate weakened; no GLOBAL_SAFE grant.

**Verified end-to-end (disposable test in the founder tenant; cleaned up, 0 residue):** carry → the adopter's `concrete_resolution` = **CONCRETE_RESOLVED / EXACT_VARIANT_VERIFIED / bound**, `selected_sku=CJSY287601001AZ`, `origin=SUPPLIER_FIRST_EXACT_BINDING`; `fn_product_supplier_state` = **POTENTIAL_SUPPLIER_NOT_VERIFIED / verified_identity_link_pending** (exact verified; only the founder-recorded URL pending); economics resolve tenant-pure (same canonical table → landed $7). `fn_adopt_carry_supplier_binding_selftest` **2/2** (non-platform source refused; carry+resolve). The adoption journey (discover → no-image research card → add to My Research → retain canonical identity + verified supplier evidence → correct US economics → save/compare/monitor → official link when all gates pass) is now backend-complete; the official-link step unlocks with §2.

## 4. Browser verification — precise founder instructions (no FE defect; 0 credits)

The Supplier Discovery FE was verified in code at BE388-LIVE (Products → "Shared catalogue" → `SharedCatalogue`; no-image "Research view" card guaranteed for `PENDING_AUTHORIZED_MEDIA`; read-and-adopt only; unit-tested; in the published build). No frontend defect was demonstrated, so **no Lovable credits were spent**. The live signed-in sighting is a founder step:

> **Desktop + mobile, signed in as an entitled subscriber:**
> 1. Open the app → sign in → **Products** → switch segment **My research → Shared catalogue** → market **US**.
> 2. Confirm the **Phone Camera Macro Lens Clip** appears as a **"Research view — no image yet"** card (no photo; no opportunity score until §1 market validation).
> 3. **Add to My research** → success toast; button → **In My research**.
> 4. Switch to **My research** → the adopted product is present; open it → confirm the supplier status shows a verified/candidate supplier (POTENTIAL until the §2 URL is recorded, then VERIFIED with the official link), and US economics (landed $7).
> 5. Save, compare and monitor the adopted product.
> 6. Repeat at mobile width (grid collapses to one column).

## 5. Evidence reconciliation and acceptance

- **CJ points discrepancy resolved (authoritative `pointsInfo` from the n8n execution audit, not an estimate):** account `usedToday` **40 → 50** (product/query, exec 30765) **→ 60** (stock/queryByVid, exec 30766) **→ 70** (freightCalculate, exec 30766) = **exactly 30 points** (10 each). The BE388-LIVE closeout's "~20" was wrong — it assumed `freightCalculate` was free; `pointsInfo` proves it costs **10**. Authoritative figure: **5 CJ HTTP requests (2 auth + 3 chargeable), 30 free-pool points, $0 cash**, end-of-day 70/50,000. The live-execution narrative ("~30") was correct.
- **Barcode validated before treating as authoritative:** `8600000754713` **fails the EAN-13 check digit** (weighted sum 74 → computed check **6**, actual **3**). It is **not a valid universal GTIN** — a CJ-reported field only. Identity remains **CJ-native-namespace** (SKU CJSY287601001AZ + vid); the barcode must **not** be used as a cross-supplier universal identifier (consistent with the standing finding that CJ exposes no universal GTIN).
- **Supplier suitability vs validated commercial viability (distinct):** supplier-side **suitability** is PROVEN (in-stock 90, US freight $0, exact-variant-verified, landed $7, generic, lightweight). Independently **validated commercial viability** (genuine demand, distinct sellers, observed retail prices, competition/saturation, evidence-backed net profit) is **NOT established** and must not be assumed — it depends on the §1 market validation (CJ suggested retail excluded).
- **Controls + isolation intact:** `cj_live_calls_enabled=OFF`; no active CJ budget; gate re-denies; source-rights, tenant isolation (carry is platform-source-only), country isolation (per-market) and founder-only controls all preserved. Regression green: supplier-state 5/5, supplier-first 2/2, cj_gate 6/6, adopt-carry 2/2.
- **Acceptance — GPD.16 / GPD.19 OPEN (not accepted):**
  - **GPD.16** (exact-SKU supplier, stock, variants): the strongest state yet — a viable, in-stock, exact-variant-verified generic with canonical economics and lifecycle + adoption integration — but the original criterion still needs a **founder-verified official URL** (§2) and **independent market validation of a customer-discovered product** (§1; the lens clip is supplier-first, band UNKNOWN).
  - **GPD.19** (decision → supplier research → Save/Monitor continuity, supplier-positive): the adopted product now retains the verified supplier evidence tenant-pure (mig_410), but the supplier-**positive** journey still cannot fire (POTENTIAL not VERIFIED until the §2 URL) and the live signed-in VERIFIED-supplier browser sighting (§4) is pending.

**Remaining founder dependencies (separate from completed engineering):** (1) enable + US-authorize the §1 market validation; (2) record the §2 official CJ URL (attestation-gated); (3) the §4 live signed-in desktop + mobile sighting. **Records:** this report + master Addendum 169 + GOLD GPD.16/19 annotated (OPEN, no duplication) + Build Evidence `BE388-FINAL` + `mig_410`. **BE389 not started.**
