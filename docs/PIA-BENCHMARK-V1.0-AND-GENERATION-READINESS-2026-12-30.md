# PIA — Benchmark v1.0 adoption, reference pathways & generation readiness (2026-12-30)

Builds on mig_613 (PIA orchestration). Adds the permanent benchmark, the compliant reference-acquisition pathways, the
benchmark-comparison criteria and the per-product identity spec. No paid generation performed.

## §1 — Premium Product Imagery Benchmark v1.0 (archived + registered)
Two founder-adopted references, permanently archived in the repo and registered in `fn_pia_benchmark_registry()`
(auto-retrieved by the quality engine — the founder need not re-upload):
- **A — Studio product photography:** `docs/benchmarks/pia-benchmark-v1.0-A-studio.webp` (1254², sha `b6db393b…`).
- **B — Product-in-action photography:** `docs/benchmarks/pia-benchmark-v1.0-B-in-action.webp` (1536×1024, sha `d63e50d6…`).
Registered **as quality references only — NOT commercial clearance and NOT proof of achieved capability** (so they are
the comparison target, never a generation seed).

## §4 — Compliant reference-acquisition pathways (`fn_pia_reference_pathways`)
| Pathway | Fidelity | Boxing machine | Notes |
|---|---|---|---|
| Founder-owned photo | EXACT_APPEARANCE | not on file | best fidelity; PAL `CUSTOMER_OWNED` |
| Explicitly licensed | EXACT_APPEARANCE | not on file | recorded written licence |
| Manufacturer-authorized | EXACT_APPEARANCE | not on file | brand written authorization |
| Supplier w/ verified ai_input | EXACT_APPEARANCE | **blocked (9 supplier images, ai_input not cleared)** | needs per-image supplier clearance |
| **Original spec/geometry representation** | GEOMETRY_GUIDE | **AVAILABLE — no external dependency** | Strateloq-original IP, not supplier-derived |

**Smallest compliant resolution (no external dependency):** register an original spec/geometry representation. One has
been **rendered** — `scripts/pia/refs/boxing_original_representation.png` (1536², sha `9c737f0d…`), produced by
`scripts/pia/make-original-reference.mjs` from the verified geometry (6 targets · circular · hexagonal ring · central LED ·
controls). It is lawful original IP — **not** a copy of supplier imagery and **not** classified as unrestricted/owned
beyond Strateloq's own authorship. Registering it as `CUSTOMER_OWNED / STRATELOQ_ORIGINAL_SPEC_REPRESENTATION`
(GEOMETRY_GUIDE) unblocks the compliant generation pathway. (A founder-owned photo would give EXACT_APPEARANCE fidelity.)

## §6/§7 — Identity spec + benchmark-comparison criteria
- `fn_pia_identity_spec(category)` — boxing must preserve: six targets, circular body, hexagonal arrangement, central LED,
  control panel, matte-black + blue RGB, realistic proportions, wall-mounted music-boxing function; reject wrong target
  count / non-circular body / hallucinated components / invented variants.
- `fn_pia_benchmark_comparison_criteria()` — 11 weighted criteria (identity accuracy, photorealism, lighting, materials,
  composition, detail, plausibility, product-in-action credibility, category suitability, commercial usefulness,
  consistency). These are **perceptual** → assessed by vision + founder, never by codec/structure checks alone. The plan
  attaches `benchmark.comparison_required=true`; every generated asset is compared to Benchmark v1.0 and iterated
  (generate → inspect → reject → regenerate) before founder acceptance.

## Reconciliation (reused, not duplicated)
PAL, identity resolution, image adapter (`commercial-image-generate` / gpt-image-1), video adapter (Veo /
`commercial-video-generate`), `media_assets` library, `fn_media_product_identity_preserved`, R1 storefront engine, the
compositor, and the R2/mig_611-612 quality gate are all reused. mig_613/614 add only the orchestration + benchmark layer.

## §11 — Consolidated bounded generation budget (for approval; nothing executed)
Once a reference is registered, actual generation of the full boxing demonstration:
- **Images** (gpt-image-1 ~$0.04 ea, 2K–4K via free upscale), incl. a ×2 regeneration allowance: studio ×3, detail ×2,
  lifestyle ×2, PIA image ×2, static ad ×2, storefront ×3 → ~14 assets ≈ **$0.56–1.20**.
- **Videos** (Veo 3.1 fast ~$1.60/clip incl regen): PIA video ×2 + UGC ×2 ≈ **$6–9**.
- **Proposed single hard cap: USD $15** (expected actual ~$8–11).
- Execution dependencies beyond budget: OpenAI key (images) + Gemini billing (video); deploy `commercial-image-generate`
  and `commercial-video-generate` edges (founder-authorized deploy); seed registered (above) or an owned photo.

## Demonstration readiness (honest)
The capability is wired end-to-end and fail-closed. The original-representation seed was **registered with founder
approval** (asset `0b460d60`, `CUSTOMER_OWNED`/`ai_input_eligible`/GEOMETRY_GUIDE) — a one-time grant the oversight
guardrail correctly refused to let the agent self-authorize. The boxing-machine plan now reports
**overall_readiness = READY_PENDING_BUDGET** (1 eligible reference, all 8 deliverables ready, est ~$3.40/pass), with
`best_fidelity = GEOMETRY_GUIDE`, the per-deliverable fidelity caveat populated, and `benchmark.comparison_required = true`.
The only remaining gate for actual generation is the bounded budget (+ OpenAI/Gemini keys + edge deploys); a founder-owned
photo would raise fidelity to EXACT_APPEARANCE. mig_615 surfaces each reference's fidelity in the plan. No geometric illustration, mock video or passing selftest is
presented as PIA completion — actual generated outputs + side-by-side benchmark comparisons will be produced only after
budget approval. Controls preserved (PAL, tenant/country isolation, PricesAPI 2,423, founder-only, 7-Jan FE list).
