# Consolidated Benchmark Comparison + Prioritized Improvement Plan
### Store Creation & Creative Ad Studio — commercial demonstration assessment

**Date:** 2026-12-30 · Follows Package 1 (storefront) + Package 2 (creative). **No builds performed this assignment — reconciliation + demonstration + assessment only.** Controls preserved: no Lovable spend, no chargeable/AI/CJ calls, 2,423 PricesAPI credits intact, PAYG untouched, no live publication/campaigns/transactions, founder-only, authorized assets only, PAL + country/tenant isolation preserved, **GOLD 11/22 unchanged** (no acceptance altered).

## Benchmark reference recovery (honest)
- **Vella Botanical Skincare** — mockup ON FILE (BE673): premium multi-product home page (22-section registry).
- **Onxen Mini Projector, Kimi K3, Nightlight** — **mockups NOT located in the repo**; founder to share to lock them (BE673 §90). Scored provisionally against the Vella-grade premium standard.
- **PIA.01–11** — pinned founder-only premium Product-in-Action creative standard; **exact per-item enumeration lives in the GOLD tracker, not the repo** — founder to provide for precise per-item scoring.
- **CVG.04/05/07** — part of the pinned "Commercial Validation & Growth Intelligence Engine"; exact sub-definitions live in the GOLD tracker. All of the above are **PINNED / NOT STARTED** per LAUNCH-READINESS-RECONCILIATION + POST-BE661.

## Per-requirement comparison (existing impl · benchmark · score · weakness · fix · FE/BE · existing ref · priority)

### Store creation
| # | Requirement | Existing impl + demonstrated output | Benchmark | Score | Specific weakness | Recommended improvement | FE/BE | Existing ref | Priority |
|---|---|---|---|---|---|---|---|---|---|
| S1 | Premium branding/design | Single system-ui template; `merchant_theme` tokens generated but unused by renderer | Vella-grade cinematic multi-section | 3 | Renderer ignores theme; no hero/lifestyle treatment | Theme/section adapter that applies `merchant_theme` + section families | BE (adapter) + FE (render) | mig_234, BE673 S2 | **P1** |
| S2 | Multi-product home page | Product page only (no home/collection) | Home + bestsellers grid + sections | 3 | No home/collection render | Add HOME/COLLECTION templates from the 22-section registry | FE + BE | BE672/BE673 | **P1** |
| S3 | Images / video | Supplier gallery wired (blocked in sandbox); no stored video | Lifestyle + product + demo video | 3 | No lifestyle imagery; video contract unused | Lifestyle imagery (paid gen — pinned) + wire mig_232 video | BE + FE | mig_232, mig_262 | P2 |
| S4 | Copy completeness | Complete for pilot; empty interpolations elsewhere | Rich per-product | 5 | Noun/attribute interpolation gaps | Fix `fn_product_page_strategy` copy interpolation (fallbacks) | **BE** | mig_226, fn_product_page_strategy | **P1** |
| S5 | Variants + pricing | Price when set; weak variant UI; null on drafts | Clear variant selector + price | 4 | Variant UI thin; null price drafts | Variant selector FE + require price on publish | FE + BE | mig_225/226 | P2 |
| S6 | Trust / shipping / returns | Trust + disclaimers + shipping; no returns | Full trust system | 6 | Returns section absent | Add returns/guarantee section (claim-safe) | BE + FE | fn_product_page_strategy | P2 |
| S7 | Cart / checkout | Disabled "coming soon"; no provider | Working checkout | 2 | No payment provider (intentional) | Checkout provider integration (founder decision) | BE + FE | storefront v52 | P2 |
| S8 | Customization/editing | Data model (`builder_draft`, editable); no editor | Visual editor | 4 | No visual editor | Builder UI | **FE** | builder_draft fields | P2 |
| S9 | One-business/one-store/multi-product | Preserved + lifecycle | Same | 8 | — | — | — | mig_225–236 | — |
| S10 | Publish + public render | Publish lifecycle 9/9; render blocked on functions domain | Reliable branded URL | 6 | Functions-domain sandbox (P8) | FE route consumes JSON, or Pro custom domain | arch/FE | P8 doc | **P1** |
| S11 | Shopify integration | **Not built** (0 connections); BE673 plan only | Connected OS2.0 theme push | 2 | Unbuilt | Implement BE673 S2 adapter when authorized | BE + FE | BE673 | P2 |

### Creative Ad Studio
| # | Requirement | Existing impl + demonstrated output | Benchmark (PIA) | Score | Specific weakness | Recommended improvement | FE/BE | Existing ref | Priority |
|---|---|---|---|---|---|---|---|---|---|
| C1 | Professional product ads (rendered) | 0 assets; mock/pending | Premium product ads | 1 | No generation provider | Configure authorized image provider (paid — pinned) | **BE** | mig_275/279/282 | **P1** |
| C2 | Lifestyle / in-use creatives | 0 assets | Premium lifestyle | 1 | Same | Same (paid gen) | BE | mig_281 | P1 |
| C3 | FB + IG formats | Copy/specs only (1:1, 4:5, 9:16) | Rendered per format | 1 (render) / 7 (strategy) | No media | Render once provider configured | BE | mig_277/289 | P1 |
| C4 | TikTok vertical | Copy/specs only (9:16) | Rendered vertical | 1 (render) / 7 (strategy) | No media | Same | BE | mig_277 | P1 |
| C5 | Product demo videos | Scripts/storyboards only | Pro demo video | 2 | No video render | Video generation (paid — pinned) | BE | mig_277 | P2 |
| C6 | Hooks + A/B variations | Real angles + variants | Multiple tested hooks | 7 | Copy interpolation defects | Fix copy interpolation (shared with S4) | **BE** | mig_281/289 | P1 |
| C7 | Localized copy + CTA | English only incl. DE | Market-localized | 2 | No localization | Localize copy per market (translate-text edge exists) | **BE** | translate-text fn | P2 |
| C8 | Asset resolution / video quality / brand consistency / ad-readiness | N/A — 0 assets | Premium | 1–3 | No produced media | Depends on C1–C5 | BE | — | P1 |
| C9 | Usage rights / governance | Rights gates + claim + fabrication + premium scoring | Rights-clear | 7 | Moot without assets | Keep; apply at generation | BE | mig_337/503, quality_evals | — |

## Execution planning
**Genuine backend gaps resolvable within existing permissions (NOT implemented this assignment):**
1. **S4/C6 — copy interpolation fix** in `fn_product_page_strategy` + the angle/variant copy builder (empty product-noun/attribute fills). Pure backend, no spend, no provider. *Highest-value backend fix; eliminates the visible "Straightforward "/"searching for  want" defects across storefront + creative copy.*
2. **S10 — public render path:** expose the storefront JSON contract to the Lovable FE route (no cost) so pages render in a browser (the backend JSON already works). Architecture, no spend.
3. **C7 — localization:** route generated copy through the existing `translate-text` edge per market (verify cost posture before enabling).

**Gaps that require founder authorization / are correctly pinned (do NOT start now):**
- Premium theming/section adapter + home/collection templates (S1/S2), Shopify adapter (S11) — the Vella/Onxen/Kimi/Nightlight benchmark build — **pinned to 7 Jan 2027** (frontend) + BE theme adapter.
- All Creative visual/video generation (C1–C5, C8) — requires a **paid AI image/video provider** (Gemini); **PIA.01–11 pinned**, founder-only, separate spend authorization.
- Checkout provider (S7), payment — founder commercial decision.

**7 Jan 2027 reconciliation:** the premium storefront redesign (S1/S2/S8), Shopify theme push (S11), and the Creative premium-imagery build (C1–C5) remain on the **pinned 7 January 2027** schedule (frontend + authorized paid generation). The backend copy-interpolation fix (S4/C6) and the FE render-path wiring (S10) are the items that could be scheduled earlier within existing permissions, at the founder's direction.

## Technical completion vs commercial validation vs external blockers
- **Technically present + working:** store data model + multi-product architecture + publish lifecycle + page-strategy generation + supplier-image rights handling; creative strategy/copy/A/B/video-scripting + quality/rights governance.
- **Not commercially validated (demonstration quality below premium benchmark):** current storefront is one basic template (no premium branding, no home page, checkout disabled); Creative Studio produces **no rendered media**.
- **External / founder-gated blockers:** paid AI image/video provider for PIA creatives; premium FE redesign (pinned 7 Jan); Shopify connection + checkout provider; the exact Onxen/Kimi/Nightlight mockups + PIA.01–11/CVG enumerations (founder to supply for precise scoring).

**GOLD remains 11/22** — no storefront/creative benchmark is met, so no acceptance is claimed or changed. Deliver: Package 1 (storefront, with 6 previews) + Package 2 (creative) + this consolidated plan. **Stopped for founder review.**
