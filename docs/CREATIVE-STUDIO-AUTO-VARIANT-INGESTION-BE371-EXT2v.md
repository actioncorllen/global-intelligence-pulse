# BE371-EXT2v — Final Automatic Variant Ingestion Verification (Creative Studio)

**Executed:** 2026-12-07 · Extends BE371-EXT2 (multi-variant architecture `mig_411`, `commercial-image-generate` v29, FE commit `9e3b3c7`, Addendum 173). Branch `claude/sharp-archimedes-n0l0tl`.
**Scope:** verify whether genuine supplier variant arrays **automatically** populate `commerce_product_variants`; wire the smallest safe provider-neutral integration where missing; verify end-to-end compatibility on existing payloads/labelled fixtures with **no new provider calls, $0 spend, no Lovable credits, no unauthorized assets**. Additive + backward-compatible. GPD.16/19 stay **OPEN**; GOLD **11/22** unchanged. BE369/BE389/other not started.

---

## 1. Finding — automatic ingestion was genuinely missing

BE371-EXT2 built the multi-variant store (`commerce_product_variants`), readers, validators and the authoritative upsert `fn_record_imported_variant`, but **nothing in the supplier-detail lifecycle called the upsert automatically**. Variants would populate only if a privileged/founder call invoked `fn_record_imported_variant` by hand. The genuine supplier variant arrays already exist in the ingestion contract at `commerce_supplier_products.supplier_enrichment->'variant_catalog'` (entries `{key, sku, vid}`) — e.g. the leather-patch supplier product carries 20 — but they were not being projected into the tenant-scoped variant store on their own.

`fn_record_imported_variant` also carries a founder-only gate, so it is unsuitable as the automatic writer for an entitled **member** adopting a catalogue product.

## 2. Fix — smallest safe provider-neutral wiring (`mig_412`, applied)

Reuses the existing ingestion contract; **no supplier-specific variant architecture**.

- **`fn_ingest_supplier_variants_for_resolution(p_tenant, p_product, p_market)`** — `SECURITY DEFINER`, `search_path=''`. Reads the **bound** `commerce_concrete_supplier_resolution` for the tenant+product+market → resolves the global `commerce_supplier_products.supplier_enrichment->'variant_catalog'` → upserts each `{key,sku,vid}` into `commerce_product_variants` (supplier canonicalised; bound = `sku == selected_sku`; attributes `[key]`; `eligibility_state='PENDING_RIGHTS'`; provenance `AUTO_INGEST_FROM_VARIANT_CATALOG`). `ON CONFLICT (tenant,product,market,supplier,variant_sku) DO UPDATE` → idempotent. Where no catalog exists but a single bound SKU does, a `BOUND_FALLBACK` path records that one variant (existing single-variant products keep working). This is an internal writer with **no founder gate** (it validates product ownership by `p_tenant`), and is revoked from `anon`/`authenticated` (service-role / definer only).
- **`fn_materialize_supplier_first_resolution`** — the existing supplier-first materialiser (fired by trigger `tg_cross_supplier_auto_materialize` on `commerce_cross_supplier_identity`) now, **after** persisting the concrete resolution, calls `fn_ingest_supplier_variants_for_resolution` inside a fail-safe `BEGIN…EXCEPTION WHEN OTHERS THEN NULL;END` block. Variant ingestion can never break resolution/economics.
- **`fn_auto_variant_ingestion_selftest`** — disposable founder-tenant product + 3-variant catalog + bound resolution; asserts 3 ingested, one bound, attrs/ids accurate, idempotent, tenant-isolated; cleans up.

**Lifecycle now:** supplier-first binding (or catalogue adoption carry) → `commerce_cross_supplier_identity` bound EXACT_VARIANT_VERIFIED → trigger → materialiser persists concrete resolution **and auto-ingests variants tenant-pure** → `commerce_product_variants` populated → Creative Studio reader `fn_product_variants` returns them.

## 3. Fix — cross-variant authorization guard (`mig_413`, applied)

The directive requires: *"an authorized reference for one variant cannot authorize another variant incorrectly."* The authorised generative reference (`fn_resolve_authorised_ai_reference`) is resolved at the **product** level, so for a multi-variant product it is ambiguous. `fn_variant_generation_eligibility_for` was hardened (fail-closed) so a product-level reference authorises a specific variant **only** when:
- the product is **single-variant** (the reference unambiguously = its one bound variant), or
- the variant is **explicitly cleared per-variant** (`eligibility_state='ELIGIBLE'`, e.g. a per-variant owned asset recorded via `fn_record_imported_variant`).

For a **multi-variant** product, the bound variant is **not** auto-authorised by the ambiguous product reference → reason `multi_variant_requires_per_variant_rights`. Per-variant clearance of one variant never authorises another. The FE/edge public wrapper `fn_variant_generation_eligibility` delegates to `_for`, so the guard is in force end-to-end. Backward compatibility for single-variant products is preserved (bound + owned reference → eligible).

## 4. End-to-end verification (existing records + explicitly-labelled fixtures; no provider calls; $0)

| # | Directive check | Evidence | Result |
|---|---|---|---|
| a | one product → multiple authoritative variants | `fn_auto_variant_ingestion_selftest` (3 from catalog); **real leather patch** tenant `00000000-…-001`, product `2f6f6101-…`, GB → **20** variants ingested (supplier CJ, bound `CJYD309911501AZ`) | **PASS** |
| b | repeated imports, no duplication | selftest `IDEMPOTENT_NO_DUPLICATION` (rows_after_rerun=3); leather patch re-ingest stays 20 | **PASS** |
| c | supplier identity / VID / SKU / attributes accurate | selftest `ONE_BOUND_ATTRS_AND_IDS_ACCURATE`; `fn_product_variants_selftest` 5/5 | **PASS** |
| d | tenant isolation | selftest `TENANT_ROWS_ISOLATED`; RLS `cpv_tenant_read USING (tenant_id = auth.uid())`; validator `cross_tenant_rejected`; no direct INSERT/UPDATE policy (writes only via definer fns) | **PASS** |
| e | catalogue adoption preserves authorized variant info | `fn_adopt_carry_supplier_binding_selftest` 2/2; code-verified chain adopt → bound cross-identity → trigger → materialiser → **auto-ingest tenant-pure** | **PASS** |
| f | Creative Studio auto-receives imported variants | reader `fn_product_variants(_for)` imported-first (now auto-populated); FE `useProductVariants` deployed (commit `9e3b3c7`) | **PASS** |
| g | a reference for one variant cannot authorize another | `fn_variant_cross_authorization_selftest` **5/5** (single-variant eligible; multi-variant bound blocked; per-variant RED cleared ≠ GOLD authorised) | **PASS** |
| h | generated assets retain selected-variant association | edge registers `p_variant` → `fn_register_generated_commercial_asset` (7-arg); `commerce_generated_assets.variant_sku/variant_id` present | **PASS (code)** — not exercised live (see j) |
| i | existing single-variant products functional | single-variant selftest eligible-with-ref; leather patch `BOUND` fallback; backward-compat preserved | **PASS** |
| j | multiple selected variants processed **individually** by the generation pipeline | edge processes **one variant per invocation**, per-variant server validation (`fn_variant_generation_eligibility_for`, fail-closed) + per-variant association; FE loops one call per selected variant | **ARCHITECTURE PROVEN; live run BLOCKED** (see §5) |

Rights + Product Asset Lock + founder-only creative gate (BE346/BE350) unchanged. Generation stays blocked from uncleared supplier imagery.

## 5. Three honest states

| State | Status |
|---|---|
| **Wiring done** — supplier variant arrays now auto-populate `commerce_product_variants` through the existing ingestion contract; cross-variant authorization fail-closed | **COMPLETE & VERIFIED** (`mig_412`+`mig_413` applied; selftests green; real leather patch 20 variants) |
| **Genuine imported-variant availability** | **1 real multi-variant product today** (leather patch, 20 variants, GB). Others populate automatically as supplier-first bindings / adoptions materialise. |
| **Actual commercial multi-variant generation** | **BLOCKED by rights + no-spend directive.** No current product has a customer-owned/licensed authorised reference, so every variant fail-closes; a live generation run would also spend provider credits (forbidden here). The individual-per-variant processing path is architecturally proven, but **no generated multi-variant image was produced** — not claimed. |

## 6. Regression (all green, $0, no provider calls)

Variant/ingestion: `fn_auto_variant_ingestion_selftest` 4/4 · `fn_variant_cross_authorization_selftest` 5/5 · `fn_product_variants_selftest` 5/5 · `fn_adopt_carry_supplier_binding_selftest` 2/2.
Architecture: `fn_product_supplier_state_selftest` ok · `fn_supplier_first_resolution_selftest` ok · `fn_cj_execute_gate_selftest` ok (`cj_live_calls_disabled`) · `fn_concrete_identity_product_native_selftest` 29/29 · `fn_cross_supplier_identity_selftest` ok.

## 7. Founder signed-in acceptance (desktop + mobile)

Production `https://pulse-implementation.lovable.app`, signed in as **founder**. No backend action required by the founder; these confirm the automatic behaviour.

**Desktop**
1. Open **Products → the leather-patch product → Creative Studio** (GB). The **Supplier variants** section lists **multiple variants automatically** (no manual import step) — each with variant SKU, supplier + supplier product ID, attributes, Bound tag on the bound variant, and an eligibility badge.
2. Confirm every variant shows **Rights pending / not eligible** (no customer-owned or licensed reference exists) — supplier import does **not** unlock generation.
3. Open a known **single-variant** product (e.g. the lens clip) → exactly one pre-selected variant, unchanged from before (backward compatible).
4. Tick several variants → the "Each selected eligible variant generates separately" note appears; confirm generation stays gated ("a customer-owned or licensed product image is required").
5. As a **non-founder subscriber**, confirm Creative Studio does not appear at all.

**Mobile** — repeat steps 1–4 at phone width; confirm the variant list, badges and gating render and the layout is usable.

**Acceptance = true** when: the variant list populates automatically; badges read rights-pending; single-variant products are unchanged; generation stays rights-gated; non-founders see no Creative Studio.

## 8. Records & safety

- **No CJ / provider calls, no credit spend, $0. No Lovable credits** (pure backend; the FE reader deployed in BE371-EXT2 already consumes `fn_product_variants`, which now auto-populates — no FE defect demonstrated, no FE change). **No unauthorized commercial assets generated.**
- **Backend (this task):** `supabase/migrations/mig_412_be371ext2v_auto_variant_ingestion.sql`, `supabase/migrations/mig_413_be371ext2v_cross_variant_authorization_guard.sql` (both applied to prod `nxaunmyihhjixxxljcqt`).
- **Records:** this report + master Addendum 174 + Build Evidence row BE371-EXT2v. GOLD GPD grid unchanged (GPD.16/19 OPEN; 11/22). BE369/BE389/other not started.

**Status:** automatic supplier-variant ingestion is wired through the existing provider-neutral contract and verified on real data and fixtures; cross-variant authorization is fail-closed and proven; all backward-compat and regression suites are green. Genuine multi-variant availability grows automatically as bindings/adoptions materialise; actual commercial generation remains correctly rights-gated and was not exercised (no spend, no owned reference).
