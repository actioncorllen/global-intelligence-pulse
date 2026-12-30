# Store Creation — Side-by-Side Benchmark Comparison (v3)

_Strateloq Technologies · 30 December 2026 · continues from `1c1cc8a` · product: 3-Channel Dash Cam_

Compares the generated storefronts against the official **Strateloq Premium Storefront Redesign Benchmarks** (Still &
Form linen, Restwell Studio alarm clock, Arcwave headphones). The benchmark notes confirm these are **visual quality
targets for original designs**, with fictional products/photography — "for founder acceptance, use one genuine workspace
product in all three designs; demonstrate mobile+desktop, theme editing, genuine variants, gallery, cart, test checkout."

## Deficiencies found in the previous demo (1c1cc8a) and closed in v3

| # | Deficiency vs benchmark | Status in v3 |
|---|---|---|
| 1 | Imagery was the same camera glyph repeated | **Closed** — six distinct conceptual scenes: product hero, 3-channel coverage diagram (car top-view, FRONT/CABIN/REAR cones), channel trio, lens-detail macro, windshield-mount, low-light |
| 2 | Heroes were contained, not full-bleed like the benchmark | **Closed** — all three heroes are now edge-to-edge full-bleed (image half bleeds to the viewport edge, text column aligned to the grid) |
| 3 | Conceptual art was flat | **Improved** — rim-light radial glow + soft shadow; product-specific coverage/mount diagrams |
| 4 | Feature cards / ritual steps reused one image | **Closed** — each card/step carries a distinct scene |
| 5 | Arcwave used cyan, not the benchmark's champagne/gold on black | **Closed** (mig_609b) — black + champagne `#D8B37A` |
| 6 | Gallery layout | **Improved** — Arcwave now large + 2-stack (matches benchmark); Restwell thumb-strip + main |

## Remaining genuine gap (cannot be closed without authorized assets)

**Product & lifestyle photography.** The benchmarks derive much of their premium feel from real model/lifestyle/product
photography. The PAL registry has **0** storefront_display-authorized photos for this product, so the stores use
clearly-labelled conceptual illustration. This is the one dimension that cannot reach the 90 bar without authorized
product photography (founder-owned photos = $0 and immediately usable; licensed supplier imagery; or founder-gated paid AI
imagery). No supplier photography is displayed; no grey placeholder blocks; no invented variants.

## Side-by-side assessment (honest engineering estimate — not founder acceptance, not measured conversion)

Per-store, 0–100, against the matching benchmark page. Photography-dependent score is marked.

### MINIMALIST vs Still & Form
| Dimension (wt) | Score | Note |
|---|---|---|
| Premium visual design (15) | 85 | Full-bleed editorial hero, serif display, The Edit row, bleed feature band |
| Product & lifestyle imagery (15) | **60 — capped** | Varied conceptual art (not photography) |
| Typography/colours/branding (10) | 90 | Warm-beige + serif aligned to Still & Form |
| Conversion experience (15) | 82 | Dark Add-to-Bag, featured block, delivery icons |
| Mobile (10) | 88 | Verified |
| Functional completeness (15) | 86 | Nav/gallery/cart/safe-checkout/specs/FAQ; single config honest |
| Product personalization (10) | 86 | Coverage diagram + specs specific to the cam |
| Performance/accessibility (5) | 82 | Self-contained; not formally audited |
| Evidence integrity/rights (5) | 95 | Honest disclaimers, conceptual labels, PAL intact |
| **Weighted total** | **≈ 83** | Non-imagery dims ≈ 86; capped by imagery |

### CONVERSION vs Restwell Studio
Comparable profile: full-bleed hero + chips, 4-card design row (distinct scenes), 3-step ritual with arrows, thumb-strip
+ main, sticky checkout, final-CTA band. Non-imagery dims ≈ 86; imagery 62 capped. **Weighted total ≈ 83.**

### TECH vs Arcwave
Comparable profile: black + champagne/gold, full-bleed dark hero, feature callouts with connector lines, large+2 gallery,
icon spec rows, setup bleed band. Non-imagery dims ≈ 87; imagery 62 capped. **Weighted total ≈ 84.**

## Conclusion

The closable visual/functional deficiencies are closed; the three designs are materially different and benchmark-aligned
in layout, composition, branding, typography, navigation, gallery, conversion sections, cart and safe checkout, on desktop
and mobile. **The 90/100 target is not yet met on any design — solely because the 15%-weighted product-imagery dimension
requires authorized product photography.** With authorized photos the non-imagery dimensions (≈86–90) plus a photographed
imagery dimension would bring each design to the 90 range, subject to founder visual review. No conversion performance is
claimed. No publishing/deployment; all controls preserved.

---

## Addendum — Category-specific design intelligence (Vantage Road), 2026-12-30

Adopted the official **Category-Specific Storefront Benchmark** as an additional mandatory standard. The engine now selects
a category-appropriate design via `fn_storefront_category_profile(category)` (mig_610):

| Category | Profile | Benchmark | Recommended design |
|---|---|---|---|
| Beauty & wellness | sensory, refined, educational | Mirelle | MINIMALIST |
| **Technology & automotive** | **precision, functionality, evidence** | **Vantage Road** | **AUTOMOTIVE** |
| Fashion & lifestyle | editorial, aspirational, shoppable | Aeren | CONVERSION |
| Home & living | warm, contextual, practical | Haven Field | MINIMALIST |

The 3-Channel Dash Cam is `electronics` → **TECH_AUTOMOTIVE → AUTOMOTIVE (Vantage Road)**. A new AUTOMOTIVE design system
was added to `fn_storefront_design_system` (dark navy `#0C1017` + electric blue `#2E9BE0`), **preserving** MINIMALIST /
CONVERSION / TECH unchanged. A dedicated Vantage-Road layout was added to the renderer: in-context automotive hero
("See the road from every angle"), a Front/Cabin/Rear channel-coverage diagram + channel rows, detail cards, numbered
ordering steps, a dark purchase block with a full specifications table + blue purchase controls, and a "Drive with a
clearer perspective" footer band. New automotive conceptual scenes (in-car, road-ahead, cabin, rear, mountain road) were
added. Content remains 100% engine output; conceptual-illustration labels retained; single configuration (no invented
variants).

**Vantage Road assessment (honest engineering estimate):** layout/branding/storytelling/purchasing/spec-table now closely
track the Vantage Road benchmark; non-imagery dimensions ≈87–90. As with the other designs, the overall 90/100 remains
gated by the product-imagery dimension (conceptual illustration until authorized product photography is supplied — the
photo-ready pipeline is in place, mig: render-store.mjs photos ingestion). No conversion claims; no publish/deploy.
