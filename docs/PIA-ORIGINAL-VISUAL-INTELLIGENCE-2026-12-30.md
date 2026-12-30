# PIA.01–PIA.11 Original Product Visual Intelligence — recovery, reconciliation & orchestration (2026-12-30)

Resumes the original programme pinned 2026-12-11 (roadmap PINNED tab, rows 45–46). Goal: let the founder select an
existing workspace product and generate ORIGINAL commercial imagery/video, reducing dependence on restricted supplier
imagery — without copying restricted supplier imagery, falsely claiming ownership, or bypassing PAL via AI transformation.

## 1. Recovered requirements
- **PIA.01–10 (functional, founder-only):** from a selected workspace product (My Searches / Saved Products), generate
  the eight original deliverable types — **studio imagery, lifestyle imagery, feature visualizations, product-in-action
  images, product-in-action videos, commercial static ads, UGC-style video ads, premium storefront visual assets** —
  built on verified product identity/specs/variant attributes + legitimately eligible references, with documented
  provenance + commercial rights (Creative Studio pin history BE340–346 + 015x).
- **PIA.11 (non-negotiable commercial standard, verbatim):** premium professional product photography; high-end
  advertising imagery; **photorealistic 2K–4K**; accurate product identity & functionality; realistic product-in-action
  imagery & video; consistent product appearance across assets; original assets without copying restricted provider
  photographs; automated quality inspection & regeneration; commercial usage rights & provenance verification; **founder
  visual acceptance.** Target: match or exceed the approved commercial quality benchmark.

## 2. Reconciliation — existing systems (reused, NOT duplicated)
| System | Status | Reused as |
|---|---|---|
| CS.01–CS.08 Creative Asset Studio | EXISTS (BE321–346) | `commercial-concept-generate` / `commercial-image-generate` edges, upload, founder-only gate, ORIGINAL_CONCEPT, consistency |
| Product Asset Lock (PAL) | EXISTS | `fn_asset_use_eligibility` / `fn_asset_rights_class` — enforces ai_input eligibility (the no-bypass gate) |
| Product identity resolution | EXISTS | `commerce_products.product_identity` + specs/variants (no name-only inference) |
| Image generation adapter | EXISTS | OpenAI `gpt-image-1` (`media_providers`, enabled) + `fn_media_*_image_job` |
| Video generation adapter | EXISTS | Veo 3.1 (`GEMINI_VEO_VIDEO`) + `fn_media_*_video_job` + cost gate |
| Generated asset library | EXISTS | `media_assets` + `fn_media_register_source_asset` (provenance + rights) |
| Identity preservation | EXISTS | `fn_media_product_identity_preserved` (SEED_ONLY → IDENTITY_REVIEW_REQUIRED) |
| Reusable storefront engine | EXISTS (R1) | `scripts/storefront-engine` (`mode=owned` consumes generated assets) |
| Independent video compositor | EXISTS | `STRATELOQ_VIDEO_COMPOSITION` / `scripts/ad-compositor` (assembly, $0) |
| Creative quality evaluation | EXISTS (R2) | `scripts/creative-qa/evaluate.mjs` + `fn_creative_commercial_acceptance` (mig_611/612, 90-threshold, founder acceptance) |
| Commercial Validation & Growth engine | EXISTS (H.03/GOLD) | demand/price/supplier validation — separate concern, untouched |

**Genuinely missing = the orchestration layer** tying these into one PIA capability. Now built.

## 3. Built — PIA orchestration (`mig_613`, fail-closed, no paid execution)
- `fn_pia_deliverable_registry()` — the 8 deliverable types → adapter, media, reference requirement, unit cost, output spec.
- `fn_pia_eligible_references(product_id)` — owner-scoped; an asset is an eligible AI reference/seed **only** if its PAL
  class is `CUSTOMER_OWNED` or `EXPLICITLY_LICENSED`. Supplier-provided images are **ineligible** (ai_input blocked).
- `fn_pia_generation_plan(product_id, deliverables?, market?)` — founder-only; resolves identity + eligible references,
  then per deliverable returns `BLOCKED_NO_ELIGIBLE_REFERENCE` / `READY_PENDING_BUDGET` / `READY_FREE` with adapter, cost
  and the exact dependency; plus overall readiness, total est cost, blocking dependencies, the PIA.11 standard, controls.
- `fn_pia_generation_plan_selftest()` — registry complete (8); all photoreal deliverables require a reference.

Pipeline on generation (when unblocked): plan → `fn_media_prepare_*` → cost gate → adapter (gpt-image-1 / Veo) seeded by
the **eligible** reference → `fn_media_complete_*` into `media_assets` with provenance + rights → auto-inspection
(`evaluate.mjs` + `fn_creative_commercial_acceptance`) → regeneration on fail → **founder acceptance** → launch-safe.
2K–4K via free upscale of gpt-image-1 output.

## 4. Demonstration — Smart Music Boxing Machine (`3a3e39c8…`)
`fn_pia_generation_plan` run as founder returned (honest, not a mock):
- **Eligible references: 0** · ineligible supplier images: **9** (the recorded supplier marketing images — correctly refused as AI references).
- **7 photoreal deliverables → `BLOCKED_NO_ELIGIBLE_REFERENCE`** (studio, lifestyle, product-in-action image, product-in-action video, static ad, UGC video, storefront asset).
- **feature_visualization → `READY_FREE`** (original illustration; explicitly **NOT** a photoreal PIA.11 substitute).
- overall: `PARTIAL_READY`; blocking dependencies: a rights-cleared reference + founder budget.

This is the capability working correctly: it will **not** fabricate appearance from the product name, **not** AI-transform
restricted supplier images, and **not** present geometric illustration as PIA completion.

## 5. Genuine remaining dependencies + budget
1. **A rights-cleared reference image** for the product — founder-owned photography or an explicit licence. This is the
   single unlock for all seven photoreal deliverables (supplier images are ai_input-blocked; EUIP-26680 confirms product
   photos are copyright-protected). £0.
2. **Founder budget authorization** for paid generation once a reference exists. Indicative per product, full set:
   images ~10 × $0.04 ≈ **$0.40**; videos ~4 clips × $1.60 ≈ **$6.40** → **~$7 total (propose $10 hard cap)**. Video also
   needs Gemini billing + the `commercial-video-generate` edge deployed (founder-authorized deploy step).

## 6. Controls
Fail-closed; no paid generation, publishing or deployment performed. PAL, tenant + country isolation, PricesAPI 2,423,
founder-only commercial controls, and the 7-Jan-2027 FE execution list preserved. Programme remains OPEN until genuine
premium storefronts + playable product-in-action videos are founder-reviewed and approved.
