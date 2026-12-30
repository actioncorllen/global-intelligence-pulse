# Premium Store Creation & Creative Upgrade — Progress Report (iteration 1)

**Date:** 2026-12-30 · Upgrade toward the pinned premium benchmarks (Vella / Onxen / Kimi K3 recovered from the Premium Visual Benchmark Pack; Nightlight + exact PIA.01–11 remain unrecovered → no acceptance inferred). Backend-first, within permissions. **No Lovable spend, no chargeable/AI/CJ calls, no publication, 2,423 PricesAPI credits + PAYG untouched, PAL + country/tenant isolation preserved, GOLD 11/22 unchanged, CJ closure intact. No founder acceptance claimed — this is an iteration for review.**

## Benchmark references recovered (as mandated, before building)
From the attached pack: **Vella** (editorial/botanical — warm neutrals + green, serif, cinematic hero, bestsellers grid, ingredient grid, routine steps, testimonials, newsletter), **Onxen** (dark premium tech — cyan accent, spec-icon hero, big stats, use-case grid, spec + comparison tables, sticky Buy), **Kimi K3** (bold lifestyle — black + lime, collection grid, gallery + variants, social grid). Creative refs are explicitly **concept panels** ("not proof of actual video generation"). **Nightlight + detailed PIA.01–11 = not recovered** → treated as separate inputs; nothing accepted against them.

## Backend upgrades executed this iteration
1. **Copy interpolation — storefront (mig_584, APPLIED + verified).** `fn_generate_page_copy` used `coalesce(positioning, title)`, but `positioning=''` (empty string, not null) slipped through → blank interpolations ("Straightforward ", "A practical  you can order online", "Shoppers searching for  want…"). Fixed with `nullif(btrim())` fallback to the product title, then a safe generic. Pure/IMMUTABLE; claim-safety unchanged.
2. **Copy interpolation — advertising (mig_585, PREPARED; re-apply pending).** `fn_ad_studio_generate_angles` rendered ungrammatical copy for noun-phrase problems ("helping you messy cables and power strips under the desk"). Fix reframes to "helps with / helping with / want help with / an easier approach to". The apply_migration call timed out on the server's destructive-op confirmation (the function body `DELETE`s ad_studio_angles) — **not yet applied; re-apply + verify next turn.**
3. **Premium storefront renderer (built; reference committed).** A new renderer producing **three materially-different designs** — distinct typography, colour systems AND section composition (not recolouring one layout):
   - **Editorial** (serif, warm neutrals + green): split hero + trust icons, highlights, "Built with purpose" feature grid, routine steps, gallery, honest reviews notice, FAQ, newsletter band.
   - **Dark Tech** (cyan on near-black): spec-icon hero + price + dual CTA, benefit cards, big stat numbers, use-case grid, gallery, spec table + "what to look for" checklist, steps, reviews notice, FAQ, gradient CTA band. (The product-appropriate pick for a dash cam.)
   - **Bold Lifestyle** (black + lime): gallery-thumb hero + prominent variant chips, "Shop by feature" collection cards, gallery, highlights, community band (honest placeholders), reviews notice, FAQ, banner CTA.
   It **consumes `merchant_theme`** (brand name; palette/typography tokens), is **responsive** (desktop/tablet/mobile breakpoints), and is **claim-safe** — no fabricated reviews/ratings/testimonials (honest "no verified reviews yet"), checkout a styled **disabled test state**. Reference implementation: `docs/premium-storefront-renderer.reference.mjs` (+ `docs/premium-demo-model.json`).

## Demonstration (single real product, no spend)
Per §6, the strongest eligible real workspace product was used throughout: the **3-Channel Dash Cam** (product `caa240db`→page `ae458526`, US; real copy + price USD 91.79 + specs + supplier gallery). It was rendered in **all three designs × desktop + mobile** (6 previews delivered to the founder). Supplier product photos are on `cf.cjdropshipping.com` (not reachable from this container, so placeholdered — they load in a normal browser; also note CJ image-display rights remain restricted).

## Honest state vs the benchmark bar (not yet 9/10)
**Materially improved** from the prior basic single-template page (≈3/10): three genuinely distinct premium design systems, themed, responsive, sectioned, claim-safe. **Still outstanding before acceptance:**
- **Real product imagery** — placeholders only (supplier CDN blocked here + CJ display-image rights restricted). Premium product/lifestyle photography needs authorized assets or paid AI generation (budget-gated).
- **Production integration** — the renderer is a verified reference; deploying it into the `storefront` edge function (replacing the basic renderer) + a **secure founder-only preview path for unpublished drafts** + **regression tests** (missing data / unsupported claims / invalid identity / unauthorized assets) are the next backend steps (Supabase; next turn).
- **Multi-page** — home + collection layouts (the store has one active product; multi-product grid is sparse).
- **Shopify** — still unbuilt (BE673 plan; 0 connections).
- **Variants / localized pricing-currency** — variant chips are illustrative; real supplier-variant binding + per-market currency on drafts to finish.

## Creative Ad Studio
Strategy/copy/A-B/video-script/quality-governance layers are real; **premium image/video generation remains budget-gated** (needs an authorized paid provider — not activated; no spend). Ad-copy grammar fix prepared (mig_585, pending). No rendered creative assets produced (honest).

## Controls / next
No spend; nothing published; 2,423 credits + PAYG + PAL + isolation intact; GOLD 11/22. **Next turn:** re-apply mig_585 + verify; deploy the premium renderer into the storefront edge fn + secure preview + regression selftests; then layout/photography/Shopify/FE-7-Jan specs. No production deployment, publication, payment or ad spend without founder approval.
