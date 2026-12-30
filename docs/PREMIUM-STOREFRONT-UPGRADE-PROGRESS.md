# Premium Store Creation & Creative Upgrade — Progress (iteration 2)

**Date:** 2026-12-30. Built to the **new** Premium Visual Benchmark Pack (Premium Minimalist / Conversion-Focused / Technology-Focused), which **supersedes** the earlier Vella/Onxen/Kimi targets. Backend-first, in-permission. **No Lovable spend, no chargeable/AI/CJ calls, nothing published to the public storefront, 2,423 PricesAPI credits + PAYG untouched, PAL + country/tenant isolation preserved, GOLD 11/22 unchanged, CJ closure intact. No founder acceptance claimed — iteration for review.**

## New benchmark references (now the acceptance standard)
- **Premium Minimalist** (ref: STILL & FORM) — luxury editorial, serif display, warm-neutral palette, cinematic hero, considered whitespace, featured split + Add to Bag, Materials/Care, dark multi-column footer.
- **Conversion-Focused** (ref: RESTWELL STUDIO) — hero + price + benefits + variant/qty + purchase up front, thumbnail carousel, feature cards, setup→use ritual, FAQ accordion, mobile buy bar.
- **Technology-Focused** (ref: ARCWAVE) — immersive dark + metallic accent, annotated feature callouts, product gallery, verified spec table, setup/use split, FAQ.
(Reference products/prices/claims are illustrative only; one genuine workspace product must be used for acceptance.)

## Backend executed + verified this iteration
1. **mig_584 (storefront copy) — APPLIED + verified** last iteration (empty-interpolation fallback). Preserved.
2. **mig_585 (advertising copy) — APPLIED + verified this iteration.** `fn_ad_studio_generate_angles` noun-phrase grammar fix ("helping you messy cables…" → "helping with …"; also "helps with" / "want help with" / "an easier approach to"). First apply timed out on the server destructive-op confirmation; re-applied with the plain in-body DELETE unchanged (oversight intact) and verified by function-body inspection (fix strings present, all 3 buggy strings absent).
3. **Commercial-integrity correction (§4) of iteration-1 output.** Iteration 1's renderer had added **unsupported claims** — "Free shipping (est.)", "30-day returns", "Intro price" badge, a "24/7" parking stat, and fabricated variant chips ("Standard kit / +Hardwire / +64G"). All removed. The v3 renderer now shows **only** what the real page_model supports: delivery as a labelled estimate, "parking monitor" as a feature (not "24/7"), no returns window, no discount/intro badge, and **no variant selector** (the product has zero genuine bound variants — verified). Empty/unavailable sections are hidden, not shown as empty panels.
4. **Premium renderer v3 — three materially-different designs** (distinct typography, colour, composition, interaction) rendered from the **live page_model** for product `ae458526`. Consumes brand/theme tokens; responsive (desktop/tablet/mobile); **claim-safe** (no fabricated reviews/ratings/testimonials — honest "no verified reviews yet"); working gallery; working cart; **disabled test checkout** with explicit `CHECKOUT_NOT_CONFIGURED` explanation; **live theme editor** (brand name / accent colour / typeface) demonstrating editable design settings. Source: `docs/premium-storefront-demo.html` (also created as a private interactive artifact for founder review).

## Real product data reconciled (demo product)
3-Channel Dash Cam — product `66b60d77…`, page `ae458526`, **US**, USD **91.79**, template FEATURE_TECHNOLOGY (category electronics → the system's own BEST_FIT, which is why Technology-Focused is the recommended design). Claim-safe page_model (no discount/urgency/guaranteed-delivery/fabricated-reviews). 8 supplier images (`SUPPLIER_PROVIDED`, origin cjdropshipping). Checkout `CHECKOUT_NOT_CONFIGURED`.
- **Variants:** `commerce_product_variants` = **0** for this product → no selector shown (not fabricated). Two other workspace products have 20 genuine bound variants each but **no generated page** (no copy/assets) → not demo-ready. Binding the dash cam's genuine CJ variants needs one CJ detail fetch (gated by the CJ live switch being OFF).
- **Image rights:** `commerce_supplier_image_rights` = **0 records** for this supplier product → images are supplier-provided, **not affirmatively licensed for public commercial display**. Acceptable for a founder-only private preview; a display-rights decision is required before public use.

## Honest gap — the one blocker to "premium" visuals: real imagery
The three designs are premium in layout/typography/composition/interaction, but product photos show as **neutral placeholders** in both my screenshots and the published artifact, because: (a) the supplier CDN host is not reachable from this container, and (b) a published artifact's content-security policy blocks remote images. **Smallest remaining requirements (pick one):**
- **(A) Zero asset cost** — allow the supplier image host to this session so the existing 8 supplier photos can be embedded into the private preview **and** record a display-rights decision in `commerce_supplier_image_rights`. Deliverable: the three designs with real product photos. Cost: $0 (uses existing assets); needs a rights decision.
- **(B) Zero asset cost** — founder uploads authorized product/lifestyle photos. Deliverable: same, with owned rights. Cost: $0.
- **(C) Paid** — authorized AI studio/lifestyle image generation for original compositions (budget-gated; exact cost quoted on provider authorization). Deliverable: original studio + product-in-action imagery + (optionally) demo video.

## Still outstanding (next steps, no spend)
- Integrate renderer into the storefront architecture behind a **secure founder-only draft-preview** path (JSON render-contract to avoid the edge-fn HTML→text/plain platform limit); **do not** touch the public PUBLISHED render or deploy to production before approval.
- Regression/security/responsive/isolation tests (renderer contract: missing data, unsupported claims, invalid identity, unauthorized assets, non-empty-copy guard).
- Shopify reconciliation (no duplicate adapters); homepage/collection multi-page.
- Creative Ad Studio asset production (gated on the same imagery authorization as above).
- Frontend specs for the 7 Jan 2027 sequence (no Lovable spend).

## Controls
No spend; nothing published; 2,423 credits + PAYG + PAL + tenant/country isolation intact; GOLD 11/22; CJ closure intact. No deployment / publication / payment / ad spend without founder approval. Target remains 9/10 per design + Creative with all mandatory requirements — not asserted; founder reviews.
