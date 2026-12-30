# PIA — automated reference resolution, reusability & ONE consolidated execution authorization (2026-12-30)

Builds on mig_613–615. Preserves commits 45d5077/68687e1/17fcf0a. No paid generation performed.

## §1–2 Automated reference resolution (mig_616 + mig_617)
`fn_pia_resolve_references(product_id)` — **read-only** (it never writes or self-grants PAL eligibility; that stays a
founder-authenticated one-time step the oversight guardrail protects). On product selection it auto-resolves, from
existing workspace records only (no new provider call): the product record, product + supplier identity, specs, PAL
eligibility of existing assets, geometry sufficiency, the strongest permitted reference pathway, and whether an approved
eligible reference can be **REUSED without re-requesting**. `fn_pia_category_map` maps a product to its PIA category from
title + raw category (so `tiktok_shop_product` + "boxing" → `fitness_smart_exercise`), making `fn_pia_identity_spec` and
geometry checks accurate. Supplier images are never treated as AI-eligible; characteristics are never fabricated.

## §4 Reusability — demonstrated on two categories (no hardcoding)
| Product | Resolved category | Eligible refs | Geometry | Recommended action |
|---|---|---|---|---|
| Smart Music Boxing Machine (`3a3e39c8`) | fitness_smart_exercise | 1 (registered original seed) | SUFFICIENT | **REUSE_EXISTING_ELIGIBLE** (no re-request) |
| 3-Channel Dash Cam (`66b60d77`) | vehicle_electronics | 0 | SUFFICIENT | AUTO_CREATE_ORIGINAL_REPRESENTATION (supplier id `1980170173102026754` resolved from records) |
The representation worker (`scripts/pia/make-original-reference.mjs --kind`) is category-aware — it rendered a distinct
dash-cam geometry (`scripts/pia/refs/dashcam_original_representation.png`, sha `73f2cb43…`), proving the pathway is reusable,
not boxing-specific.

## §5 Reconciliation of existing connections (BEFORE requesting credentials)
- **OpenAI `gpt-image-1`: CONNECTED + PROVEN** — 9 prior real generations (`PULSE_GENERATED_IMAGE / OPENAI_GPT_IMAGE`).
  **No new credential needed.** The image edges `commercial-image-generate` + `creative-image-execute` are **DEPLOYED**.
- **Google Gemini / Veo 3.1: CONNECTED + PROVEN** — 1 prior real generation (`PULSE_GENERATED_VIDEO / GEMINI_VEO_VIDEO`,
  the $1.60 run). **No new credential needed.** The video edge `commercial-video-generate` is **NOT deployed** → a deploy
  is the only video-side infra gap.

## ONE consolidated execution authorization request (nothing runs until approved)
Everything independently buildable is done; actual generation needs only this single authorization:

| Item | What it unlocks | Needs | Est cost |
|---|---|---|---|
| **A. Boxing image set** | studio ×3, detail ×2, lifestyle ×2, static-ad ×2, storefront ×3 via `gpt-image-1`, seeded by the registered original representation, 2K–4K via free upscale, each compared to Benchmark v1.0 + regenerated on fail | a bounded **image budget** only (keys ✅, edge ✅) | ~$0.50–1.50 |
| **B. Boxing product-in-action video** | PIA video ×2 + UGC ×2 via Veo 3.1 fast, seeded by the representation, IDENTITY_REVIEW_REQUIRED | **deploy** `commercial-video-generate` + a bounded **video budget** (key ✅) | ~$6–9 |
| **C. 2nd-product seed(s)** | founder-authenticated one-time registration of the dash-cam (and future) original representation as `CUSTOMER_OWNED`/ai_input_eligible — thereafter auto-reused | one approval (as given for boxing) | $0 |
| **Single hard cap** | | | **USD $15** (expected ~$8–11) |

A founder-owned photo for any product would raise its fidelity from GEOMETRY_GUIDE to EXACT_APPEARANCE, but is **not
required** — the compliant original-representation pathway needs no manual upload.

## On approval, the engine will (per §3/§6/§7)
Generate each deliverable → auto-inspect (`evaluate.mjs` + `fn_creative_commercial_acceptance`, 90-threshold) → compare to
the permanently registered Benchmark v1.0 against the 11 criteria + the per-product identity spec → reject inferior
outputs and regenerate within the cap → present actual outputs + side-by-side benchmark comparisons for founder
acceptance → flow approved assets into the reusable storefront engine (mode=owned) and the Creative Ad Studio.

## Controls
No paid generation / deploy / publish performed. PAL intact (eligibility not self-granted). Tenant + country isolation,
PricesAPI 2,423, founder-only controls, and the 7-Jan-2027 FE list preserved. Programme remains open until Strateloq-
generated premium imagery + converting storefronts + genuine product-in-action video are founder-reviewed and accepted.
