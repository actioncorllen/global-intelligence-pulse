# PIA — Boxing `bfdb199d` From-Spec Sourcing-Reference Pilot — Validation Record
**Date:** 2027-01-02 · **Product:** My Searches `bfdb199d-3d28-4eff-95e1-7e7d5356dcdc` (Music Boxing Machine, Bluetooth
Smart Boxing Trainer, GB £8.54, Kalodata `1730017373109787254`) · **Authorised spend:** ≤ $0.11 · **Actual:** $0.11
(settled) · **Budget remaining:** $0.7553.

## 1. What was generated
One **from-spec sourcing reference**, native **2K (2048×2048)**, `gpt-image-2.6-sunburst` quality `high`.
Stored internally: `pulse-generated-media/openai-commercial/boxing-sourcing-ref.png`.
Generation mode **FROM_SPEC_FACTS_ONLY** — built purely from the five recorded verified facts; **never** conditioned on the
restricted discovery photo. Output provenance: **SYNTHETIC_STRATELOQ_OWNED**.

## 2. Rights (four separate permissions — §2)
| Permission | State |
|---|---|
| Use the factual specifications (internal) | ✅ founder-authoritative description + discovery-image observation |
| Generate the reference | ✅ from-spec, Strateloq-owned |
| Transfer the reference to CJ | ✅ **on our side** (Strateloq owns it; embeds no restricted imagery) — but CJ provider *acceptance of AI references* is **UNCONFIRMED**, and founder approval is required before any submission |
| Publish commercial imagery | ❌ not cleared — a sourcing reference never auto-qualifies for commercial publication |

The restricted discovery/Kalodata photo was **never** sent to any external AI (the evaluator judged the generated image
against text facts only) or to CJ. The actual-vs-reference side-by-side is **internal founder review only** and is **not**
committed to the repository. The synthetic reference is **retained internally** pending founder approval.

## 3. Validation (§4) — evaluator + internal actual-product comparison
**Operational evaluator** (spec-conformance, text features only): **total 93/100**, PHOTOREALISM 90, IDENTITY_TO_SPEC 95,
`target_pad_count = 6`, `led_reads = "500"`, `looks_like_photo = true`, **no critical fail**. Deficiency: slightly stylised
texture (render-like).

**Internal comparison vs the actual discovered product** (the identity benchmark — spec conformance is NOT declared as exact
identity):
- **Matches (defining identity):** six circular grey target pads, radial arrangement, clear three-section (Y-split) pad
  geometry, central digital LCD reading "500" with minus/play-pause/plus controls + speaker, gunmetal dark-grey housing,
  multicolour RGB LED lighting, compact trainer unit, reads as a real product photo.
- **Discrepancies (documented, not declared exact):**
  1. Housing silhouette — actual = rounder scalloped **disc**; reference = pronounced six-lobe **flower/petal** outline.
  2. LED motif — actual = radial LED **spoke-strips + dotted lights** (+ blue pad-edge accents); reference = continuous
     **halo glow** around each pad.
  3. Surface detail — actual has speaker/vent grilles between pads + side mounting tabs; reference omits these.
- **Verdict:** **strong identity on defining features, MODERATE overall fidelity.** Usable as a sourcing reference (the
  defining features are unmistakable); **not** an exact match. A single refinement pass (~$0.11) could align the housing
  silhouette + LED motif toward the actual if the founder wants higher fidelity before any CJ use.

## 4. CJ sourcing payload (PREPARED, NOT SUBMITTED — §5)
Ready for the **founder-only** submission once the founder approves the image + transfer eligibility:
- `productName`: "Music Boxing Machine, Bluetooth Smart Boxing Trainer with LED Lights & Gloves"
- `productImage`: the Strateloq from-spec reference (to be provisioned as a CJ-fetchable public URL at founder-approved
  submission — the private signed URL is deliberately rejected by the request-body validator)
- `productUrl`: `https://shop.tiktok.com/gb/pdp/1730017373109787254` (recovered from the Kalodata product id)
- `acceptSimilar`: **0** (exact only)
- `remark`: smart music boxing machine — six three-section circular pads around a central LCD, RGB LEDs, Bluetooth + gloves
- `price`: observed retail £8.54 (reference only; CJ takes USD, optional)

CJ policy (from CJ's own docs): `product/sourcing/create` requires `productImage`; no URL-only API path; Ticket API has no
sourcing-creation category. The synthetic reference satisfies the mandatory image with a Strateloq-owned asset. **Nothing
was submitted.** CJ live-calls master switch remains **OFF**; submission is founder-only and gated on explicit approval.

## 5. Status
- Budget: $2.2447 / $3.00 committed, **$0.7553 remaining**. No further chargeable operation without authorisation.
- No fictional fixture generated. Completed infrastructure preserved (two-tier supplier permissions, sourcing engine, PAL,
  tenant isolation, budget controls).
- **Commercial 5-image package** remains separately gated on exact supplier verification + commercial rights — not started.
- PIA.01–PIA.11 remain **OPEN** pending founder acceptance of identity fidelity + sourcing functionality + production
  verification.

**Founder decision:** accept this reference for the founder-only CJ sourcing submission as-is, or authorise one refinement
pass (~$0.11) to tighten the housing silhouette + LED motif toward the actual before any CJ use.
