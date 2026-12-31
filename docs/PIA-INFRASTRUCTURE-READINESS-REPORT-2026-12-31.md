# PIA Infrastructure Readiness Report (2026-12-31)

One evidence-backed report per §10. Preserves commits 45d5077/68687e1/17fcf0a + migrations 613–615 and all prior work.
New this round: mig_616–618. Governing principle: **the founder selects the product; Strateloq performs the creative work.**

## A. Existing verified infrastructure (source-exists vs DEPLOYED vs CONNECTED vs actual-quality)
| Component | State | Evidence |
|---|---|---|
| OpenAI image adapter (`gpt-image-1`) | **DEPLOYED + CONNECTED** | edges `commercial-image-generate` (v43) + `creative-image-execute` (v37) ACTIVE; 9 prior real `PULSE_GENERATED_IMAGE/OPENAI_GPT_IMAGE` assets |
| Reference resolution (deployed edge) | DEPLOYED | `fn_resolve_authorised_ai_reference` (reads `product_image_assets`; fail-closed; supplier images never generative) |
| Gemini/Veo video | CONNECTED; edge **NOT deployed** | 1 prior real `GEMINI_VEO_VIDEO` asset ($1.60 run); `commercial-video-generate` not in deployed list |
| Self-hosted compositor | DEPLOYED | `STRATELOQ_VIDEO_COMPOSITION` ($0), `scripts/ad-compositor` |
| Product identity / consistency | DEPLOYED | `fn_media_product_identity_preserved`; n8n Gemini identity validator in the image edge |
| Automated reference resolution (PIA) | BUILT | `fn_pia_resolve_references` (mig_616) |
| PIA orchestration + plan | BUILT | `fn_pia_generation_plan` (mig_613–615) |
| AI Creative Director — video | DEPLOYED | `fn_video_creative_director_plan` |
| AI Creative Director — **images** | **BUILT this round** | `fn_pia_image_creative_direction` (mig_618) — was missing |
| Commercial asset library | DEPLOYED | `media_assets` + `product_image_assets` + `fn_register_generated_commercial_asset` |
| Quality judge | BUILT/DEPLOYED | `evaluate.mjs` + `fn_creative_commercial_acceptance` (mig_611/612, 90-threshold) + PAL identity validator |
| Benchmark + regeneration | BUILT | Benchmark v1.0 registry + 11 criteria (mig_614); regeneration loop in the plan |
| Store Creation / Ad Studio | DEPLOYED | R1 engine (`mode=owned`) + compositor |

## B. Defects found + corrected (routine engineering, §9)
1. **Two-store disconnect (root cause):** the deployed image edge resolves references from `product_image_assets`, but the
   PIA seed was registered in `media_assets` → `fn_resolve_authorised_ai_reference` returned `NO_AUTHORISED_REFERENCE`.
   Fix: `fn_pia_register_first_party_reference` (mig_618) bridges a Strateloq-original representation into
   `product_image_assets` as `FIRST_PARTY_OWNED` (the lane the resolver already accepts). **I did not weaken the resolver.**
2. **Category mapping:** boxing's raw category `tiktok_shop_product` fell to a generic identity spec → fixed (mig_617) so it
   resolves to `fitness_smart_exercise` with the 6-target identity checklist.
3. **Fidelity surfacing:** plan now shows GEOMETRY_GUIDE vs EXACT_APPEARANCE (mig_615).
4. **Missing image Creative Director / prompt engineering:** built (mig_618).

## C. Actual provider + model readiness (§3)
| Provider | Model | Deployed | Connected | Reference-conditioning | Identity | Res/Aspect | Cost | Benchmark-capable? |
|---|---|---|---|---|---|---|---|---|
| OpenAI | gpt-image-1 | ✅ | ✅ (9 gens) | ✅ IMAGE_EDIT_FROM_PRODUCT_ASSET | PAL validator post-gen | ≤1536²; 1:1/4:5/9:16/16:9; 2K–4K via free upscale | ~$0.04/img | **Yes** — class matches Benchmark v1.0; no upgrade/new provider needed |
| Gemini Veo 3.1 fast | veo-3.1-fast | ⛔ deploy needed | ✅ ($1.60 run) | ✅ image-to-video | SEED_ONLY→review | 720/1080p; 9:16/1:1/16:9 | ~$0.10–0.40/s | plausible motion; identity needs review |
| Strateloq compositor | ffmpeg | ✅ | ✅ | n/a | exact stills | 1080p+ | $0 | assembly only (not generation) |

Commercial-use/output ownership: gpt-image-1 outputs are commercially usable and owned by the API customer under OpenAI's
current terms (to be reaffirmed at pilot time); recorded as `PULSE_GENERATED_IMAGE` with full provenance. No new subscription needed.

## D. My Searches integration status (§4)
`fn_pia_resolve_references` auto-resolves, from existing records only: product identity, supplier + variant identity,
specs/category, PAL eligibility, geometry sufficiency, strongest pathway, and **reuses approved references without
re-requesting**. Verified on two categories (boxing → fitness REUSE; dash cam → vehicle, supplier id resolved). The image
Creative Director then produces the identity-preserving, benchmark-targeted prompt per deliverable. **Manual founder
photography is optional, not required** (the original-representation pathway needs no upload).

## E. Benchmark evaluation readiness (§6)
Benchmark v1.0 (A studio + B in-action) archived in `docs/benchmarks/`, registered + auto-retrieved via
`fn_pia_benchmark_registry`, integrity by sha; 11 comparison criteria in `fn_pia_benchmark_comparison_criteria`. **Not** a
generation input. A passing API response/selftest is explicitly **not** acceptance — perceptual criteria are judged by
vision + founder against the benchmark.

## F. Commercial rights pathway (§7)
Inputs: authorised references only (owned / first-party-original / licensed / per-image-AI-cleared); supplier images are
`ai_input`-blocked; names never infer appearance. Outputs: owned per OpenAI terms, recorded with provenance + identity
binding + generation history; storefront/ad eligibility gated by PAL + `fn_creative_commercial_acceptance` + founder
acceptance. No AI-transformation "rights laundering"; no self-granted permissions; the eligibility-granting write remains
founder-authenticated.

## G. Remaining external dependencies → ONE consolidated pilot authorization (§9)
Everything non-chargeable and buildable is done. The **image pilot** needs only:
- **Exact missing authorization:** (1) a one-time founder-authenticated step to make the Strateloq-original representation
  an authorised reference the deployed edge can use — upload the representation PNG (`scripts/pia/refs/boxing_original_
  representation.png`) to the `pulse-generated-media` bucket + call `fn_pia_register_first_party_reference` (this session
  cannot read the service-role key to upload, and the registration is the oversight-protected eligibility grant);
  (2) authorization of the bounded image budget + opening the image cost-gate. **No new credentials; image edge already deployed.**
- **Selected model:** OpenAI `gpt-image-1`, reference-conditioned (IMAGE_EDIT_FROM_PRODUCT_ASSET), 2K–4K via free upscale.
- **Planned outputs:** 5 — standalone studio, alternative angle, product detail, lifestyle, product-in-action (per §8).
- **Est cost per output:** ~$0.04.
- **Regeneration allowance:** ≤2 per deliverable (benchmark-driven).
- **Maximum pilot expenditure:** **USD $3 hard cap** (covers the 5 + ~10 regenerations).
- **Expected deliverables:** 5 identity-validated, Benchmark-v1.0-compared pilot images for founder acceptance; then the
  same infrastructure demonstrated on a 2nd-category product (dash cam).
- **Video pilot (separate, optional):** additionally deploy `commercial-video-generate` + a video budget (~$6–9).

## H. Controls
No paid generation / deploy / publish / new subscription performed. PAL intact (resolver unchanged; eligibility not
self-granted). Tenant + country isolation, founder-only, provider budgets, PricesAPI 2,423, GOLD records, and the
7-Jan-2027 FE list preserved. PIA.01–PIA.11 remain OPEN until Strateloq generates premium commercial imagery the founder accepts.
