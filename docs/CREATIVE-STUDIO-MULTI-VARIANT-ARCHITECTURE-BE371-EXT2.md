# BE371-EXT2 — Complete Imported Multi-Variant Compatibility (Creative Studio)

**Executed:** 2026-12-07 · Extends BE371-EXT (single bound-variant display, commit `2ecf916`, Addendum 172) to the full multi-variant architecture: one canonical product may carry many genuinely-imported variants, which Creative Studio can view, identify, select (one or many) and generate against — the absence of multi-variant rows in today's data is a data limitation, not a reason to omit the architecture. Branch `claude/sharp-archimedes-n0l0tl`.
**Additive + backward-compatible.** No change to rights/PAL/founder gating, billing, signup, discovery; no supplier-specific creative pipeline; no canonical-product duplication. GPD.16/19 remain **NOT ACCEPTED**; GOLD **11/22** unchanged. BE389/BE369 not started.

---

## 1. Inspection & reuse (smallest backward-compatible extension)

- **Reused as-is:** `commerce_products` (one canonical product), `commerce_concrete_supplier_resolution` (the single bound EXACT variant), `fn_resolve_authorised_ai_reference` (the rights-cleared generative reference resolver), `supplier_product_assets.supplier_variant_id` (per-variant authorised image assets already modellable here), `fn_register_generated_commercial_asset`, Product Asset Lock, founder gate.
- **Genuinely missing (added):** a store for the **list** of variants under one canonical product. No existing table held it (`commerce_supplier_products.raw` is the supplier list payload; **0 of 1,317** rows carry a multi-variant array). So one new additive table was necessary.

## 2. Unified multi-variant architecture — `mig_411` (applied) + edge v29

- **`commerce_product_variants`** (new, tenant-scoped, RLS `tenant_id = auth.uid()`): one canonical `product_id` → many rows, each with **supplier (provider), supplier_product_id, variant_id, variant_sku, variant_attributes, variant_specs, stock_evidence, pricing_evidence, authorized_asset_ref, eligibility_state (ELIGIBLE/PENDING_RIGHTS/INELIGIBLE), rights_state, is_selected, bound, is_fixture, provenance**. Unique `(tenant, product, market, supplier, variant_sku)`. One product, many variants + supplier offers; **no canonical duplication** for colour/size.
- **`commerce_generated_assets`** gained nullable `variant_sku` + `variant_id` (asset → canonical product **and** variant association).
- **`fn_record_imported_variant`** (service-role / privileged / in-session founder only): the authoritative upsert future supplier-detail ingestion calls to persist each imported variant.
- **`fn_product_variants(_for)`** reader (auth.uid() wrapper + explicit-tenant internal): returns the variant list; **imported-first**, else **falls back to the single bound variant** from the concrete resolution (existing single-variant products keep working unchanged). Per-variant `generation_eligible` is recomputed live and **fail-closed** (needs `ELIGIBLE` + a rights-cleared authorised reference).
- **`fn_variant_generation_eligibility(_for)`** validator (fail-closed): a variant is generation-eligible only when it is a genuine variant of THIS product **and** the product has a rights-cleared authorised reference. Unknown variant → `variant_not_found_for_product`; no reference → `no_authorised_reference`.
- **`fn_register_generated_commercial_asset`** extended with optional `p_variant` (backward-compatible; old 6-arg dropped, 7-arg resolves 6-arg calls) → stamps the selected variant onto the asset.
- **`commercial-image-generate` edge v29**: optionally receives `variant_sku` / `variant_supplier` / `variant_id`, **validates server-side** via `fn_variant_generation_eligibility_for` (fail-closed), resolves the authorised reference, and **associates** the generated asset with the canonical product + selected variant. Omitting the variant preserves the exact prior product-level behaviour. It never generates from uncleared supplier imagery.
- **Isolation/security preserved:** tenant isolation (RLS + explicit-tenant ownership checks), country isolation (per-market rows), founder-only Creative Studio access, Product Asset Lock — all unchanged. The `_for` internals are revoked from anon/authenticated (service-role + privileged only); signed-in users reach only the auth.uid() public reader.

## 3. Creative Studio compatibility — FE (commit `9e3b3c7`, deployed)

- Reuses the BE371-EXT "Supplier variant" section, **extended into a selectable list** (`useProductVariants` → `fn_product_variants`). Each variant row: checkbox, variant SKU, Bound tag, supplier (provider), supplier product ID, attributes, and an eligibility badge (**Eligible** / **Rights pending** / **Pending**).
- **Select one or multiple** eligible variants; variants marked `selected`/`bound` are pre-selected (so an existing single-variant product behaves exactly as before — **backward compatible**).
- The existing generation pipeline **receives + validates** the selected variant: `CommercialImageGenerator` passes `variant` → `generateCommercialImage(productId, market, scene, variant)` → edge body `variant_sku/variant_supplier/variant_id` → server validation + asset association. With several selected, it notes "Each selected eligible variant generates separately" and sends them one at a time; with none, it generates at product level.
- **No separate supplier-specific pipeline.** Generation remains behind the unchanged `exactOk` rights gate and Product Asset Lock. Nothing renders variants that the server did not return (no invented variants, colours or specs).

## 4. Rights & security (preserved)

Founder-only access, Product Asset Lock, commercial permissions, tenant isolation and country isolation are all unchanged. Variant-specific asset eligibility is validated **server-side** and **fail-closed**; generation is blocked from uncleared supplier images (today that means every current product — no rights-cleared reference exists). Product appearances/colours/specs are read from the server's own variant records, never invented.

## 5. Verification (existing records + explicitly-labelled fixtures; no CJ calls, no spend)

- **`fn_product_variants_selftest` 5/5** (explicitly-labelled `is_fixture` variants in the founder tenant, cleaned up): lists 3 imported variants; each identified by supplier + SKU; exactly one bound; **none generation_eligible** (no authorised reference); eligibility validator **fails closed** (`no_authorised_reference`); unknown variant rejected; **backward-compat** — the lens clip (no imported rows) returns `BOUND_SINGLE_VARIANT` with its one variant `CJSY287601001AZ`.
- FE-reachable wrappers **fail closed** for an unauthenticated context (`{ok:false, reason:"unauthenticated"}`).
- Architecture regression green (earlier this session): supplier-state 5/5, supplier-first 2/2, cj_gate 6/6 (`cj_live_calls_disabled`), adopt-carry 2/2.
- **FE:** full suite **1,166/1,166** (130 files), typecheck clean, production build succeeded; new panel tests cover the 3-variant list (bound pre-selected, "Rights pending"), single-bound backward-compat, and the not-ok pending case; the non-founder (renders nothing) and null-market tests are kept.
- **Deployed (founder-authorized):** production `https://pulse-implementation.lovable.app`, FE commit `9e3b3c7`; edge `commercial-image-generate` v29.
- **No CJ calls, no supplier activation, no purchases, $0.** Fixtures are explicitly labelled and are **not** genuine commercial acceptance evidence.

## 6. Three distinct states (per the directive)

| State | Status |
|---|---|
| **Architecture readiness** (one product → many variants; view/identify/select one-or-many; generation receives+validates+associates a selected variant; backward-compatible) | **READY & VERIFIED** (mig_411 selftest 5/5; edge v29; FE deployed; full suite green) |
| **Genuine imported-variant availability** (real products carrying multiple imported variants) | **NONE TODAY** — 0/1,317 supplier rows carry multi-variant data; the lens clip has one variant. Populated when future supplier-detail ingestion calls `fn_record_imported_variant`. |
| **Actual commercial generation verification** (a real multi-variant creative generated end-to-end) | **BLOCKED by rights** — no current product has a rights-cleared/owned reference, so generation fail-closes `NOT_ELIGIBLE` for every variant. Unblocks per-variant when an owned/licensed reference exists. Not claimed. |

## 7. Founder signed-in verification (desktop + mobile)

> Signed in as **founder**, open **Products → a product → Creative Studio**:
> 1. The **Supplier variants** section lists the product's variant(s), each with a checkbox, variant SKU, supplier + supplier product ID, attributes and an eligibility badge; the bound/selected variant is pre-ticked.
> 2. For a single-variant product (e.g. the lens clip `CJSY287601001AZ`) it shows one pre-selected variant (unchanged from before).
> 3. Tick one or several eligible variants; confirm the selection updates and the "Each selected eligible variant generates separately" note appears with 2+.
> 4. Confirm generation stays gated ("A customer-owned or licensed product image is required") — supplier import does not unlock it.
> 5. As a **non-founder subscriber**, confirm the Creative Studio does not appear at all.
> 6. Repeat at mobile width.

## 8. Credits & records

- **Lovable credits consumed:** ~**4** (single coordinated FE build; deploy not separately charged). Remaining balance not exposed via the Lovable MCP API (founder dashboard). Backend (migration + edge) is Supabase, not Lovable credits.
- **Records:** this report + master Addendum 173 + Build Evidence row (BE371-EXT2) + GOLD unchanged (GPD.16/19 NOT ACCEPTED, 11/22). Backend committed (`1c72772`): `supabase/migrations/mig_411_*.sql` + `supabase/functions/commercial-image-generate/index.ts`. FE in the Lovable project (commit `9e3b3c7`).

**Status:** the unified multi-variant architecture is built, deployed and verified; Creative Studio supports selecting one or multiple genuinely-imported variants with server-side variant validation and asset association, fully backward-compatible with single-variant products. Genuine multi-variant availability awaits future imports; actual commercial generation remains correctly rights-gated. BE371 + BE371-EXT deployments preserved; the outstanding Unit 3.09 signed-in founder sighting continues. BE389/BE369/other pinned assignments not started.
