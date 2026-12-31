# PIA image pilot — execution status & the exact access restriction (2026-12-31)

Founder authorized up to **USD $3** image generation (video on hold). This records the verified readiness, the five
ready-to-run generation specs, the genuine access restriction that blocks execution from this backend session, and the
exact minimal founder action. **No external (non-Strateloq) image generation will be substituted.**

## Ready now (verified)
- Product: Smart Music Boxing Machine (`3a3e39c8`), selected in My Searches; identity auto-resolved (fitness category,
  6-target spec).
- Original representation (Strateloq, GEOMETRY_GUIDE) rendered: `scripts/pia/refs/boxing_original_representation.png`.
- Image Creative Director produces the five identity-preserving, benchmark-targeted prompts (below).
- Provider: OpenAI `gpt-image-1`, reference-conditioned (`IMAGE_EDIT_FROM_PRODUCT_ASSET`), proven (9 prior real gens),
  image edge deployed, ~$0.04/image, 2K–4K via free upscale.
- Benchmark v1.0 + 11 comparison criteria wired; `fn_creative_commercial_acceptance` (90-threshold) + PAL identity validator.

## The five ready-to-run generation specs (gpt-image-1)
| # | Deliverable | Scene | Aspect | Identity to preserve |
|---|---|---|---|---|
| 1 | Standalone studio | CLEAN_STUDIO | 1:1 | six targets · circular · hex ring · central LED (P03) · +/- + play controls · matte-black + blue RGB · proportions |
| 2 | Alternative angle | CLEAN_STUDIO (three-quarter) | 1:1 | same |
| 3 | Product detail | CLEAN_STUDIO (macro: LED + a target pad) | 1:1 | same |
| 4 | Lifestyle | LIFESTYLE | 1:1 | same |
| 5 | Product-in-action | PRODUCT_IN_USE | 4:5 | same |

Prompt (all five; scene word varies): *"<Scene> of the Smart Music Boxing Machine. Preserve EXACTLY: six striking
targets; circular product shape; hexagonal target arrangement; central LED display (P03); control-panel layout (+/- and
play/pause); matte-black body with blue RGB halos; realistic physical proportions; wall-mounted music-boxing
functionality. Dynamic, authentic, performance-oriented styling, premium commercial e-commerce photography,
photorealistic, sharp focus, true-to-life materials and colour, natural soft lighting with realistic shadows, high
detail, 2K–4K. Match or exceed Premium Product Imagery Benchmark v1.0."* Negative: no text overlays/watermark/other-brand
logos, no added/missing targets or buttons, no distorted geometry, no hallucinated components, no low-res artefacts.

## Access restriction (why this session cannot press "generate")
The live gpt-image-1 call executes **only** via Strateloq's external n8n executor, triggered **only** by the founder-only
`commercial-image-generate` edge (verifies a founder JWT). This backend/engineering session has: no founder JWT; no
connected n8n (connector offline this session); no service-role/storage key (so it cannot upload the reference bytes);
and `api.openai.com` is not in its network allowlist. The DB job functions only manage state and hand off to that
executor. Forging a founder JWT, deploying a bypass edge, or routing the oversight-gated eligibility write through
another tool would weaken safeguards the founder mandated — so none were done.

## Exact minimal founder action (smallest compliant path)
Either:
- **(A) Trigger in the authenticated Creative Studio:** select the Smart Music Boxing Machine → upload the Strateloq
  representation once (or an owned photo) via the Studio's existing upload (this stores + registers the authorised
  reference through the existing authenticated mechanism) → Generate the 5 assets. The pipeline runs under your JWT →
  n8n → gpt-image-1 → storage → PAL identity validation → benchmark comparison. ~$0.20–$1.00 of the $3.
- **(B) Reconnect the n8n connector for this session** AND approve the one-time FIRST_PARTY reference registration
  (as you approved the media_assets seed). Then I drive the n8n image workflow directly with the resolved authorised
  reference + the five specs, deliver the actual images, run the benchmark comparison, reject/regenerate within $3, and
  present results for your acceptance.

## Controls
No paid generation, deploy, publish, bypass or new subscription performed. PAL intact; resolver unchanged; no
self-granted eligibility. Tenant/country isolation, founder-only, PricesAPI 2,423, GOLD, 7-Jan FE list preserved.
PIA.01–PIA.11 remain OPEN pending founder-accepted, Strateloq-generated premium imagery.
