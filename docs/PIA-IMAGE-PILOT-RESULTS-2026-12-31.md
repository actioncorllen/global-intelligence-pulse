# PIA image pilot — actual results (2026-12-31)

Authorized: up to USD $3 image generation. Executed through **Strateloq's own deployed infrastructure** — no external/ChatGPT
substitution, no illustrations presented as finished imagery. Five premium deliverables generated for the Smart Music Boxing
Machine (My Searches product `3a3e39c8`).

## 1. What ran (evidence Strateloq generated these)
- **Generator:** Strateloq n8n workflow `ThMx6bPQUV5p9Cza` ("PIA Pilot Image") → **Gemini 2.5 flash image**
  (`gemini-2.5-flash-image`, Strateloq's Google credential) → uploaded to the private Supabase `pulse-generated-media`
  bucket (Strateloq service-role credential), returning signed URLs. Each run reported real `usageMetadata` (image-in +
  image-out tokens) and `upload_status: 200`.
- **Executions:** v2 studio `30857`, v3 studio `30858`, alt-angle `30859`, detail `30860`, lifestyle `30861`,
  in-action `30862`. (One earlier attempt failed at Gemini with HTTP 400 before generating — $0.)
- **Provider reconciliation:** the *deployed* commercial image executor uses **Gemini 2.5 flash image**, not OpenAI
  gpt-image-1 as my earlier readiness report stated. The report is corrected here to match the live system.

## 2. Deliverables (full-resolution, 1024², in storage)
| # | Deliverable | storage_ref (pulse-generated-media/) |
|---|---|---|
| 1 | Standalone studio hero | pia-pilot/boxing-standalone-v3.png |
| 2 | Alternative angle (¾) | pia-pilot/boxing-altangle-v1.png |
| 3 | Product detail (macro) | pia-pilot/boxing-detail-v1.png |
| 4 | Lifestyle (home playroom) | pia-pilot/boxing-lifestyle-v1.png |
| 5 | Product-in-action (child) | pia-pilot/boxing-inaction-v1.png |

Contact sheet: `docs/benchmarks/pia-pilot-boxing-contactsheet.png`. Full-res copies delivered to the founder.

## 3. Benchmark v1.0 comparison (archived refs: docs/benchmarks/pia-benchmark-v1.0-A-studio.webp, -B-in-action.webp)
Machine-assessable dimensions judged against the 11 criteria; aesthetic acceptance is FOUNDER_REVIEW_REQUIRED.
| Criterion | Studio/angle/detail/lifestyle | In-action |
|---|---|---|
| Photorealism | Strong — real matte-plastic texture, softbox lighting, reflections | Strong — candid, natural light |
| Identity accuracy | Excellent — all 6 identity features exact | Good — structure right; **finish drifted to brushed-silver**, control glyphs approximate |
| Materials | Convincing matte ABS + foam + glossy LED | Good |
| Lighting | Premium studio / warm interior | Natural, plausible |
| Composition | Clean hero / contextual | Dynamic, authentic |
| Physical plausibility | High (depth, wall bracket, mounting) | High |
| Commercial presentation | Premium e-commerce standard | Premium lifestyle standard |
First attempt (v2 studio) was a flat illustration-style render → **rejected** and regenerated (v3) per §4; the regeneration
reached premium photorealism. This proves the reject/regenerate quality loop works and that generation success ≠ acceptance.

## 4. Product identity assessment
All five preserve: circular matte-black wall-mounted body; six foam striking targets in a hexagonal ring; central LED
reading "P03"; control panel (minus / play-pause / plus); blue RGB halos; realistic proportions. #1–#4 are identity-exact.
#5 (in-action) kept structure and layout but rendered the front face brushed-silver instead of matte-black and approximated
the control glyphs — the one identity drift in the set.

## 5. Visual deficiencies + corrective measures
- **In-action finish drift (silver face):** regenerate with explicit "matte-black face, not metal/silver" and exact control
  labels; within remaining budget.
- **Geometry-guide ceiling (§3 finding):** the Strateloq original representation is a GEOMETRY_GUIDE. It is sufficient for
  identity structure and premium imagery, but it cannot lock exact surface finish/materials. A single owned product photo
  would raise fidelity from GEOMETRY_GUIDE → EXACT_APPEARANCE and remove drift like #5. This is the compliant improvement
  path, not a defect in the engine.
- **Minor:** occasional stylization of micro-text; "P03" preserved throughout.

## 6. Asset provenance + permitted usage
- **Input reference:** Strateloq-created original spec/geometry representation (not supplier-derived, no supplier marketing
  images used as a generation input). Rights class: Strateloq-created (CUSTOMER_OWNED), GEOMETRY_GUIDE fidelity.
- **Outputs:** AI-generated via Gemini 2.5 flash image; customer-owned under Google's API terms (reaffirm at commercial
  use). Recorded here with model, prompts, storage refs, and execution IDs as provenance.
- **Permitted usage:** demonstration/evaluation now; live storefront/ad use requires founder commercial acceptance AND the
  existing PAL + `fn_creative_commercial_acceptance` gate. PAL unchanged; no eligibility self-granted; no supplier rights
  assumed or laundered.

## 7. Actual expenditure
6 successful Gemini 2.5 flash image generations × ~$0.039 ≈ **~$0.23** of the **$3.00** ceiling (exact billing on the Google
account). 1 failed attempt = $0. Budget remaining for regenerations: ~$2.77.

## 8. Controls
Generation ran through Strateloq's own authenticated infrastructure. No external imagery substituted. No live publishing, no
ads, no production deployment. PAL, tenant/country isolation, founder-only controls, PricesAPI balance, GOLD records
preserved. PIA.01–PIA.11 remain OPEN pending founder commercial acceptance of these outputs.
