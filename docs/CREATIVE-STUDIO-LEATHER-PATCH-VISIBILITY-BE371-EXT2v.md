# BE371-EXT2v — Leather-patch Creative Studio visibility: diagnosis + authorized resolution

**Executed:** 2026-12-07 · Founder browser acceptance found the UK Product Explorer shows only the 10 Kalodata products; the leather patch (20 imported variants) is not visible, blocking the multi-variant Creative Studio sighting. Branch `claude/sharp-archimedes-n0l0tl`. **No CJ/provider calls, no Lovable credits, no assets, $0, nothing persisted. Unit 3.09 stays OPEN.**

---

## 1. Exact reason (diagnosis) — not a variant-ingestion bug

Full lifecycle trace of `2f6f6101-f64e-4217-9e76-598d641483d6` (CJ `2608261145001630400`, GB):

| Stage | State | Evidence |
|---|---|---|
| Canonical product identity | **Present, but owned by the GLOBAL/platform tenant** `00000000-0000-4000-8000-000000000001` | `product_role=candidate`, `visibility=GLOBAL_SAFE`, `source_store=cjdropshipping` |
| Concrete supplier resolution | Present, **global tenant**, GB, **bound**, SKU `CJYD309911501AZ` | 1 row under global tenant |
| 20 imported variants | Present, **global tenant**, GB, supplier `CJ`, 1 bound | `commerce_product_variants` 20 rows, all tenant `00000000-…-001` |
| Founder-tenant projection | **NONE** | founder tenant `7c8ddf9d-…` owns 0 rows of this product; `fn_project_discovered_candidates` only acts on products the tenant already owns (`cp.user_id=p_tenant`) |
| Shared-catalogue publication | **NONE, and blocked** | `platform_catalogue` has no row; `catalogue_source_rights` has **no cleared CJ display row** → `fn_catalogue_publish`/`fn_catalogue_adopt` fail-closed (`not_published_or_rights_not_cleared`) |
| Catalogue adoption | **NONE** | no founder-tenant adopted copy |
| My Research / Saved | Not reachable | the Saved panel reads back from `fn_product_explorer` results; a product absent from those results cannot open its detail |
| Product Explorer visibility | **Absent — by design** | see below |
| Product drawer + Creative Studio | **Unreachable for this product** | the multi-variant panel lives only in the Explorer detail (see §2) |

**Root cause:** the founder's Product Explorer (`fn_product_explorer`, `pulse_product_explorer_v5`) is **doubly scoped**: (1) `cp.user_id = auth.uid()` (the founder tenant), and (2) it surfaces only products that carry a **market-intelligence signal** for the selected market — `COMMERCE_PRODUCT_NATIVE` (Kalodata/FastMoss) or released DataForSEO-merchant `MARKETPLACE_ACTIVITY`. The leather patch is a **CJ supplier-first candidate owned by the global tenant with no GB market-intelligence signal**, so it satisfies neither scope → it correctly does not appear in the UK Product Explorer (which showed the 10 Kalodata GB products). This is tenant + signal isolation working as designed, **not** a variant bug and **not** an ingestion failure.

## 2. Where the multi-variant panel actually lives (frontend trace)

- The multi-variant **supplier-variants list** is `CreativeStudioPanel` (`useProductVariants` → `fn_product_variants`). It is rendered **only inside the Product Explorer product detail** — `src/components/business-discovery/product-explorer.tsx` line 1209, `productId={item.productId}` where `item` is a row from the `fn_product_explorer` result (`onOpen((it)=>setSelected(it))`).
- The standalone founder route `/workspace_/creative` (`workspace_.creative.tsx`, `FounderGuard`) is the **"Create an ad"** format/platform/generate page. It reads `productId` from the URL and calls `fetchProductCardAuthority`; it does **not** render the supplier-variants list.
- There is **no** supplier-first / "Supplier Discovery" surface in the deployed FE, and the Saved view reads back from the same `fn_product_explorer` results.

**Consequence:** the 20-variant panel can be reached only for products that appear in the signal-gated, tenant-scoped Explorer result. The leather patch cannot. (Separately: the 10 Kalodata products that *do* appear carry no supplier binding — the founder tenant has 0 bound resolutions and 0 variant rows — so the supplier-variants section currently shows nothing on any founder-visible product either.)

## 3. Backend-to-reader pathway — PROVEN (zero persistence)

A transient, rolled-back test projected the leather patch into the founder tenant (a research copy + a bound concrete resolution reusing the **shared** CJ supplier product's existing 20-entry `variant_catalog`), ran the existing mig_412 auto-ingester, and read it back through exactly the reader Creative Studio consumes:

- `commerce_product_variants` for the founder tenant: **20 rows, 20 distinct SKUs, 1 bound**.
- `fn_product_variants_for(founder, copy, GB)` → **`variant_count: 20`**, 20-element `variants` array, `has_authorised_reference` **fail-closed** (generation stays rights-gated).
- The whole test was rolled back via `RAISE`; post-check confirms the founder tenant still has **0 variant rows, 0 proof products** — nothing persisted.

So the backend is ready: the moment the leather patch exists in the founder tenant **and** a founder surface can open its Creative Studio panel, the 20 variants display. The sole remaining gap is the **frontend entry point** (plus the CJ display-rights gate for the publication route).

## 4. Resolution options (honest, rights-respecting)

| Option | Viable now? | Why |
|---|---|---|
| **A. Catalogue publish → adopt** | **No** | `catalogue_source_rights` has no cleared CJ display row → publish/adopt fail-closed (external rights dependency). Even if cleared, an adopted `TENANT_PRIVATE` copy still carries **no market signal**, so it still would not surface in the signal-gated Explorer. Does not solve visibility. |
| **B. Attach a GB market signal to a founder copy** | **Forbidden** | Would fabricate market evidence for a CJ supplier-first product. Violates honest stock/supplier/profitability classifications. Not done. |
| **C. Smallest founder-only FE entry to the multi-variant panel** | **Yes, with authorization** | Render `CreativeStudioPanel` for a chosen product independent of the signal-gated Explorer — e.g. on the existing `FounderGuard`-protected `/workspace_/creative` route when a `productId` is supplied, or a founder-only "supplier-bound research products" list. This is a genuine frontend wiring gap; fixing it is a **Lovable credit spend** and therefore needs founder authorization per the directive. |

Backend prerequisite for Option C (ready to apply on your word): create the founder-tenant **research projection** of the leather patch via the established founder-only research pathway (reuse of the Unified Supplier Architecture; a `research_only` `TENANT_PRIVATE` copy + bound resolution; auto-ingest the 20 variants tenant-pure). This publishes nothing, displays no CJ imagery (the variant list is text SKUs/attributes), keeps generation rights-gated, and preserves tenant + country isolation. Proven in §3 to yield 20.

## 5. Founder acceptance status

- **Not completable in the current FE** without Option C. There is no existing authorized founder surface that opens the multi-variant panel for a product outside the signal-gated Explorer, and the leather patch cannot legitimately enter that Explorer.
- **Authorization requested (one decision):** approve the smallest founder-only FE entry (Option C) + the founder-tenant research projection. On approval I will (1) apply the backend projection (proven to yield 20), (2) make the minimal FE change to open `CreativeStudioPanel` for the leather patch by id behind `FounderGuard`, and (3) provide exact desktop + mobile steps to inspect the 20 variants and confirm generation stays rights-gated.
- **If instead the publication route is preferred:** clear CJ display rights (`catalogue_source_rights`) — external legal dependency — and note Option A's Explorer-signal limitation still applies, so Option C's FE entry is required regardless.

## 6. Records & safety

- **No code shipped, nothing persisted, $0, no Lovable credits, no CJ/provider calls, no assets, no replacement-product discovery.** mig_411–413 not repeated. GPD grid unchanged (GOLD 11/22). **Unit 3.09 remains OPEN** pending the Option C authorization + browser sighting.
- Records: this report + master Addendum 175 + Build Evidence row BE371-EXT2v-vis.
