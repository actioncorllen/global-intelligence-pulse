# BE673 — Shopify-Connected AI Ecommerce Builder Strategy (zero-expenditure reconciliation + plan)

**Date:** 2026-12-21 · **Status:** PREPARATION ONLY — **no Shopify subscription / paid app / premium theme / live retail payment / paid provider call / Lovable expenditure.** All **13 Lovable credits preserved.** GOLD 11/22 unchanged.
**Supersedes:** BE672's "native public-render path first." The revised architecture makes **Shopify the ecommerce design/render/host/retail/checkout platform** and **Strateloq the connected AI intelligence, design-automation and commercial-optimization engine.** The native storefront runtime (BE672, verified green in F1) is **preserved for future use**, not deleted.
**Network note:** shopify.dev is not reachable from this environment (allowlist), so exact current API limits/pricing below are from established Shopify platform knowledge and **must be confirmed on shopify.dev at implementation** (flagged inline).

---

## 1. Revised architecture — division of responsibility
| Concern | Owner |
|---|---|
| Storefront rendering, hosting, CDN, theme runtime | **Shopify** |
| Cart, checkout, payments, taxes, shipping | **Shopify** (no duplicate build) |
| Inventory, orders, fulfilment, customer accounts | **Shopify** |
| Product/variant/collection/page data of record | **Shopify** (Strateloq writes via API, draft-first) |
| Product & market intelligence, discovery, supplier/profitability | **Strateloq** |
| Conversion-design intelligence (families/sections/heroes/selection) | **Strateloq** |
| Premium copy + creative (Creative Studio, Product-in-Action media) | **Strateloq** |
| Theme/section generation + customisation → pushed to Shopify | **Strateloq → Shopify** |
| Performance/profitability optimisation loop | **Strateloq** (ingests Shopify orders/analytics) |
| SaaS subscription billing | **Strateloq (Stripe)** — kept **separate** from Shopify retail transactions |

Strateloq remains the **source of truth for design intent + intelligence**; Shopify is the **system of record for commerce + the renderer/host**.

## 2. What already exists — REUSE (do not rebuild)
**Design + intelligence engine (BE672, 65/65 self-tests, F1-verified live):** 8 conversion template families, 22-section registry, 7 hero variants, `fn_select_conversion_template` (deterministic, evidence-gated, inputs incl. **country + audience/demographic**), `fn_generate_storefront_runtime`, `fn_resolve_merchant_theme`, content generation (`fn_generate_page_copy`, `fn_product_page_strategy`), asset/claim safety + **Product Asset Lock**, localized pricing/FX + honest economics, founder-only + tenant isolation, supplier + profitability intelligence, Creative Studio + Product-in-Action (founder-only creative/media as asset source).
**Shopify connection + routing layer (scaffolded):**
- `commerce_store_connections` — full model: provider, store_domain, store_identifier, connection_state, **granted_scopes**, **provider_metadata**, **oauth_state**, **secret_ref** (server-side token), connected_at, last_sync_at.
- `fn_store_connection_initiate` (founder-only; SHOPIFY/WOOCOMMERCE/EXTERNAL_STORE; generates oauth_state; checks `server_integration_config` for app creds) · `fn_store_connection_status` · `fn_store_connection_disconnect`.
- `fn_set_ecommerce_destination` + `commerce_destination_choice` (per-user EXISTING_STORE vs PULSE_STORE) · `fn_storefront_set_destination` (per-page; SHOPIFY requires a CONNECTED connection) · `fn_cb_validate_destination`.
- `fn_commerce_destination_router` → for EXISTING_STORE (CONNECTED) builds a **complete handoff payload**: product page model + `existing_store_product_handoff` (product_id, market, price/currency, landed cost, delivery evidence, supplier reference, provenance) + `fn_ad_studio_handoff` + `fn_conversion_identity`; **DRAFT-first, never auto-overwrites a merchant product.**

## 3. What is MISSING — the Shopify execution layer (genuine gaps)
Nothing currently **calls Shopify**. The handoff payload is produced but not executed. Genuine net-new units:
1. **Shopify app credential + secure connection.** No `shopify_oauth` key in `server_integration_config` (confirmed empty) and **no `store-oauth` edge function exists** (the flow references `AUTHORIZE_VIA_EDGE`). Needs either (a) a **founder-owned custom app** Admin API token (recommended — simplest, see §4) or (b) a public-app OAuth edge.
2. **Shopify Admin API client** (edge function) — authenticated writes/reads.
3. **Product + variant creation/update** (draft-first) from the canonical model.
4. **Media (image/video) upload** via staged uploads/Files API, **rights-gated by Product Asset Lock**.
5. **Theme generation + customisation adapter** — map 22-section registry/8 families/7 heroes → **Online Store 2.0 JSON templates + Liquid sections + `settings_schema.json`** (the premium-design core).
6. **Collections + pages + multi-page site + navigation** mapping.
7. **Localized pricing + markets** → Shopify Markets / price lists.
8. **Preview / approve / publish / rollback** mapped to Shopify (unpublished theme preview → publish; product DRAFT→ACTIVE; theme-version rollback).
9. **Checkout/inventory/orders:** none to build — **use Shopify**; add read/webhook ingest only.
10. **Performance/profitability feedback** — ingest Shopify orders/analytics (webhooks + Admin API) → Strateloq Phase 14/15 learning loop.

## 4. Official Shopify mechanisms + recommended path (verify on shopify.dev)
**Recommended for a founder-owned single store: a Shopify custom app** (admin → Settings → Apps → Develop apps) issuing an **Admin API access token**. This avoids full public-app OAuth *and* the public-app theme-access restrictions (custom apps on the merchant's own store may hold `write_themes`). The existing `store-oauth`/OAuth-edge gap can be **deferred** for v1 by storing the custom-app admin token in Vault (`secret_ref`); the public-app OAuth path remains the future multi-merchant option.

1. **Connection:** custom-app Admin API token (store server-side in Vault via `secret_ref`); or OAuth 2.0 public app for multi-store later.
2. **Product/variant:** Admin GraphQL `productSet`/`productCreate` + `productVariantsBulkCreate`.
3. **Media:** `stagedUploadsCreate` → upload → `productCreateMedia`/Files API (image + video).
4. **Theme generation:** Online Store 2.0 — push `templates/*.json`, `sections/*.liquid`, `config/settings_schema.json`/`settings_data.json` via the Theme/Asset API (or GraphQL `themeFilesUpsert`). Generate on a clean base (e.g. Dawn) or a custom theme — **distinctive per product/family, not recoloured**.
5. **Liquid sections/settings:** our 22 section types become a reusable **Liquid section library** + JSON templates per family; merchant theming → section settings/CSS variables.
6. **Pages/collections/multi-page:** `collectionCreate`, Online Store `pageCreate`; **navigation menus are only partially API-managed** (known Shopify limitation — may need a theme-level nav or manual step; flag).
7. **Localized pricing:** Shopify **Markets** + price lists; currency per market (maps from our FX/economics).
8. **Preview/approve/publish/rollback:** build an **unpublished theme** (duplicate), push assets, preview, then `themePublish`; rollback = re-publish the prior theme version; products DRAFT↔ACTIVE.
9. **Checkout/inventory/orders:** Shopify-native; Strateloq only **reads** (orders, inventory) via Admin API + webhooks.
10. **Performance feedback:** Shopify webhooks (orders/create etc.) + Admin analytics → Strateloq performance/profitability tables.

**Required scopes (custom app):** `write_products`, `write_inventory`, `read/write_files`, `write_themes` (+`read_themes`), `write_publications`, `write_content` (pages/blogs), `read_orders`, `read_markets`/`write_markets` (if managing markets), `read_analytics`. Confirm exact scope names + any Protected Customer Data approval on shopify.dev.

## 5. Costs (ALL to confirm on shopify.dev — none authorized now)
- **Shopify Partner account:** free. **Development store:** free (build/test; cannot take real public orders; test orders only).
- **Custom app on own store:** free; Admin API token; no app-store listing/review needed.
- **Live retail store:** a paid Shopify plan (e.g. Basic) — **NOT authorized now**; required only to transact real orders.
- **Premium themes:** **not required** — we generate our own OS2.0 sections/themes; no premium-theme purchase.
- **No paid apps, no payment activation, no provider calls** in this phase.

## 6. Premium visual benchmark
**Received:** the **Vella Botanical Skincare** mockup (both attachments were Vella). It is a premium multi-product **home page**: announcement/trust bar + currency selector, cinematic hero (headline + dual CTA + trust icons + lifestyle image), "Our Bestsellers" product grid (badge/title/desc/price/rating/CTA), "Powered by Nature" ingredient feature-grid, 4-step "Daily Routine" how-it-works, testimonials, newsletter footer — which maps directly onto the 22-section registry (HERO, PRODUCT grid, FEATURE_GRID, HOW_IT_WORKS, SOCIAL_EVIDENCE, TRUST, FINAL_CTA/newsletter) and confirms the **multi-page "website" (home + collections + product)** requirement.
**Not received this message:** the **Onxen Mini Projector** and **Kimi K3** mockups (both provided images were Vella) — founder to share to lock all three as permanent benchmarks.
**Compliance:** the mockups' reviews, ratings, prices, specs and promises are **illustrative**. Generated Shopify sites must keep the existing **evidence-safety** behaviour: no fabricated reviews/ratings/testimonials/prices/claims — sections **hide/degrade** when evidence is absent; Product Asset Lock + rights-gating on all media; no unauthorized marketplace imagery.

## 7. Implementation sequence (zero-Lovable-credit, backend-first; for authorization)
Each unit is backend/edge (0 Lovable credits) unless noted; **nothing dispatched**.
- **S0 — Connect (founder action + backend):** founder creates a custom app on their own Shopify store (free) and provides the Admin API token; store it server-side (`server_integration_config`/Vault); mark the connection CONNECTED with granted_scopes. Acceptance: `fn_store_connection_status` shows CONNECTED; a read-only Admin API probe (shop info) succeeds.
- **S1 — Admin API client edge function + product push (draft-first).** Consume the existing `existing_store_product_handoff` payload → create a DRAFT product + variant + rights-safe media. Acceptance: one product appears in the store as DRAFT with correct title/price/currency and an authorized image; never overwrites existing products.
- **S2 — Theme/section adapter (premium design core).** 22-section registry/families → OS2.0 Liquid sections + JSON templates + settings; push to an **unpublished** theme. Acceptance: a Vella-grade home + product template renders on the preview theme for one family; distinctive, not recoloured; mobile-first; claim-safe.
- **S3 — Collections, pages, multi-page + localized markets/pricing.** Acceptance: a navigable multi-page site on the preview theme with correct market pricing.
- **S4 — Preview / approve / publish / rollback.** Acceptance: founder previews unpublished theme + draft product, approves → theme publish + product ACTIVE; rollback restores prior theme + product DRAFT.
- **S5 — Orders/analytics ingest → performance loop.** Read-only Shopify webhooks/Admin analytics → Phase 14/15 (template dimensions). Acceptance: a test order flows into a Strateloq performance record (BEST_FIT, never PROVEN) with tenant isolation.
- **Deferred:** the native public-render content-type defect (BE672) — **does not block Shopify** (Shopify hosts/renders); native runtime preserved for future.

## 8. Guardrails / non-goals
Zero expenditure now. No Shopify subscription/app/theme purchase, no live payment activation, no paid provider calls, no Lovable dispatch — all await explicit founder authorization per unit. Do **not** build duplicate checkout/cart/hosting/order-management. Keep ecommerce creation **founder-only**; keep Strateloq SaaS billing **separate** from Shopify retail. Preserve Product Asset Lock, evidence-safety (no fabricated reviews/prices/claims), tenant isolation. Preserve the native storefront architecture for future use. GOLD 11/22 unchanged (infrastructure, not a GPD unit). No duplicate builds — this extends the existing connection/routing/engine layers.

## 9. Open founder decisions
1. Shopify path: **custom app on your own store** (recommended, simplest, free) vs public OAuth app (multi-store, more build).
2. Which store to connect first (a **free development store** for build/acceptance; a paid plan only when transacting real orders).
3. Share the **Onxen** + **Kimi K3** benchmarks.
4. Authorize S0 (connect) + S1 (draft product push) as the first zero-cost increment, or review this plan first.
