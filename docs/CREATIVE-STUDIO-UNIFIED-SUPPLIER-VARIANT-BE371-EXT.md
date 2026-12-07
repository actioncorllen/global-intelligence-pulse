# BE371 (extension) — Creative Studio Unified Supplier Variant Compatibility

**Executed:** 2026-12-07 · Founder-clarified extension of BE371 (Creative Studio is reached from a selected product; its absence from the sidebar is by design — no sidebar item added). Branch `claude/sharp-archimedes-n0l0tl`.
**Lovable project** `12db6c84-161b-4c23-aac4-e19e8cd24ab1`. **FE-only, reuse-first.** No backend/migration/edge/pipeline/rights/founder-gate change. GPD.16/19 remain **NOT ACCEPTED**; GOLD **11/22** unchanged. BE389 not started.

---

## 1. Inspection — what was already supported (reuse-first, read-only)

- **Creative Studio is already unified and provider-neutral.** `CreativeStudioPanel(productId, market)` keys off the **canonical product id** and provider-neutral RPCs (`fn_product_identity_resolution`, `fn_product_commercial_asset_readiness_owned`, `fn_ecommerce_product_intelligence`) and the `commercial-image-generate` edge. There is **no CJ/AliExpress/BigBuy-specific creative pipeline**. A supplier-first / catalogue-adopted product (tenant-private copy carrying the supplier binding, mig_410) drives Creative Studio **identically** to a market-first product. ✅ Requirement 2 (unified compatibility) already holds.
- **The authoritative bound variant was already available to the FE.** The deployed, tenant-scoped `fn_ecommerce_product_intelligence` (contract `pulse_ecommerce_product_intelligence_v2`) returns `supplier_resolution` with `selected_sku`, `selected_variant`, `supplier`, `selected_supplier_product_id`, `bound`; the Explorer drawer **already loads it** via `useProductIntelligence`. No new backend was needed.
- **Architecture reality (evidence-based).** The Unified Supplier Architecture binds **one authoritative exact variant per canonical product** — `commerce_concrete_supplier_resolution.selected_variant` (e.g. lens clip `{key:"Black", sku:"CJSY287601001AZ", vid:"2053309935667171329"}`). There is **no persisted multi-variant catalogue**: `commerce_supplier_products.raw` is the supplier *list* payload and **0 of 1,317** supplier rows carry a multi-variant array; the lens clip genuinely has one variant. A multi-variant picker would have no backing data, so **none was invented** ("select multiple eligible variants where appropriate" → not currently appropriate).
- **Generated-asset association already variant-capable.** `commerce_generated_assets` carries `product_id` + `supplier_product_id`; `commercial-image-generate` registers assets against the canonical product (= its bound variant), resolving the authorised reference server-side.
- **Demonstrated gap (the one thing worth fixing):** Creative Studio surfaced only the supplier **product id** as "variant" and omitted the authoritative **variant SKU / attributes** (`CJSY287601001AZ` / `black`).

## 2. Change — surface the authoritative bound variant (commit `2ecf916`, FE-only)

One file edited (`src/components/creative-studio/creative-studio-panel.tsx`, +47/-1) + its test (+41/-1):
- Reuse `useProductIntelligence(productId, market)` (react-query **dedupes** with the drawer's existing call — no extra request); derive the bound variant from `supplier_resolution`.
- New read-only **"Supplier variant"** section identifying the variant by **supplier (provider) + supplier product ID + variant SKU + variant attributes**, marked **Bound · selected**; honest **"supplier verification is pending"** copy when there is none; an explicit note that the product binds one authoritative exact variant and that generated assets associate with this canonical product + bound variant, gated by rights + human review.
- The "Product / variant" summary row now shows the bound variant **SKU** (fallback to supplier product id, then "Not verified").
- **Unchanged:** the generation gate (`exactOk`), the `CommercialImageGenerator` mount, the AI Concept lane, capability states, the founder self-gate and the `if (!market) return null; if (!isFounder) return null;` early returns. No backend, billing, signup, supplier/discovery/catalogue, PAL or rights change.

**Requirement-by-requirement (§3 of the directive):**
| Requirement | Status |
|---|---|
| View imported product variants | **DONE** — the bound variant is shown with its details |
| Identify each by authoritative supplier ID and SKU | **DONE** — provider + supplier product ID + variant SKU + attributes |
| Select an individual variant | **DONE (implicit)** — one bound exact variant per canonical product, shown as selected |
| Select multiple eligible variants *where appropriate* | **N/A on current data** — no product carries multiple variants (0/1,317); not fabricated |
| Generate product/variant-specific creatives | via the **existing** gated generator operating on the bound variant; **rights-gated** (see §4) |
| Associate assets with correct canonical product + variant | **existing** `commerce_generated_assets.product_id` + `supplier_product_id` |
| Reuse eligible assets in storefront/campaign | **existing** Product Asset Lock (`fn_commercial_generated_asset_use`) + store attach |

Actual product colours/dimensions/materials/appearance are read from the server's own variant record (`selected_variant`, `required_variant_attributes`); nothing is invented.

## 3. Rights and security (preserved)

- **Product Asset Lock + commercial permissions unchanged.** Supplier catalogue import does **not** grant commercial image-use rights. The generator stays blocked (`NOT_ELIGIBLE` / "A customer-owned or licensed product image is required") for every current authorised product because CJ images are not rights-cleared (`display_cache_images_cleared = FALSE`) and no founder-owned/licensed reference exists. The new variant section is **read-only identification** and does not alter any gate.
- **Founder-only Creative Studio access preserved at nav / route / component / server** (BE371 + BE346/BE350/BE368). The panel still returns nothing for a non-founder (the extended test confirms this even with a bound variant present). Paying subscribers keep read-only product/variant research but cannot generate commercial creatives.
- **Variant-specific generation is NOT claimed as working end-to-end** — it cannot be, until a rights-cleared or founder-provided reference exists for a product. This is stated honestly in the UI and here.

## 4. Verification

- **Source-level (deterministic):** `creative-studio-panel.test.tsx` adds a bound-variant test (asserts SKU `CJSY287601001AZ`, supplier, supplier product id, "Bound" badge) and a no-bound-variant test (asserts the pending copy, SKU absent); the non-founder test still asserts the panel renders nothing even with a bound variant. Creative-studio + product-explorer + creative-studio-flow + founder-guard + founder-nav-access suites **69/69**; **full suite 1,165/1,165** across 130 files; typecheck clean; production build succeeded.
- **Both pathways:** market-first and supplier-first products use the same provider-neutral contract; the supplier-first lens clip's bound variant (`CJSY287601001AZ` / Black, CJ) is the live example confirmed in the concrete resolution.
- **No CJ calls, no replacement-product discovery, $0 provider spend.**
- **Architecture regression (read-only, earlier this session):** supplier-state 5/5, supplier-first 2/2, cj_gate 6/6 (`cj_live_calls_disabled`), adopt-carry 2/2 — unchanged by this FE deploy.
- **Deploy (founder-authorized):** `deploy_project` → production `https://pulse-implementation.lovable.app`, commit `2ecf916`.
- **Signed-in founder browser sighting = founder dependency.** This session cannot authenticate to the published app (no credentials; impersonation forbidden). Precise founder steps in §5.

## 5. Founder signed-in verification (desktop + mobile)

> Signed in as **founder**, open **Products → a product → product drawer → Creative Studio**:
> 1. Confirm a **"Supplier variant"** section shows the bound variant: **Variant SKU**, **Supplier**, **Supplier product ID**, variant details and a **"Bound · selected"** badge (for the Phone Camera Macro Lens Clip: SKU `CJSY287601001AZ`, supplier CJ, variant Black).
> 2. Confirm the **"Product / variant"** summary row shows the variant SKU.
> 3. Confirm generation stays gated ("A customer-owned or licensed product image is required") — supplier import does not unlock it.
> 4. On a product with no bound supplier variant, confirm the **"supplier verification is pending"** copy (no invented variant).
> 5. As a **non-founder subscriber**, confirm the Creative Studio does not appear in the product drawer at all.
> 6. Repeat at mobile width.

## 6. Credits & records

- **Lovable credits consumed:** ~**2.9** (single coordinated build; deploy not separately charged). Remaining balance is not exposed via the Lovable MCP API (founder dashboard).
- **Records:** this report + master Addendum 172 + Build Evidence row (BE371-EXT) + GOLD unchanged (GPD.16/19 NOT ACCEPTED, 11/22). FE code in the Lovable project (commit `2ecf916`).

**Status:** Creative Studio now views and identifies the authoritative Unified-Supplier bound variant (supplier ID + SKU + attributes) for both market-first and supplier-first/adopted products, reusing the existing architecture; generation + association + reuse run through the existing rights-gated pipeline; multi-variant selection is correctly a no-op on current single-bound-variant data. BE371 deployment preserved; the outstanding Unit 3.09 signed-in founder sighting continues. BE389 / other pinned assignments not started.
