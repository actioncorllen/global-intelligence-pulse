# Premium Store Creation & Creative Upgrade — Progress (iteration 3)

**Date:** 2026-12-30. Built to the **current** Premium Visual Benchmark Pack (Premium Minimalist / Conversion-Focused / Technology-Focused). Backend-first, in-permission. **No Lovable spend, no chargeable/AI/CJ calls, nothing deployed to production, nothing published to the public storefront, 2,423 PricesAPI credits + PAYG untouched, PAL + country/tenant isolation preserved, GOLD 11/22 unchanged, CJ + Kalodata asset restrictions intact. No founder acceptance claimed.**

## Imagery: CDN accessibility vs licensing (resolved the diagnosis)
- **CDN accessibility:** the supplier image host `cf.cjdropshipping.com` was added to the Default environment (founder-approved) and is now reachable (HTTP 200, real JPEG) — the network-layer image problem is solved.
- **Licensing (the real blocker):** `commerce_supplier_image_rights` is **empty for every product** — no documented supplier-image permission exists. Across **all** page-bearing products the best image rights are `MARKETPLACE_PUBLIC_LISTING`, `PROVIDER_DISCOVERY_REFERENCE` (reference-only), `SUPPLIER_PROVIDED` (no licence), or `GENERATED`/`IN_REVIEW` (not launch-safe). **None** is `FIRST_PARTY_OWNED`, `SUPPLIER_AUTHORIZED`-and-approved, or launch-safe. **No workspace product — dash cam or any alternative — has documented explicit permission for storefront/Creative preview display.** Per founder instruction, no supplier images are embedded and no rights decision was invented; paid generation NOT authorized.

## Backend executed + verified this iteration (all independent, no spend)
1. **mig_585 (ad copy) applied + verified** (prior step preserved): noun-phrase grammar fix.
2. **mig_586 — `fn_storefront_preview_contract(page_id)` (APPLIED + verified).** Founder-only, owner-isolated (user_id = auth.uid(), no RLS reliance), read-only render contract composed from the LIVE `commerce_product_pages` row: identity, copy, brand/theme, design options + recommended design, assets **with per-item `display_authorized`** (TRUE only on documented explicit permission; supplier-provided-without-licence → FALSE), genuine variants only, checkout state, claim-safety. This is the backend that ties the preview UI to the real implementation. Verified for dash-cam page `ae458526`: status ok, 8 assets, `assets_display_authorized` 0, variants 0, recommended `tech`.
3. **mig_587 — `fn_storefront_preview_contract_selftest(page_id)` (APPLIED + verified).** Regression + security guard: non-empty copy (interpolation guard), ≥1 non-blank benefit, claim-safety present, checkout never functional, preview/not-published flags, **authorization conservatism** (no asset may be `display_authorized` without a valid documented basis), auth_count ≤ total. Verified: dash cam → **pass (10/10, 0 failures)**; bogus page → `not_found_or_not_owned` (isolation); non-founder caller → `forbidden_founder_only` (security gate) for both contract and selftest.
4. **`supabase/functions/storefront-preview/index.ts` — PREPARED, NOT DEPLOYED.** Founder-only HTTP endpoint returning the contract as JSON (avoids the P8 functions-domain HTML→text/plain rewrite). Uses the caller's JWT + anon key (never service-role), so SQL-level founder gate applies. **Deployment held for founder approval** (a new live endpoint is a production deployment; auto-mode also blocked the deploy, consistent with the "no production deploy before approval" rule).
5. **Interactive preview artifact wired to the live contract.** `docs/premium-storefront-demo.html` now embeds the exact `fn_storefront_preview_contract` output (provenance banner: page_id, product_id, source, source_kind REAL, UNPUBLISHED) and **renders images only when `display_authorized` is true** — for this product that is 0/8, so every image slot is a labelled "Supplier photo · not licensed for display" placeholder; no unlicensed image is shown. (Artifact re-publish to v2 is pending — auto-mode blocked it; corrected source is committed and rendered locally.)

## Commercial integrity (directive §4) — carried from iteration 2
Removed the unsupported claims iteration 1 had introduced (free shipping, 30-day returns, "intro price", "24/7" parking, fabricated variant chips). v3 renders only what the real page_model supports; unavailable sections hidden, not shown as empty panels.

## Deleted-reference reconciliation
The removed `docs/premium-storefront-renderer.reference.mjs` was a **local Node demo script** (superseded v2 skins), with **no production logic and no references anywhere in the tree**. The production render path is intact (`supabase/functions/storefront/index.ts`; `fn_generate_page_copy` / `fn_public_storefront_render` in migrations). Recoverable from commit `904e06d`. **Nothing required was lost.**

## Still outstanding
- **Real imagery** (the one gate to "premium" visuals + the Creative package). No documented-authorized assets exist. Options for founder decision: founder uploads owned photos ($0); record an explicit supplier-image rights decision (if the founder confirms CJ reseller licence terms) to flip `display_authorized` ($0, needs a licence basis); or authorize paid AI generation (budget — exact provider/cost/min-demo-budget to be quoted on request; **not** authorized yet).
- **Deploy `storefront-preview`** (founder approval) + wire the frontend to it.
- Shopify reconciliation (no duplicate adapters); homepage/collection multi-page.
- Creative Ad Studio asset production (same imagery gate).
- 7 Jan 2027 FE specs (no Lovable spend).

## Controls
No spend; nothing deployed/published; 2,423 credits + PAYG + PAL + tenant/country isolation + CJ/Kalodata restrictions intact; GOLD 11/22. No production deployment / publication / payment / ad spend without founder approval. Target 9/10 per design + Creative with all mandatory requirements — not asserted; founder reviews.
