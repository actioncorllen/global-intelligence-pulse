# PIA — Identity-Fidelity Engine Correction + v2 Reclassification (boxing `bfdb199d`)
**Date:** 2027-01-02 · **Budget:** **$0.6453 preserved** (no generation this turn). Founder visual review: **v2 is NOT an
exact match** → EXACT PASS withdrawn, retained as an **approximate** internal sourcing reference.

## 1. Why the evaluator passed v2 despite physical discrepancies (§3 root cause)
Two distinct checks were being conflated:
- The **operational evaluator** (Gemini vision judge) scores **SPEC_CONFORMANCE** — the generated image against the *written*
  feature list. It never sees the actual product (the restricted photo is never sent to an external AI). High conformance to
  a **simplified written spec** is not exact reconstruction of the actual product.
- The **ACTUAL_IDENTITY_FIDELITY** check was, until now, a **holistic** visual judgment. It passed v2 because the *salient*
  features matched (six pads, 2-2-2 layout, central display, radial LEDs), but it lacked discipline on **fine construction**
  (casing-rib morphology, polygonal panels, Y-marking extension, grille sizes, proportions) — so it accepted a
  **product-family resemblance** as if it were an exact reconstruction.

## 2. The permanent, generalisable fix (§3 — reusable across categories)
Migration `pia_identity_fidelity_rubric`:
- **`fn_pia_identity_fidelity_rubric()`** — core facets (silhouette, component_layout, central_hub, lighting_configuration)
  + fine facets (pad_surface_markings, component_surrounds, casing_ribs, surface_panels, grilles, proportions,
  material_appearance); verdict vocabulary MATCH / APPROXIMATE / MISMATCH; governing rules.
- **`fn_pia_identity_fidelity_classification(verdicts)`** — conservative classifier: **EXACT** only when *every* assessed
  facet MATCHES and all core facets are assessed; **APPROXIMATE_FAMILY** when core matches but any facet is APPROXIMATE/
  MISMATCH; **DIFFERENT_VARIANT** on any core MISMATCH. Default is never EXACT.
- **`fn_pia_record_identity_fidelity(...)`** + `pia_image_fidelity_assessment` — stores a facet-by-facet assessment per image.
- **`fn_pia_reference_class`** now consumes the recorded fidelity: a reference is an **EXACT** sourcing reference only when a
  structured assessment classified it EXACT; otherwise it is explicitly an **APPROXIMATE** reference that **must not be
  presented to CJ as an exact match**. Spec-conformance + photographic quality can **never** produce an EXACT verdict.

## 3. Reclassification (recorded)
| Image | Facet outcome | Classification |
|---|---|---|
| **v2** (`boxing-sourcing-ref-v2.png`) | core all MATCH; casing_ribs **MISMATCH** (large blocks vs narrow rib clusters); pad_surface_markings / surface_panels / grilles / proportions **APPROXIMATE** | **APPROXIMATE_FAMILY** (EXACT withdrawn) |
| v1 (`boxing-sourcing-ref.png`) | silhouette / lighting / surrounds / markings **MISMATCH** | **DIFFERENT_VARIANT** |

## 4. Existing-image review (§1)
No substitute model or other workspace record used. Of the existing `bfdb199d` reconstructions, **v2 is the best** but is
**APPROXIMATE**, not exact; v1 is a different variant. **No existing image qualifies as an exact match**, so an improved
reconstruction is required (§2).

## 5. Improved reconstruction — facts refined, awaiting cost approval (§2/§4)
The verified facts were refined to your construction corrections (no fabrication), ready to drive one improved generation:
- groups of **narrow rectangular raised casing ribs** (clusters), not large individual protective blocks;
- distinct **polygonal surface panels** with dark recessed separation lines;
- thin light-grey **Y markings extending toward the pad boundaries**, observed orientations preserved;
- original silver-grey surrounds; original **radial multicoloured illuminated channels** + partial cyan-blue pad-edge sections;
- triangular grilles at **observed relative sizes** (not oversized); small central grey hub + observed display/buttons;
- **actual proportions** preserved; do not thicken the rim or change construction to "improve" quality.

**Proposed cost (not dispatched):** one native-2K from-spec generation ≈ **$0.11** → budget after ≈ $0.5353. From permitted
factual evidence only; the restricted discovery photo is never transferred to any external AI or CJ.

## 6. Deliverables + status (§5)
- **Best existing reconstruction:** v2 (already delivered) — now labelled **APPROXIMATE**; the standalone v2 remains available
  for potential attachment to a CJ *technical enquiry*, **subject to transfer permissions**, and **must not** be presented as
  an exact matching product. The internal side-by-side (actual | v1 | v2) was delivered last turn.
- No approximate image will be attached to CJ as an exact match; no exact physical identity is declared.
- All completed supplier intelligence, sourcing, image-generation and security infrastructure preserved. PIA.01–PIA.11 OPEN.
