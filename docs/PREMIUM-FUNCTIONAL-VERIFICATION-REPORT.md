# Strateloq — Premium Functional Verification Report + Costed Plan

**Date:** 2026-12-30 · Branch `claude/sharp-archimedes-n0l0tl`. Verification of existing implementations (not "exists = complete"). **No founder acceptance claimed. No spend, no publish, no paid generation, nothing to production beyond the authorized founder-only preview endpoint.**

## §1 Secure preview authorization — DONE + verified
- **`storefront-preview` edge function deployed** (ACTIVE, `verify_jwt=true`). Returns the live render contract (JSON) from `fn_storefront_preview_contract`. Read-only; anon key + caller JWT only (never service-role).
- **Auth/isolation verified:** no-auth → **HTTP 401** (gateway); anon JWT → **permission denied** (DB grant excludes anon — defense in depth); authenticated non-founder → `forbidden_founder_only` (selftest); founder → ok. Owner isolation: a bogus/foreign page → `not_found_or_not_owned`; `fn_pal_usage_context_selftest` proves cross-tenant + cross-merchant denial. Regression guard: `fn_storefront_preview_contract_selftest` pass.
- **Artifact v2 updated** (founder-only private preview) — live-contract provenance + rights-gated images (0/8 authorized → labelled placeholders). No public publish, no live checkout, no production release, no paid generation.

## §2 Functional verification (existing implementations, real founder product = 3-Channel Dash Cam, US)
| Capability | Status | Evidence |
|---|---|---|
| Automated brand/theme selection | **Verified** | `fn_resolve_merchant_theme`; `fn_storefront_branding_selftest` **8/8** |
| 3 materially-different premium designs | **Verified (renderer)** | Minimalist/Conversion/Technology in the preview artifact; distinct typography/colour/composition |
| Product-specific colours & typography | **Verified** | per-design tokens + live theme editor in the artifact; brand tokens in the contract |
| Intelligent template selection | **Verified** | `fn_select_conversion_template` → FEATURE_TECHNOLOGY BEST_FIT, deterministic, versioned (runtime selftest pure cases pass) |
| Homepage / collection / product pages | **Partial** | product page fully generated (page_model + preview contract); homepage/collection are single-product sparse (1 hosted store, 1 product) — multi-page needs more catalogue |
| Gallery interaction | **Verified** | gallery + thumbnail switching in the artifact |
| Genuine variant selection | **Correct (none bound)** | `commerce_product_variants`=0 for this product → selector hidden (not fabricated); engine surfaces genuine bound variants when present |
| Localized currency / market info | **Verified** | page_model `display_currency`=USD, market US, shipping (USPS 3–7d estimate); `fn_storefront_change_country` present |
| Cart & test-checkout | **Verified (test state)** | artifact cart works; checkout `CHECKOUT_NOT_CONFIGURED` → disabled test state (honest) |
| Store editing & regeneration | **Verified (owner-isolated)** | `fn_storefront_transition_state` + page strategy/copy regeneration; owner-gated |
| Desktop/tablet/mobile responsive | **Verified** | artifact renders at 1440/834/390 |
| Product → store → Creative workflow | **Verified (wiring)** | `fn_storefront_ad_addressable`, `fn_marketing_director_to_creative_request`, `fn_ad_studio_build_brief` |
| **Publish pipeline (real product)** | **Verified** | `fn_storefront_publish_context`(dash cam) → `publish_ready=true`, all 5 required dimensions PASS, no blockers, UNPUBLISHED |

**Storefront selftest finding (diagnosed, not a product defect):** `fn_storefront_runtime/publish/publish_lifecycle` selftests report failures **only** as `DENIED_CROSS_TENANT` (+ cascading NOT_FOUND/null). Root cause: the harness builds fixtures under a **random** tenant (`gen_random_uuid()`) and never impersonates it before calling owner-isolated functions — so the ownership guard correctly denies. The pure-logic cases (eligibility gating, template selection) and the real-product read-only pipeline (publish_context, preview contract) pass; `fn_storefront_branding_selftest` 8/8 and `fn_storefront_publish_ux_selftest` 8/8 pass. **The isolation firing is the §2 requirement working.** Recommended (test-only) follow-up: add a positive end-to-end lifecycle selftest that owns its fixtures under the caller and rolls back (documented; not a product change).

**Reconciliation note (go-live hardening):** publish-readiness asset check uses `fn_resolve_storefront_assets` (admits `SUPPLIER_PROVIDED`) — more permissive than the preview's per-image `storefront_display` clearance gate (mig_589/591). Since publishing is founder-gated and nothing is published, this is not an active exposure, but **actual go-live should require the per-image clearance**, not bare `SUPPLIER_PROVIDED`. Recommended, not changed now (publish is blocked pending approval).

## §3 Shopify capability verification
- **Implemented:** connection management (`fn_store_connection_initiate` / `_status` / `_disconnect`), tables `commerce_store_connections` / `commerce_hosted_stores` / `commerce_store_projects`. 0 live connections.
- **NOT implemented (verified absent — 0 functions):** product mapping, variant synchronization, inventory synchronization, pricing updates, sync-time media-rights enforcement, publication controls, duplicate-product prevention.
- **Smallest plan (no OAuth / no subscription):** build backend sync functions reusing the canonical contract — `fn_shopify_product_map` (page_model→Shopify product+variants, media gated by `fn_asset_use_eligibility`), `fn_shopify_sync_inventory`, `fn_shopify_sync_price`, `fn_shopify_publish_controls`, `fn_shopify_dedup_guard` (idempotency by product identity), with selftests on synthetic fixtures. **Live verification requires a founder-initiated custom-app Admin API token** (per BE673) — external dependency; backend + tests can be built and unit-verified now against fixtures without activating a connection.

## §4 Creative Ad Studio pipeline verification
| Stage | Status |
|---|---|
| Product selection → advertising strategy → brief → angles | **Implemented** (`fn_ad_studio_build_brief`, `fn_ad_studio_generate_angles`, 18 briefs / 54 angles) |
| Static creative brief + platform variants | **Implemented** (`fn_ad_static_creative_prepare`, `fn_ad_studio_platform_variants`; 4 static, 16 variants) |
| Asset selection | **Implemented** (`fn_ad_product_card_select_creative_asset`, PAL-gated) |
| **Provider dispatch (image gen)** | **External/paid** — `OPENAI_GPT_IMAGE` via `creative-image-execute`; founder-gated, not executed |
| Rendering-result ingestion | **Implemented** (`fn_creative_image_job_result`) |
| Quality evaluation | **Implemented** (`fn_creative_quality_review` machine gates + mandatory human approval) |
| Final asset presentation | **Pending assets** (`ad_studio_assets`=0; none rendered — paid gen gated) |
| Video (storyboard/scene/captions/transitions/CTA specs) | **AVAILABLE NOW** |
| Video assembly / encoding / motion | **MISSING execution runtime** (self-hosted FFmpeg/Remotion worker, deferred) + **external paid image→video model** |

**Static ad composition (captions/canvas/logo/CTA/9:16) is available now internally; only image *generation* is paid.**

## §5 Benchmark readiness (assessable without product photography)
Against Still & Form / Restwell / Arcwave: **composition, typography, visual hierarchy, colour systems, responsiveness, and the functional purchasing journey (gallery → variants(when present) → cart → disabled test checkout)** are premium and materially distinct across the three designs. **Not scorable yet:** product/lifestyle imagery (placeholders) and verified social proof. **No final benchmark acceptance** until genuine product imagery + actual creative outputs are demonstrated. Inferior layouts are not accepted in place of missing imagery — layout quality is independently premium.

## Smallest costed execution plan for the final premium demonstrations
1. **Imagery (gate to premium visuals) — pick one:**
   - **(A) $0** — founder uploads owned product/lifestyle photos → recorded `FIRST_PARTY_OWNED`; preview authorizes immediately.
   - **(B) $0** — founder completes + supplies the per-image copyright/brand verification for the dash cam's supplier images → recorded via `fn_record_verified_product_image_clearance` (own-store scope); storefront images authorize.
   - **(C) Paid, founder-gated** — AI studio image generation, provider **OPENAI_GPT_IMAGE (gpt-image-1)**; formats PNG/JPG at 1024×1024 / 1024×1536 / 1536×1024; **est. ~$0.02–0.19 per image** by size/quality; **minimum bounded demo budget ~US $3–6** (≈ a hero + 5 ad/lifestyle stills for the dash cam, with retries); deliverables: premium product, benefit, problem-solution and lifestyle stills in 1:1 / 4:5 / 9:16. *Not authorized; not executed.*
2. **Creative video (optional, founder-gated):** image→video foundation model (e.g. Veo/MiniMax/Wan) — **est. ~US $0.10–0.50 per second** (provider-dependent) **plus** a self-hosted FFmpeg/Remotion render worker (one-time engineering, $0 provider); **minimum demo ~US $5–15** for 1–2 short vertical clips; deliverables: a short product-demo + lifestyle 9:16 clip. *Not authorized; not executed.*
3. **Shopify (optional):** founder creates a custom-app Admin API token on their own store (free) → enables live connection; then the sync backend (above) is verifiable end-to-end.
4. **No other spend** — PricesAPI 2,423 credits untouched; no Lovable; no subscriptions.

## Controls preserved
No duplicate builds / provider enquiries; no copyright-policy amendment; no fabricated permissions (`commerce_supplier_image_rights` = 0 rows); no paid generation / product purchases / Lovable spend; 2,423 PricesAPI credits intact; CJ closure + ticket `T202612241211272061` intact; PAL + tenant + country isolation enforced; founder-only commercial controls; GOLD 11/22; frontend builds retained for 7 Jan 2027.
