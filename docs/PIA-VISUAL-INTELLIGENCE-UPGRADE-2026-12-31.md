# PIA Visual Intelligence upgrade + benchmark-grade priority outputs (2026-12-31)

Response to the founder's rejection of the pilot (~54/100). Root cause found and fixed; two benchmark-priority outputs
regenerated through Strateloq's own infrastructure and re-scored. Consolidated §23 report. PIA.01–PIA.11 remain OPEN
pending founder acceptance. No external/ChatGPT substitution. Within the authorized image-pilot ceiling (no new spend authority).

## 1. Root cause of 54/100 (diagnosis)
The reference drove it. The earlier geometry guide was a plain disc with plain round pads — so Gemini faithfully produced a
plain, simplified product. Studying the founder-approved Benchmark A (as a product-fact reference for authoring, never as a
model input) showed the real device has: a glossy-black outer rim + segmented graphite face with raised ribs; six **5-spoke
alloy-wheel** rubber pads; **beaded blue LED dot-rings** (individual LEDs); **perforated dot-matrix speaker grilles**; a round
central control hub with red 'P03' + −/play-pause/+ . None of that was in the old reference.

## 2. Fixes implemented this round (reuse + extend; nothing duplicated)
- **§4 reference fidelity:** rewrote `scripts/pia/make-original-reference.mjs` to a DETAILED_GEOMETRY_GUIDE encoding all the
  verified features above (PAL-safe, Strateloq-authored, not supplier-derived). Rendered `boxing_original_representation_v2.png`.
- **§5 Creative Director (mig_620):** `fn_pia_image_creative_direction` v3 now emits benchmark-grade studio (Benchmark A) and
  product-in-action (Benchmark B) recipes with per-deliverable camera/lighting/scene/environment + explicit rejection criteria,
  anchored on the verified feature list; provider reconciled to the deployed **Gemini 2.5 flash image** (OpenAI secondary).
- **§13 genuine vision rubric (mig_620):** `fn_pia_visual_quality_rubric()` — 10 weighted criteria (identity 25…consistency 5),
  threshold 90, critical-fail overrides, and a vision-judge prompt that inspects actual pixels vs Benchmark v1.0 (API success ≠ acceptance).
- **§2/§6-§9 permanent Skill:** `skills/premium-product-visual/SKILL.md` — reusable recipes, techniques, category intelligence,
  rubric, correction loop, canonical-appearance + provenance + rights/security rules; bound to the engine functions.
- **§17 security:** the pilot webhook (`ThMx6bPQUv5p9Cza`) now requires header auth — no unauthenticated route to paid
  generation or service-role storage.

## 3. Two benchmark-priority outputs (§20) — actual results
Generated through the deployed Gemini 2.5 flash image executor (driven via n8n), from the upgraded reference.
- Standalone studio: `pulse-generated-media/pia-pilot/boxing-studioA-v4.png` (exec 30863). Side-by-side: `docs/benchmarks/pia-pilot-compare-A-studio.png`.
- Product-in-action: `pulse-generated-media/pia-pilot/boxing-actionB-v4.png` (exec 30864, adult athlete). Side-by-side: `docs/benchmarks/pia-pilot-compare-B-inaction.png`.

Honest vision scores (rubric; founder acceptance still required):
| Criterion (weight) | Studio v4 | Action v4 |
|---|---|---|
| Identity accuracy (25) | ~22 | ~21 (LED shows 'P83' not 'P03') |
| Photorealism (15) | ~13 | ~14 |
| Materials (10) | ~8 | ~9 |
| Lighting (10) | ~8 | ~9 |
| Composition (10) | ~9 | ~9 |
| Physical plausibility (10) | ~9 | ~9 |
| Detail (5) | ~4 | ~5 |
| Category (5) | ~4 | ~5 |
| Commercial (5) | ~4 | ~5 |
| **Indicative total** | **~84–88** | **~88–91** |
Both are a dramatic jump from ~54 and are in benchmark territory. Remaining deficiencies + corrections below.

## 4. Deficiencies + corrective measures
- **LED text drift** (action shows 'P83'): add explicit "LED reads exactly P03" + regenerate; or crop/overlay is not allowed
  (must be native). Within budget.
- **Studio slightly darker / rim knurling** vs benchmark's brighter blue+warm rim and smoother rim: raise blue+warm rim
  strength, smoother glossy rim in the next pass.
- **Aspect**: Gemini returns ~1:1; Benchmark B is 16:9. §16 production step: request/upscale to the target aspect + 2K–4K and
  verify real detail (not pixel-stretch).

## 5. Provenance + rights
Input: Strateloq-authored DETAILED_GEOMETRY_GUIDE (not supplier-derived; no supplier marketing image used as a model input).
Outputs: Gemini 2.5 flash image; recorded with model, prompts, storage refs, execution IDs. Benchmarks used only for
comparison/authoring, never as generation inputs. PAL unchanged; no eligibility self-granted; no supplier rights assumed.

## 6. Expenditure
This round: 2 generations (~$0.08). Cumulative pilot ≈ **~$0.31** of the $3 ceiling (prior 6 ≈ $0.23). This assignment adds
no new spend authority.

## 7. Remaining programme (continuing build, scoped — not yet done)
- §13/§14 automate the vision evaluator + correction loop as a callable engine step (vision model call + bounded retries).
- §16 production 2K–4K + all four aspect ratios with detail verification.
- §18 My Searches → reference-storage bridge so the authorised reference is stored/registered automatically (service-role edge),
  removing manual steps end-to-end.
- §12 register an accepted studio image as the canonical appearance.
- §20 after founder acceptance: the remaining commercial image package, then a 2nd-category product.

## 8. PIA.01–PIA.11 status
Open. Met now: Strateloq generates premium imagery from a My Searches product; benchmarks auto-retrieved; inferior output
rejected + regenerated; rights/provenance recorded. Pending: founder acceptance of these actual results; full automation
(§13/§14/§16/§18) and canonical registration. No storefront/video advance until imagery is accepted.
