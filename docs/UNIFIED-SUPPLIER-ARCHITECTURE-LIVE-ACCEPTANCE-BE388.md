# BE388 — Unified Supplier Architecture: Live Acceptance Execution

**Executed:** 2026-12-06 · Continues BE388-COMPLETION (commit `ba1acb9`, mig_407). Branch `claude/sharp-archimedes-n0l0tl`.
**Founder authorization for this phase:** ≤15 CJ HTTP requests (incl. auth), ≤200 free-quota points, **$0 cash, no paid overage.**
**Restrictions honoured:** reuse-first (no duplicate architecture); provider-neutral (CJ operational; AliExpress/BigBuy preserved, not activated); no image search; no orders; no upgrades/new subscriptions; no weakened security; no founder-attestation bypass; PAL, country + tenant isolation and founder-only controls preserved.
**GPD.16 and GPD.19 remain OPEN (NOT ACCEPTED).** GOLD 11/22 unchanged.

---

## 1. Controlled CJ authorization and per-call enforcement

- Free quota confirmed: account **CJ3989091**, GENERAL tier, 50,000 points/day free pool, **$0 cash**. Endpoint costs: `product/query` 10 pts, `product/stock/queryByVid` 10 pts, `logistic/freightCalculate` free/low; `getAccessToken` free.
- Country budget opened via `fn_provider_budget_open('CJ', founder, 'US', 10, …)` → `48d36c98-adce-4c23-86fe-5978345a4261` (2 h TTL).
- **Enforcement immediately before each call** via `fn_cj_execute_gate` (NOT relying on the n8n structural allowlist alone). The execution audit (`cj_execution_audit`) proves it:

| time (UTC) | method | allowed | reason | budget unit |
|---|---|---|---|---|
| 21:33:14 | freight.calculate | **false** | `cj_live_calls_disabled` (pre-enable) | 0 |
| 21:36:40 | product.query | true | authorized | 1 |
| 21:37:31 | stock.query_by_vid | true | authorized | 1 |
| 21:37:31 | freight.calculate | true | authorized | 1 |

The first row proves the master switch gates genuinely: a founder + allowlisted method was still **denied** before the switch was enabled.

## 2. Live verification — Phone Camera Macro Lens Clip (VIABLE)

- CJ **pid 2053309935553925122**; canonical product **4f6ea36a-9b26-45f8-813f-56af57edf057** (global/seed tenant `00000000-0000-4000-8000-000000000001`).
- `product/query` → single variant **Black**, **SKU CJSY287601001AZ**, **vid 2053309935667171329**, **barcode 8600000754713**; supplier cost **$7**; ingested fresh (catalog + variant_catalog + media).
- `stock/queryByVid` (US) → **IN_STOCK, 90 units** (US warehouse). `freightCalculate` US→US → **$0**.
- Variant designated → `fn_cross_supplier_exact_variant_check` **exact=true** → `fn_resolve_cross_supplier_identity` **bound EXACT_VARIANT_VERIFIED / HIGH** (CJ_NATIVE_NAMESPACE).
- **This is the first in-stock, low-freight, VIABLE exact-variant-verified generic** — a genuine contrast to the leather patch (OUT_OF_STOCK, oversize) and the dash-cam/ski-mask mistakes. Landed **$7**.

## 3. Independent market validation — genuine founder dependency (no spend)

- `research_budget_config`: **enabled = FALSE**, `authorized_market = SG`, `authorized_product_id = NULL`. There is **no enabled, US-authorized** market-intelligence budget.
- Per the directive ("use existing authorized budgets; escalate only if genuinely required") the independent US demand/seller/price validation was **not run** and the budget was **not altered** (no unauthorized spend-authorization). → **opportunity band UNKNOWN**.
- Consequence: the lens clip is **supplier-verified but NOT a market-validated customer opportunity**. The catalogue card honestly shows a null opportunity band. **Escalation:** founder enables `research_budget_config` and authorizes a US product/market budget (or accepts on supplier-verification grounds alone).

## 4. Catalogue publication → browse → adopt (COMPLETED; one defect fixed)

**Defect found and fixed — `mig_409`.** `fn_catalogue_publish` derived the rights key as `upper(coalesce(provider_product_native, source_store))`. A real CJ product carries `source_store = 'cjdropshipping'` → key `CJDROPSHIPPING`, which does **not** match the `catalogue_source_rights` row keyed `CJ`, so publish fail-closed `RIGHTS_NOT_CLEARED` for **every** genuine CJ supplier-first product. Fix: resolve the key through the same canonicaliser the rest of the architecture uses — `fn_supplier_provider_canon` (cjdropshipping→CJ, aliexpress→ALIEXPRESS; non-supplier sources pass through unchanged, e.g. BRIGHTDATA; unknown sources still fail closed). Nothing else changed (display-rights fail-closed gate, image gate, `rights_basis` preserved).

**Exercised on the lens clip (US):**
- `fn_catalogue_publish` → **PUBLISHED**, `platform_catalogue` row **fa0e21bf-989d-44fd-aaae-48bd8177c404**, `source_provider = CJ` (canonical), `rights_basis = DISPLAY_DERIVED_CLEARED`, **`image_state = PENDING_AUTHORIZED_MEDIA`** (CJ `display_cache_images_cleared = FALSE` per register → **no-image research card**; no imagery invented), `opportunity_band = null` (US market unvalidated — honest).
- `fn_catalogue_browse` read-time rights join → **browse_eligible = true**, image shown as `PENDING_AUTHORIZED_MEDIA`.
- `fn_catalogue_adopt` is `auth.uid()` + entitlement gated: returns `unauthenticated` from the no-auth context (gate intact); on success it creates a **TENANT_PRIVATE** working copy owned by the adopter — **tenant isolation preserved, no founder-attestation bypass, no GLOBAL_SAFE grant**.

## 5. Supplier Discovery frontend (reuse; verified in code; signed-in sighting = founder dependency)

The FE **exists and is wired** (no credits spent):
- `ecommerce-workspace.tsx` exposes a **`ProductSourceSwitch`** under Products: "Shared catalogue" / "My research". Selecting "catalogue" mounts **`<SharedCatalogue>`** (`src/components/business-discovery/shared-catalogue.tsx`), which calls the deployed `fn_catalogue_browse_markets` / `fn_catalogue_browse` / `fn_catalogue_adopt` via `platform-catalogue-contract.ts`.
- **No-image research card guaranteed:** `catalogueCoverUrl` returns a photo **only** for `image_state === 'AUTHORIZED'` + https; `PENDING_AUTHORIZED_MEDIA` (the CJ lens clip) → `CatalogueCard` renders the text-first **"Research view — no image yet"** panel. Never invents imagery.
- Score honesty: a numeric opportunity score is shown only with MEDIUM/HIGH confidence (the lens clip's null confidence → no score).
- Read-and-adopt only (no publish/withdraw/admin); responsive 1→4 columns; defensive decoders; unit-tested (`shared-catalogue.test.tsx`); present in the published build (`is_published=true`, last edited 2026-12-01).

**Live signed-in verification is a founder dependency** — this session cannot reach an authenticated workspace (published host proxy-403, preview 401, no credentials). Precise founder browser steps:

> **Desktop + mobile, signed in as an entitled subscriber:**
> 1. Open the app → sign in → go to **Products**.
> 2. Switch the segment from **My research** to **Shared catalogue**.
> 3. Choose market **US**. Confirm the **Phone Camera Macro Lens Clip** card appears as a **"Research view — no image yet"** card (no photo), with no opportunity score (market unvalidated).
> 4. Click **Add to My research** → expect a success toast and the button to read **In My research**.
> 5. Switch back to **My research** → confirm the adopted product is present as your own private copy.
> 6. Confirm the card exposes **no "View Supplier" link** (the lens clip is POTENTIAL_SUPPLIER_NOT_VERIFIED).
> 7. Repeat on a mobile viewport (the grid collapses to one column).

## 6. Fix-to-completion verification

- **mig_408 lifecycle integration (NOT a manual op per product):** trigger `tg_cross_supplier_auto_materialize` on `commerce_cross_supplier_identity` calls `fn_materialize_supplier_first_resolution` on any bound EXACT_VARIANT_VERIFIED/variant_verified change. The lens-clip binding **auto-materialized** the canonical `commerce_concrete_supplier_resolution`: `CONCRETE_RESOLVED / EXACT_VARIANT_VERIFIED / bound`, `selected_sku = CJSY287601001AZ`, `origin = SUPPLIER_FIRST_EXACT_BINDING`.
- **Actual canonical economics output (not merely SKU presence):** `fn_supplier_economics({supplier_cost:7, shipping_cost:0}, 26.32, 'USD')` → landed **$7**, margin **$19.32 / 73.4%**, `landed_basis = RESEARCH_FREIGHT_ESTIMATE`, `market_evidence_state = OBSERVED`. The reference retail $26.32 is a **CJ suggestion, not market-validated**. The customer-facing wrapper `fn_resolve_supplier_economics('4f6ea36a…','US')` is `auth.uid()`-gated and correctly returns `unauthorized` from `execute_sql` (gate intact).
- Supplier state: `fn_product_supplier_state` → **POTENTIAL_SUPPLIER_NOT_VERIFIED / verified_identity_link_pending** — exact identity verified; only the **founder-recorded official URL** is pending (recording stays founder-attestation-gated; NOT spoofed).

## 7. Acceptance and closeout

- **CJ controls closed:** `cj_live_calls_enabled = OFF`; US budget `48d36c98` **deactivated** (3/10 consumed); emergency stop inactive (normal); gate now **re-denies** a founder + allowlisted method (`cj_live_calls_disabled`); `cj_execution_audit` **preserved**. No active CJ budget remains.
- **Reconciliation (this phase):** **5 CJ HTTP requests** (2× `getAccessToken` [free, one per n8n workflow] + `product/query` + `stock/queryByVid` + `freightCalculate`); **~20 free-pool points** (10 + 10 + ~0); **$0 cash; no paid overage.** Within the ≤15 request / ≤200 point authorization.
- **Regression green:** `fn_cj_execute_gate_selftest` 6/6, `fn_product_supplier_state_selftest` 5/5, `fn_supplier_first_resolution_selftest` 2/2.
- **GPD.16 / GPD.19 assessment vs original criteria — both OPEN (NOT ACCEPTED):**
  - **GPD.16** (exact-SKU supplier, stock, variants): materially advanced — the **first viable, in-stock, exact-variant-verified generic** with full canonical economics and lifecycle integration. Still OPEN: the original criterion needs a **founder-verified official URL** and **independent market validation of a customer-discovered product** (the lens clip is supplier-first with band UNKNOWN).
  - **GPD.19** (decision → supplier research → Save/Monitor continuity, verified-supplier-positive): the catalogue publish→browse→adopt pathway and the Supplier Discovery FE are complete, but the **supplier-POSITIVE journey has not fired** for a customer — the lens clip is POTENTIAL (not VERIFIED, URL pending) and the **live signed-in VERIFIED-supplier browser sighting** remains the external dependency.
- **Records:** this report + master Addendum 168 + GOLD GPD.16/19 annotated (OPEN, no duplication) + Build Evidence `BE388-LIVE` + `mig_408`, `mig_409`. **BE389 not started.**

**Remaining founder dependencies (separate from completed engineering):** (1) enable + US-authorize market-intelligence validation; (2) founder-record the official CJ supplier URL (attestation-gated); (3) a live signed-in desktop + mobile sighting of the catalogue/adopt journey and a VERIFIED supplier.
