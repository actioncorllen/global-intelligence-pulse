# Package 1 — Store Creation Demonstration (current output, no spend)

**Date:** 2026-12-30 · Founder-only demonstration of what Strateloq's **existing** store-creation system produces **today**, using stored authorized test data only. **No Lovable spend, no chargeable/AI calls, no live publication, 2,423 PricesAPI credits untouched, PAL + country/tenant isolation preserved.** Previews are rendered **locally** from stored `commerce_product_pages.page_model` using the exact deployed `storefront` edge renderer (v52) — nothing was published.

## What was demonstrated (actual artifacts)
Six real previews (attached): three product concepts × desktop (1280) + mobile (390), rendered from live stored page models:
- **01 — 3-Channel Dash Cam** (US, template `FEATURE_TECHNOLOGY`) — the one fully-populated page.
- **02 — Shark BlastBoss** (DE, template `PROBLEM_SOLUTION`) — partially-generated draft.
- **03 — Red Light Therapy LED Mask** (GB, template `DEFAULT`) — partially-generated draft.

Supplier product images are hosted on `cf.cjdropshipping.com` (not reachable from this sandbox), so they appear as labelled placeholders in the previews; they load normally in a real browser. All copy, price, structure shown is the **real generated output**.

## Current implementation (reconciled, not rebuilt)
- **Architecture — one-business / one-store / multi-product: PRESERVED.** 1 hosted store ("Strateloq Test Store / Founder Ecommerce Test (GB)", `store_mode=MULTI_PRODUCT`, `is_default=true`), products attached/removed via `fn_store_attach_product`/`fn_store_remove_product` with a membership lifecycle (ACTIVE/ARCHIVED). 8 attached products (1 currently ACTIVE+visible, 7 archived history), 10 store projects, 8 generated product pages.
- **Build:** mig_225–236 (test gate, runtime generator, states/destinations/ad-handoff, publish-lifecycle selftest, branding), mig_232 (product-video contract), mig_234 (merchant-theme strategy), mig_264 (launch image guard); `storefront` edge fn v52; `fn_product_page_strategy`, `fn_public_storefront_render`, `fn_storefront_publish`. Per P8: `fn_storefront_runtime_selftest` 38/38, `fn_storefront_publish_selftest` 9/9 (historical).
- **Templates:** multiple template **families** exist in data (`DEFAULT`, `PROBLEM_SOLUTION`, `FEATURE_TECHNOLOGY`) — but they drive **copy strategy**, not visual theme: the public renderer uses **one** visual layout regardless (system-ui, single→two-column grid, grey disabled CTA). `merchant_theme` tokens (brand name, palette, voice) are generated into the model but the public renderer does **not** apply them.
- **Shopify integration:** **not built** — `commerce_store_connections = 0`; BE673 is a zero-expenditure *strategy/plan* (22-section→OS2.0 theme adapter), pinned.

## Honest state vs the six demonstration requirements
| Requirement | Current output (evidence) |
|---|---|
| Premium storefront branding + product-page design | **Basic.** One utilitarian system-ui template; no premium theme, hero treatment, or brand system applied in the renderer. |
| Product images, videos, benefits, descriptions | Benefits/descriptions/overview generated; gallery wired to supplier images (shown on live browser); product-video contract exists (mig_232) but **no stored videos**. Most non-pilot pages are `PRODUCT_ASSET_REQUIRED` (no image). |
| Product variants + pricing | Price shown when set (dash cam USD 91.79); **most drafts have null price**; variant selection UI not evidenced in the public render. |
| Trust, shipping, returns | Trust copy + claim-safe disclaimers + shipping estimate present + authenticity state; **returns not explicitly rendered**. |
| Cart + checkout | **Disabled by design** — "Checkout coming soon" (no payment provider connected); no functional cart/checkout. |
| Store customization + editing | Data model supports it (`builder_draft`, editable fields, `template_family`, `merchant_theme`); **no visual editor demonstrated in the backend** (editing is the pinned Lovable FE). |

## Honesty flags (actual vs placeholder vs not-built)
- **Actual generated output:** the dash-cam page (complete copy, price, 4 highlights, FAQ, trust, shipping, overview) is genuine.
- **Partial/placeholder:** most pages have **empty copy interpolations** (e.g. "Straightforward ", "Shoppers searching for  want…", "This listing is for a .") — the copy generator did not resolve the product noun/attributes for these, and their images are absent.
- **Not currently live:** **zero storefronts are published** (both prior published routes read `publication_state=UNPUBLISHED`); the public endpoint correctly serves nothing, and this demo did not publish.
- **Platform limit (P8):** the raw `*.supabase.co/functions/v1` domain force-rewrites HTML to `text/plain`+sandbox, so the functions URL shows source in a browser; real rendering needs the Lovable frontend consuming the JSON contract, or a Pro custom functions domain (founder billing/architecture decision).

## Benchmark comparison (Vella / Onxen / Kimi K3 / Nightlight)
The four visual benchmarks are **PINNED / NOT STARTED** (per LAUNCH-READINESS-RECONCILIATION + POST-BE661). The **Vella Botanical Skincare** mockup is on file (BE673): a premium multi-product **home page** — announcement/trust bar, currency selector, cinematic hero + dual CTA + trust icons + lifestyle image, "Our Bestsellers" product grid, "Powered by Nature" feature-grid, 4-step how-it-works, testimonials, newsletter footer (the 22-section registry). **Onxen Mini Projector, Kimi K3 and Nightlight mockups were not located in the repo** — founder to share to lock them (BE673 §90). Scoring against the Vella-grade standard + the 22-section registry:

| Dimension | Benchmark (Vella-grade) | Current | Score /10 | Weakness | FE/BE |
|---|---|---|---|---|---|
| Premium branding/design | Cinematic, branded, multi-section | Single basic template | **3** | No theme application, no hero/lifestyle treatment | FE (+ BE theme adapter) |
| Multi-product home page | Home + bestsellers grid + sections | Product page only (no home) | **3** | No home/collection page; product-only render | FE+BE |
| Content completeness | Rich, per-product | Complete for pilot; empty for most | **5** | Copy interpolation gaps on non-pilot products | BE |
| Images/video | Lifestyle + product + video | Supplier images (blocked here); no video | **3** | No lifestyle imagery; no stored video | BE+FE |
| Variants/pricing | Clear variant + price | Price when set; weak variant UI | **4** | Null price on drafts; variant UI thin | FE+BE |
| Trust/shipping/returns | Full trust system | Trust + shipping + disclaimers; no returns | **6** | Returns section absent | BE |
| Cart/checkout | Working checkout | Disabled by design | **2** | No payment provider (intentional safety) | BE+FE |
| Customization/editing | Visual editor | Data model only | **4** | No visual editor (pinned FE) | FE |
| Multi-product architecture | 1-business/1-store/N-products | Preserved | **8** | Solid | — |
| Publish lifecycle | Reliable publish | Implemented; render blocked on functions domain | **6** | Needs FE host or Pro domain to render | BE/arch |
| **Overall vs premium benchmark** | | | **≈4/10** | Functional backend, basic visuals; premium build pinned/not-started | — |

**Bottom line:** the store-creation **backend** (multi-product architecture, page-strategy generation, publish lifecycle, claim-safe copy, supplier-image rights handling) is real and working; the **premium visual/branded storefront that matches Vella/Onxen/Kimi/Nightlight is pinned and not yet started**, and the public render path needs a frontend host (or Pro custom domain). Specific gaps + priorities are in the consolidated plan.
