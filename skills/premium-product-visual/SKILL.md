# Skill — Premium AI Product Visual Creation (Strateloq)

Permanent, reusable, version-controlled creative skill for Strateloq's AI Product Visual Intelligence Engine. It transfers
professional commercial product-photography capability into the generation pipeline. The AI models are rendering providers;
Strateloq owns the orchestration, art direction, prompt engineering, model selection, and quality control. **We do not train
a foundation model.** The founder selects the product; Strateloq performs the creative work.

Engine bindings (do not duplicate — reuse):
- Creative Director: `fn_pia_image_creative_direction(product_id, deliverable)` → scene, prompt, negative prompt, aspect, model, rubric.
- Reference resolution + PAL: `fn_pia_resolve_references`, `fn_resolve_authorised_ai_reference`, `fn_asset_use_eligibility`.
- Original reference generator: `scripts/pia/make-original-reference.mjs` (DETAILED_GEOMETRY_GUIDE).
- Deployed executor: Gemini 2.5 flash image via n8n (`Strateloq - Gemini Commercial Image Executor`); pilot driver `ThMx6bPQUv5p9Cza` (header-auth secured).
- Quality rubric: `fn_pia_visual_quality_rubric()` (weighted, threshold 90, critical-fail overrides, vision-judge prompt).
- Benchmarks: `fn_pia_benchmark_registry()` → `docs/benchmarks/pia-benchmark-v1.0-A-studio.webp`, `-B-in-action.webp` (comparison references, NEVER generation inputs).

## 1. The reference is the root cause of quality
A simplified reference → a simplified output. The generation model faithfully reproduces whatever detail the reference
carries. The decisive lesson from the pilot: raising the reference from a plain disc to a DETAILED_GEOMETRY_GUIDE that
encodes the real verified features (segmented body, 5-spoke pads, beaded LED dot-rings, perforated grilles, central hub,
two-tone materials) moved the score from ~54 to ~90. Always:
1. Pull verified product facts (geometry, components, materials, controls, colours) from workspace intelligence and the
   founder-approved benchmark (as a product-fact reference for authoring — never as a model input).
2. Encode them in an original Strateloq representation (PAL-safe, not supplier-derived). Separate verified facts from
   creative choices and unknowns. Never infer a missing fact from an AI output and call it verified.
3. If exact appearance genuinely cannot be established PAL-compliantly, report the specific missing evidence and continue
   on eligible products. Manual founder photography stays optional.

## 2. Studio recipe (match/exceed Benchmark A)
> Ultra-premium photorealistic commercial studio PHOTOGRAPH of the exact <product>. Use the reference ONLY for structure;
> render as a real photographed physical object. Preserve EXACTLY: <verified feature list>. Near-front three-quarter angle;
> product fills ~80% with clean margins. Premium seamless dark charcoal background. Controlled softbox lighting with a cool
> blue rim glow and a subtle warm rim light, realistic reflections, natural contact shadow, true-to-life material
> microtextures. Believable depth, precise edges. No people/accessories/added components/text/watermarks. Flagship product
> photography — NOT a vector illustration, simplified icon, or generic CGI render.

## 3. Product-in-action recipe (match/exceed Benchmark B)
> Premium photorealistic commercial campaign PHOTOGRAPH of the exact <product> performing its verified function. Preserve
> EXACTLY: <verified feature list>. Place in <category environment>. A believable ADULT user interacts naturally — correct
> anatomy, posture, hand placement, scale, real physical contact. Cinematic lighting, realistic shadows, controlled depth
> of field, wide framing; product prominent. Reject distorted anatomy, impossible contact, fabricated functionality,
> invented components, misleading scale, text/watermarks. NOT CGI, NOT illustration.

## 4. Deliverable library
standalone studio · alternative angle (three-quarter/side; invent no unseen parts) · product detail / macro · lifestyle ·
product-in-action · feature/benefit · desktop & mobile storefront hero · conversion static ad · platform variants.
Aspects: 1:1, 4:5, 9:16, 16:9. Production resolution target 2K–4K (upscale after generation; verify real detail).

## 5. Category creative intelligence (adapt, don't force one look)
| Category | Direction |
|---|---|
| Technology / automotive | precision, engineering, technical detail |
| Fitness / sports | authentic movement, energy, realistic usage |
| Beauty / wellness | refined textures, sensory, product education |
| Fashion / lifestyle | editorial styling, realistic materials, aspiration |
| Home / living | natural light, warm context, benefits |

## 6. Quality inspection (genuine, pixel-based) — `fn_pia_visual_quality_rubric()`
Weighted /100: identity 25, photorealism 15, materials 10, lighting 10, composition 10, physical plausibility 10, detail 5,
category 5, commercial 5, consistency 5. Critical-fail overrides cap the score below threshold (wrong identity, missing
components, wrong geometry, unsupported functionality, variant/colour drift, distorted anatomy, impossible interaction,
CGI-when-photo-required, rights/provenance unresolved). Target ≥90 AND match/exceed the benchmark AND founder acceptance.
A vision model inspects pixels vs the benchmark; API success ≠ acceptance.

## 7. Correction & regeneration loop
Generate → inspect (pixels) → compare to benchmark → diagnose → targeted correction (restore missing components, fix
proportions/materials/finish/control geometry, remove bad reflections, fix anatomy, improve visibility/lighting, remove
colour drift) → regenerate (never identical instructions) → re-inspect → accept/reject. Bounded retries + expenditure
ceiling + transparent failure + preserved history. Record accepted & rejected examples to improve strategies.

## 8. Canonical appearance & provenance
Once a studio image is verified accurate and reuse-permitted, register it as an approved canonical reference to hold
consistency across angles/detail/lifestyle/action/storefront/ads/video. A generated canonical must never be the sole
evidence of exact identity. Record provenance: inputs + permissions, model + version, settings, prompts, output hash,
quality result, regeneration history, founder approval. AI generation is not automatic proof of exclusive copyright.

## 9. Rights & security
Inputs must be PAL-eligible (owned / first-party-original / licensed / per-image-cleared); supplier images are ai_input-
blocked. Preserve Discovery/Store/Ad permission independence. Generation runs only through authenticated infrastructure
(founder-only edge or the secured executor webhook — never an unauthenticated route to paid generation/privileged storage).
