# BE371 — Unified Supplier Discovery frontend + Creative Studio acceptance

**Executed:** 2026-12-07 · Consolidates the demonstrated Creative Studio visibility gap (Addendum 175) with the pinned Unified Discovery frontend requirement into one coordinated build. Branch `claude/sharp-archimedes-n0l0tl`. Production `https://pulse-implementation.lovable.app`, FE commit `3be9086`, **~4.3 Lovable credits**. Backend `mig_414` applied to prod `nxaunmyihhjixxxljcqt`. **No supplier/market-intelligence API calls, no purchases, no supplier activation, no unauthorized generation.** GOLD GPD grid unchanged (11/22). **Unit 3.09 stays OPEN until the founder's signed-in browser sighting.** BE369/BE389 not started.

---

## 1. Reconciliation (reuse-first; no duplication)

- **BE351 / BE370 / BE371** (nav hide, Create-Ad hide, founder route-guards, commercial-launch restrictions) — in production; untouched.
- **BE371-EXT / EXT2 / EXT2v** — multi-variant architecture (`commerce_product_variants`, `fn_product_variants(_for)`, eligibility validator, variant-aware `commercial-image-generate` v29, auto-ingestion `mig_412`, cross-variant guard `mig_413`) + `CreativeStudioPanel` (FE commit `9e3b3c7`); reused unchanged.
- **BE388 Unified Supplier Architecture** + **migrations 406–413** — supplier-first binding → `commerce_concrete_supplier_resolution` → mig_408 trigger → `fn_materialize_supplier_first_resolution` → mig_412 auto-ingest; reused.
- **Shared Catalogue + My Research** — `ProductsBody`'s `ProductSourceSwitch` (My research = `ProductExplorer`; Shared Catalogue = `SharedCatalogue`); reused, both still work.
- **Pinned "Unified Market/Supplier Discovery" FE requirement** — found **not shipped** to this Lovable project (consistent with the earlier Lovable-credit block). This task delivers it.
- **Addendum 175 + tracker** — the demonstrated blocker (leather patch is a global-tenant, no-market-signal supplier-first candidate → absent from the market-signal-gated Explorer) is resolved here. *Correction to Addendum 175:* `catalogue_source_rights.CJ.display_derived_cleared = true` (the prior note said CJ display rights were not cleared; that was from a query that had errored). CJ supplier **data** display (variant SKUs/attributes) is cleared; this remains a founder-only research projection, not a paying-member catalogue publication.

**Implemented vs missing vs reused:** reader-to-render chain for supplier-first products was the only genuine gap. Everything else was reused.

## 2. Backend — `mig_414` (applied) + founder research projection

- **`fn_supplier_research_products(p_market)`** — the authorized Supplier Discovery reader. `auth.uid()`-scoped, **entitlement-gated**, country-scoped, fail-closed. Returns the caller's OWN supplier-first research products (those with a bound `commerce_concrete_supplier_resolution` **and** ingested `commerce_product_variants` for the market), each classified `SUPPLIER_RESEARCH_CANDIDATE` / `is_market_validated:false`. **No market-intelligence signal is fabricated** — this is a separate lane from the signal-gated `fn_product_explorer`. Revoked from anon; granted authenticated + service_role. Selftest **4/4** (ingest, tenant-scoped selection, tenant isolation, classification).
- **Founder research projection (persisted, idempotent)** — the leather patch (`2f6f6101-…`, CJ `2608261145001630400`, GB, 20 variants) projected into the founder tenant `7c8ddf9d-…` via the proven pathway: a `research_only` `TENANT_PRIVATE` `commerce_products` copy (`7e6ac322-1863-48eb-9410-1e8b665642df`) + bound `EXACT_VARIANT_VERIFIED` concrete resolution + `fn_ingest_supplier_variants_for_resolution` → **20 variants tenant-pure**. NOT published to the Shared Catalogue. Verified: `fn_product_variants_for` → `variant_count:20`; the reader selects it; generation eligibility **fail-closed** (`no_authorised_reference`).

## 3. Frontend — one coordinated build (commit `3be9086`, deployed)

- **`ProductsBody` `ProductSourceSwitch` extended** to three sources: **My research** (market discovery, `ProductExplorer`) · **Shared Catalogue** · **Supplier research** (new). The three panes were factored into an exported `ProductSourcePanes` so the source switch is tested without regressing the others; My research stays mounted, others mount on first visit.
- **`SupplierResearchProducts`** (new) + `useSupplierResearchProducts` hook + `supplier-research-contract.ts` (fail-soft decoder; drops any `is_market_validated` row; treats `{ok:false}` as an honest empty state). Each card: title, a **neutral grey "Supplier research candidate" chip** (not a winner/opportunity style), supplier + supplier product ID, "N imported variants", and **Open** → inline **`CreativeStudioPanel`** (unchanged) for that product. **No supplier images** (text identifiers only). Empty / not-entitled / no-market states are explicit and honest.
- **Distinctions preserved:** supplier research candidate · market-validated product (Explorer) · published Shared Catalogue product · tenant-private research · verified commercial opportunity are all visually and textually distinct; supplier-only candidates are never shown as validated winners.
- **Creative Studio & market-first flows unchanged:** `CreativeStudioPanel`, the market Explorer, Shared Catalogue, Suppliers tab, and the gated generator are untouched.

## 4. Permissions & security (preserved)

- **Founder-only commercial execution:** `CreativeStudioPanel` + generation remain founder-gated (BE346/BE350) and rights-gated (fail-closed; no authorised reference → no generation).
- **Member-facing supplier research** is restricted to authorized data + eligible entitlements: the reader is `auth.uid()`-scoped + entitlement-gated, so a member sees only their own supplier-first products (none today) and never global-tenant records.
- **Tenant + country isolation, Product Asset Lock, variant-specific rights, invitation-only registration, release gates** — all unchanged. No global-tenant record is exposed directly to unauthorized users.

## 5. Verification

- **Full FE suite 1,170/1,170 (131 files), typecheck + production build pass** (new tests: supplier-research cards + chip; not-entitled/empty honest state; decoder drops market-validated items; source-switch keeps My research + catalogue mounted).
- **Backend:** `fn_supplier_research_products_selftest` 4/4; founder projection verified (reader selects it; `variant_count:20`; generation fail-closed). Variant/ingestion + architecture regression suites remain green from BE371-EXT2v (auto-ingestion 4/4, cross-authorization 5/5, product_variants 5/5, adopt-carry 2/2, concrete-identity 29/29).
- **Deploy confirmed:** `is_published=true`, `latest_commit_sha=3be9086`.
- **Not done (honest):** signed-in browser sighting is the founder's acceptance (I cannot authenticate as the founder, no impersonation). No live supplier-research RPC call under a founder session was exercised from a browser.

## 6. Founder acceptance — desktop + mobile

Signed in as **founder** at `https://pulse-implementation.lovable.app`:

**Desktop**
1. Open the **Product Discovery** workspace → **Products** tab (ecommerce workspace).
2. In the source switch (where **My research** / **Shared catalogue** sit), select **Supplier research**.
3. Confirm the **Leather Patch For Sofa Repair Restoration And Touch-up** card appears (GB), with a grey **"Supplier research candidate"** chip, supplier **CJ · 2608261145001630400**, and **"20 imported variants"**. Confirm no product image is shown and no "winner/opportunity" styling.
4. Click **Open** → the inline **Creative Studio** panel lists the **20 supplier variants**; tick one or several eligible variants. Confirm generation stays gated ("a customer-owned or licensed product image is required") — supplier research does not unlock generation.
5. Switch the source back to **My research** and **Shared catalogue** and confirm both are unchanged.
6. As a **non-founder subscriber**, confirm the Supplier research list is empty (no other tenant's records) and Creative Studio generation is not available.

**Mobile** — repeat steps 1–4 at phone width; confirm the source switch, cards, chip and inline Creative Studio variant list render and are usable.

**Acceptance = true** when: the Supplier research source lists the leather patch; Open shows its 20 variants in Creative Studio; generation stays rights-gated; My research / Shared Catalogue unchanged; non-founders see no other tenant's data.

## 7. Records & safety

- **Lovable credits consumed: ~4.3** (one coordinated build; deploy not separately charged).
- **No CJ/provider/market-intelligence calls, no purchases, no supplier activation, no unauthorized image generation, $0 provider spend.**
- Backend: `supabase/migrations/mig_414_be371_supplier_research_products_reader.sql` (applied) + the founder projection data (prod DB). FE commit `3be9086` deployed. Records: this report + master Addendum 176 + Build Evidence row BE371-UNIFIED-FE. GOLD GPD grid unchanged (11/22). **Unit 3.09 OPEN** pending the founder browser sighting. BE369/BE389/other not started.
