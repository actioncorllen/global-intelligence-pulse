# Product Asset Lock — Usage-Context Permission Model

**Date:** 2026-12-30 · **Authority:** founder instruction (distinguish supplier research permissions from merchant-specific commercial asset permissions across Product Discovery, Store Creation, Creative Ad Studio; founder-owned store assessed separately from subscriber stores; PAL enforces independently incl. tenant isolation, provenance, permitted usage; reconcile + reuse existing before changes; CJ 22 Nov 2026 as supporting evidence, not blanket authorization; test positive + negative; no duplicate dev / fabricated permissions / spend / deploy).

## Reconcile-and-reuse (what already existed — not rebuilt)
- **`fn_asset_use_eligibility`** — canonical per-asset PAL engine: tenant isolation (`cross_tenant_rejected`), origin class via `fn_asset_rights_class`, and an independent **uses matrix** (`research_display`, `commercial_advertising`, `derivative_creation`, `ai_input`, `video_production`, `customer_download`, `subscriber_export`).
- **`fn_cj_image_display_classification`** — per-image evidence ranked by specificity (image > product > supplier > provider); research-display centric; revoked ignored; expiry voids.
- **`fn_asset_rights_class`** — maps rights_state/provider → class (CUSTOMER_OWNED / EXPLICITLY_LICENSED / SUPPLIER_AUTHORIZED / AUTHORIZED_FOR_AI_REFERENCE / RESEARCH_REFERENCE_ONLY / …).
- **`fn_resolve_storefront_assets`** — Store Creation candidate resolver (admits SUPPLIER_PROVIDED/LICENSED/OWNED; rejects reference/marketplace/unknown/sourcing).
- **`fn_commercial_generated_asset_use` / `fn_product_commercial_asset_readiness`** — Creative/commercial asset gates.
- **Merchant ownership:** `commerce_hosted_stores.user_id` (owner), `commerce_store_connections` (Shopify/TikTok etc.), `commerce_store_projects.user_id`. **Rights registries:** `catalogue_source_rights` (source/provider), `commerce_supplier_image_rights` (per-image).

## The three usage contexts (now explicit + independent)
| Context | Engine use | Rule |
|---|---|---|
| **1. Product Discovery** (SaaS research) | `research_display` | Provider research/display permission (e.g. CJ 22 Nov `display_derived_cleared`). Never upgraded to storefront/commercial. |
| **2. Store Creation** (own-store retail) | **`storefront_display`** (added, mig_589) | Owned/licensed **OR** a per-image **own-store clearance** (DISPLAY_AUTHORISED, scope `{storefront:true}`, image/product-specific, unrevoked). CJ's general own-store permission alone is **not** individual authorisation. |
| **3. Creative Ad Studio** (advertising) | `commercial_advertising` + `derivative_creation` + `ai_input` + `video_production` | Owned/licensed **OR** per-image evidence with the stronger **advertising + modification** scope. Strictly more than storefront display. |

Independence is enforced and tested: a storefront clearance does **not** grant advertising; analyse-cleared never implies ai_input; research/marketplace/bare-supplier is never upgraded.

## Founder-owned store vs subscriber stores (context 4)
`fn_asset_use_eligibility` resolves per the caller's tenant (`commerce_products.user_id = auth.uid()`; cross-tenant → rejected). The founder-owned store is the founder's tenant; subscriber stores are each subscriber's tenant, evaluated by the same engine against their own products. A per-image clearance certifies the **image** (IP-clean + CJ own-store permission); **merchant eligibility** (owns the store + the product) is the per-tenant check. The founder-only storefront preview (`fn_storefront_preview_contract`) is founder-gated and owner-isolated. (Future hardening if subscriber Pulse-hosted stores are enabled: add a tenant column to `commerce_supplier_image_rights` so each merchant records its own per-image verification; documented, not required for the founder demo.)

## CJ 22 Nov 2026 as supporting evidence (not blanket)
Own-store use is generally permitted for selling the corresponding product on your own store; SaaS use is not auto-licensed; **CJ issues no licence letters**; per-image copyright/brand verification is required. Encoded as: the **recorder** (`fn_record_verified_product_image_clearance`) demands per-image evidence (`copyright_verified`, `brand_verified`, `basis`, `verified_by`, `verified_on`) and writes a product-specific, own-merchant-scoped `DISPLAY_AUTHORISED` row — never a blanket grant.

## Changes this iteration (reconcile, not duplicate)
- **mig_589:** add `storefront_display` to `fn_asset_use_eligibility` (direct per-image own-store clearance check; research classifier untouched).
- **mig_590:** align `fn_record_verified_product_image_clearance` to the canonical `DISPLAY_AUTHORISED` + jsonb-scope convention (retires the earlier `ALLOW` convention); point `fn_storefront_preview_contract.display_authorized` at `fn_asset_use_eligibility.storefront_display` (one source of truth); update the contract selftest; add `fn_pal_usage_context_selftest`.

## Tests (positive + negative) — all green
- **`fn_pal_usage_context_selftest`: pass 11/11** — negative (uncleared supplier image → storefront/advertising/research denied), owned-lane (all allowed), guard (`product_not_found`), positive storefront (cleared → storefront allowed, **advertising still denied** = independence), advertising-scoped clearance grants advertising. Fixtures rolled back; **`commerce_supplier_image_rights` unchanged (0 rows)**.
- **`fn_asset_use_eligibility_selftest`: 11/11** (now exercises `storefront_display`; no regression). **`fn_cj_image_rights_selftest`: 8/8** (untouched). **`fn_storefront_preview_contract_selftest`: pass**; dash cam `assets_display_authorized = 0` (no clearance recorded).

## Eligible product for the premium storefront + advertising demonstration
- **Store Creation demo:** **3-Channel Dash Cam** (`page ae458526`, US) — non-branded, complete claim-safe page, 8 supplier images. `storefront_display` currently denied (no per-image clearance) — unblocks when the founder records a per-image own-store clearance (`fn_record_verified_product_image_clearance`) or uploads owned photos (FIRST_PARTY_OWNED).
- **Creative Ad Studio demo:** the same product requires the **stronger commercial advertising + modification** rights, which are not present. Options: record advertising-scoped per-image clearance (if the founder verifies advertising + modification rights), use founder-owned imagery, or authorized paid generation (not authorized). Honest: advertising-context assets are not yet available for any product.

## Controls
No fabricated permissions (registry still 0 rows); no blanket permission; no duplicate development (reused the canonical engine + registries); PAL strengthened (new context + independence tests); tenant isolation + provenance preserved; no paid generation; no production deployment; nothing published. GOLD 11/22 unchanged.
