# PIA — Boxing `bfdb199d` Sourcing Reference — Refinement Pass (v2) + Permanent Engine Improvement
**Date:** 2027-01-02 · **Product:** My Searches `bfdb199d` (Music Boxing Machine, GB £8.54) · **Authorised:** ≤ $0.11 ·
**Actual:** $0.11 (settled) · **Budget:** $2.3547 / $3.00 committed, **$0.6453 remaining** (exactly as projected).

## 1. Permanent engine improvement (§2 — reusable, category-independent)
Migration `pia_identity_specification_and_five_results`:
- **`fn_pia_identity_facet_registry()`** — the structured identity facets every spec must represent: silhouette,
  component_sizes, component_positions, surface_construction, distinctive_markings, lighting_configuration,
  material_appearance, required_features, **prohibited_features**, **unknown_characteristics**; blocking groups +
  recommended + always-surface taxonomy.
- **`fn_pia_identity_specification(product)`** — organises verified facts by facet, reports blocking-group coverage,
  surfaces prohibited + unknown facets.
- **`fn_pia_evaluation_result_model()`** — five **separated** results: `SPEC_CONFORMANCE`, `ACTUAL_IDENTITY_FIDELITY`,
  `PHOTOGRAPHIC_QUALITY`, `CROSS_IMAGE_CONSISTENCY`, `RIGHTS_ELIGIBILITY`, with the governing rules: *a high photographic
  score never overrides an identity mismatch*, and *exact identity requires ACTUAL_IDENTITY_FIDELITY to pass — reproducing
  incomplete written specs is not sufficient.*
- `fn_pia_sourcing_reference_spec` now keys readiness on facet blocking-groups and passes prohibited/unknown to the generator.

The corrected facet-structured facts for `bfdb199d` were recorded (basis `DISCOVERY_IMAGE_OBSERVED`), including the explicit
prohibitions (no flower enclosure, no deep cushions, no continuous halos) and unknowns (dimensions/mechanisms — not fabricated).

## 2. The refined reference (v2, §3)
Native **2K**, `gpt-image-2.6-sunburst`, **FROM_SPEC_FACTS_ONLY** (never conditioned on the restricted photo).
Provenance **SYNTHETIC_STRATELOQ_OWNED**; stored internally `pulse-generated-media/openai-commercial/boxing-sourcing-ref-v2.png`
(retained internally; not committed).

## 3. Five separated evaluation results (§2/§4)
| Result | v2 |
|---|---|
| SPEC_CONFORMANCE | **93/100** ✅ (6 pads, "500", identity-to-spec 95, no critical fail) |
| ACTUAL_IDENTITY_FIDELITY | ✅ **PASS** — circular ribbed housing (not flower), 2-2-2 pad layout, flat Y-marked pads + silver surround rings, small central hub with blue-white "500" + 3 buttons, cyan inner-edge glow + six **discrete** radial RGB LED strips (not halos), triangular perforated grilles. No material geometry/lighting/placement mismatch identifying a different variant. |
| PHOTOGRAPHIC_QUALITY | **90/100** ✅ (reads as a photo; minor render-clean texture) |
| CROSS_IMAGE_CONSISTENCY | N/A (single reference) |
| RIGHTS_ELIGIBILITY | ✅ sourcing-use cleared — Strateloq-owned synthetic; **not** commercial publication; CJ provider acceptance UNCONFIRMED |

**Remaining discrepancies (documented, not obscured):** v2's outer-rim ribs are chunkier/more industrial than the actual's
subtler scalloped rim; the triangular grilles are slightly larger. Neither identifies a different physical variant. The
reference is **accepted as a usable sourcing reference** for `bfdb199d` (v1 was rejected — flower housing + halo LEDs).
A high photo score did not carry v1: v1 and v2 scored the same SPEC_CONFORMANCE (93), but only v2 passes ACTUAL_IDENTITY_FIDELITY.

## 4. CJ sourcing payload (PREPARED, NOT SUBMITTED — §5)
Since v2 passes identity validation, the founder-only payload is ready:
- `productName`: "Music Boxing Machine, Bluetooth Smart Boxing Trainer with LED Lights & Gloves"
- `productImage`: the Strateloq v2 reference (provisioned as a CJ-fetchable public URL at founder-approved submission)
- `productUrl`: `https://shop.tiktok.com/gb/pdp/1730017373109787254`
- `acceptSimilar`: **0**
- `remark`: smart music boxing machine — six three-section circular pads in a 2-2-2 layout around a central "500" display, discrete radial RGB LED strips, Bluetooth + gloves

CJ policy (from CJ's own docs): `product/sourcing/create` requires a `productImage` (the synthetic reference satisfies it);
no URL-only API path; Ticket API has no sourcing-creation category. **CJ acceptance of clearly-identified AI references is
not documented** — this is the residual external unknown, resolvable by the founder on the founder-only submission or via
CJ's response. **Nothing submitted**; CJ master switch OFF; submission founder-only and gated on explicit approval.

## 5. Preserved + status
Subscriber supplier-recommendation functionality and founder-only sourcing restrictions preserved (two-tier security
selftest still ok). No fictional fixture. No further refinement attempts. PIA.01–PIA.11 remain **OPEN** pending founder
acceptance of v2 identity fidelity + sourcing functionality + remaining production verification.
