# Skill — Premium AI Product Visual Creation (Strateloq)

Permanent, reusable, version-controlled creative skill for Strateloq's AI Product Visual Intelligence Engine. It transfers
professional commercial product-photography capability into the generation pipeline. The AI models are rendering providers;
Strateloq owns the orchestration, art direction, prompt engineering, model selection, and quality control. **We do not train
a foundation model.** The founder selects the product; Strateloq performs the creative work.

Engine bindings (do not duplicate — reuse):
- Creative Director: `fn_pia_image_creative_direction(product_id, deliverable)` → scene, prompt, negative prompt, aspect, model, rubric.
- Reference resolution + PAL: `fn_pia_resolve_references`, `fn_resolve_authorised_ai_reference`, `fn_asset_use_eligibility`.
- Original reference generator: `scripts/pia/make-original-reference.mjs` (DETAILED_GEOMETRY_GUIDE).
- Model selection (provider-independent): `fn_pia_model_selection(deliverable, tier)` — premium ⇒ OpenAI `gpt-image-2.6-sunburst` (pilot-validated); Gemini fallback; draft ⇒ Gemini. Configurable per request (`body.model`/`quality`/`size`); model retirements are a config change, not code.
- Deployed executors (reuse, do not duplicate): OpenAI `Strateloq - Creative Image Executor` (`xgqAoBnZbI2vwFPW`, `/v1/images/edits` reference-conditioned + `/v1/images/generations` from-spec, persists to storage); Gemini `Strateloq - Gemini Commercial Image Executor` (`OYjIUMd0GS7OanbY`). Pilot/test driver `ThMx6bPQUV5p9Cza` (header-auth). Secure signer edge fn `pia-ref-sign` (service-role / x-strateloq-sign-secret; bucket + path-traversal guarded).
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
Aspects: 1:1, 4:5, 9:16, 16:9 (crop from native square/portrait/landscape). Production resolution: gpt-image-2.6-sunburst generates **native 2K** (`2048x2048` verified real detail), so 2K needs no upscaling; 4K only by upscaling, which adds pixels not captured detail — verify real detail, never claim upscale = more detail.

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

## 10. Pilot-validated premium methodology (2026-12-31 / 2027-01-01) — apply automatically to future products
**Decisive lesson: the "CGI render" look was the MODEL, not the reference or prompt.** On the identical Strateloq reference and
the identical photographic prompt, Gemini 2.5 flash image scored 66 (looks_like_photo=false, CGI critical-fail) while OpenAI
`gpt-image-2.6-sunburst` scored 92–93 (looks_like_photo=true, no critical fail). So: **premium photographic ⇒ gpt-image-2.6-sunburst,
quality `high`** (Gemini retained for drafts/graphics). `gpt-image-1` is retired (2026-10-23) — never use.

Validated settings: `/v1/images/edits` (reference-conditioned, preserves exact identity) OR `/v1/images/generations`
(from verified specification, no reference — used for cross-category where no reference exists). Native sizes `1024x1024`,
`1024x1536`, `1536x1024`, and **native `2048x2048` (genuine 2K)**. Persist every output to `pulse-generated-media`.

Winning anti-CGI photographic prompt pattern (records the exact techniques that moved CGI→photo):
> "authentic professional STUDIO PRODUCT PHOTOGRAPH … on a full-frame DSLR with a 100mm macro lens at f/8 — a real photograph
> of a real physical product, NOT a 3D render, NOT CGI. Preserve exactly: <verified features>. True-to-life material
> microtexture and subtle surface imperfections, natural soft softbox lighting with realistic specular highlights and a soft
> contact shadow, shallow real-lens depth of field, fine photographic grain, accurate colour. Remove glowing neon outlines,
> perfectly uniform plastic, exaggerated reflections or synthetic render cues. Seamless neutral studio background.
> Indistinguishable from a real catalogue product photograph."
In-action adds: real gym/context, believable ADULT athlete mid-action with correct anatomy/scale and genuine product contact,
35mm lens, cinematic-but-natural lighting, realistic skin texture and fabric folds.

Validated results (operational evaluator, real pixels, threshold 90):
| Deliverable | Model | Size | Total | Notes |
|---|---|---|---|---|
| Standalone studio (boxing) | gpt-image-2.6-sunburst | 1024² | 93 | photo=true, 6 pads, P03, no critical fail |
| Adult in-action (boxing) | gpt-image-2.6-sunburst | 1536×1024 | 92 | photo=true, believable athlete/scene |
| Native 2K studio (boxing) | gpt-image-2.6-sunburst | 2048² | 91 | genuine 2K detail |
| Cross-category wallet (from spec, no reference) | gpt-image-2.6-sunburst | 1024² | 92 | proves reuse with zero product-specific code |

Cost discipline: gpt-image output is token-billed; record per-generation token usage; stay within the standing $3 pilot
ceiling; prefer the minimum generations that demonstrate/validate. Gemini remains the low-cost draft tier.

## 11. Identity-fidelity architecture + category art direction (2027-01-01) — critical correction

**Critical lesson — an internally generated reference NEVER establishes exact-product identity.** The earlier boxing
"canonical reference" (v5) was itself AI-generated and carried WRONG features (black 5-spoke wheel pads, a central round red
"P03" display, uniform blue LED rings, a flat glossy body). The identity validator scored it 95–100 because it compared the
output to that AI reference — i.e. it measured *consistency with the wrong reference*, not *fidelity to the real product*.
The actual discovered product (verified from the permitted discovery image) is completely different: a **curved sculpted
bulbous petal-shaped matte body; six grey pads each with a keyhole/teardrop cutout; a central multicolour RGB rainbow
chevron burst; multicolour LED ring accents; a top-centre SPEED/ON-OFF/MODE module with a light digital display; grey
triangle markers**. (This supersedes the "6 pads / P03" descriptors in §10's results table.)

**Always separate these five things — never conflate them:**
1. **IDENTITY_FIDELITY_TO_EVIDENCE** — match to *real verified product evidence* (captured reference or facts observed from a
   permitted discovery image). This is the only dimension that establishes exact-product identity. CRITICAL gate.
2. **CANONICAL_CONSISTENCY** — match to an internal generated reference (drives look consistency; NOT identity).
3. **CROSS_SCENE_CONSISTENCY** — match across the product's own generated scenes.
4. **PHOTOREALISM / material / lighting / composition / commercial presentation** — aesthetic quality.
5. **RIGHTS_AND_PROVENANCE** — Strateloq-original, no restricted supplier pixels used as a generation input. CRITICAL gate.

A critical failure of (1) or (5) overrides any aesthetic score. Encoded in `fn_pia_evaluation_dimension_registry()`;
identity resolution enforced by `fn_pia_identity_resolution_status` (AI `GEOMETRY_GUIDE` reference alone →
`canonical_consistency_only`, commercial use = false).

**Verified-facts workflow (reusable, category-independent, no routine manual uploads):**
observe the permitted discovery image (never sent to any external generator) → `fn_pia_set_verified_identity_facts(product,
facts, evidence_basis)` (basis: VERIFIED_FIRST_PARTY_CAPTURE | MANUFACTURER_SPEC | DISCOVERY_IMAGE_OBSERVED) → the fact correction
propagates automatically through `fn_pia_identity_spec` → `fn_pia_image_creative_direction` → generation. Fixing the facts once
corrects every downstream deliverable. Generate from-specification when no captured reference exists; the supplier image is
never a generator input.

**Per-category professional art direction** (`fn_pia_category_art_direction`, woven into the Creative Director): each category
gets its own lighting, lens, colour grading, composition and negative-prompt additions — the engine ADAPTS, it does not impose
one universal style.

| Category | Lighting | Lens | Grading | Composition |
|---|---|---|---|---|
| fitness_smart_exercise | softbox key 45° + cool rim | 50mm low hero | punchy, true blacks, vivid LEDs | dynamic performance hero |
| consumer_electronics | softbox + gradient reflector | 85mm macro | neutral, cool-clean | precise hero, negative space |
| beauty_wellness | soft wraparound beauty light | 100mm macro | warm, editorial, soft rolloff | elegant, tactile detail |
| fashion_lifestyle | editorial directional, shadow shaping | 85mm | aspirational, filmic | editorial negative space |
| automotive | long softbox sweep / light-tent | 35mm + 85mm | deep, glossy, cinematic | low dramatic hero |
| home_living | soft natural window + bounce | 35mm | warm, inviting, lived-in | contextual lifestyle |

**Corrected-facts result (boxing, 2027-01-01):** from-spec standalone `corrected-standalone-v6` and reference-conditioned
`corrected-inaction-v6` now reproduce the real product (keyhole pads, RGB-rainbow chevrons, SPEED/ON-OFF/MODE, sculpted body).
Identity fidelity is assessed against the actual discovery evidence by the founder/agent (the supplier image cannot go to an
external evaluator), separate from the automated aesthetic/consistency scores.
