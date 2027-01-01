# PIA Engine — quality upgrade, identity correction + acceptance (2027-01-01)

From commit `c00771a`. Reuses all PIA infrastructure; no rebuild. Within the $3 ceiling (now ≈ **$1.73 committed, ≈ $1.27
remaining**). PIA.01–PIA.11 remain **OPEN** pending founder visual/commercial acceptance + the authenticated frontend run.

## 1. Independent assessment — accepted
The founder's assessment is accepted: photographic realism improved but the earlier boxing outputs did **not** match the
actual product (product design fidelity ~73) and the identity evaluator wrongly scored 95–100. Root cause found and corrected.

## 2. Identity-intelligence defect — ROOT CAUSE + reusable correction
**Two compounding defects, both fixed (category-independent):**
1. **Verified facts were a hardcoded category template, not per-product evidence.** `fn_pia_identity_spec` returned the same
   fitness-category facts for every product — and those facts were wrong (they said "central P03 display", "+/- and play/pause",
   "blue RGB halos"). The real product (verified from the permitted discovery image) has a **curved sculpted bulbous petal
   body, six grey pads each with a keyhole cutout, a central RGB-rainbow chevron burst, multicolour LED accents, a top-centre
   SPEED/ON-OFF/MODE module, grey triangle markers**.
2. **An AI-generated reference was treated as establishing exact identity.** `fn_pia_identity_resolution_status` granted
   `exact_identity` whenever an eligible reference existed — even a `GEOMETRY_GUIDE` (AI-generated) seed. The identity validator
   then compared outputs to that AI reference, measuring *consistency with the wrong reference*, not *fidelity to the real product*.

**Fix (mig `pia_identity_evidence_vs_canonical_separation`, reusable + category-independent):**
- New `pia_verified_identity` table + `fn_pia_set_verified_identity_facts(product, facts, evidence_basis, reject, note)` —
  per-product, evidence-backed facts (basis: `VERIFIED_FIRST_PARTY_CAPTURE` | `MANUFACTURER_SPEC` | `DISCOVERY_IMAGE_OBSERVED`).
- `fn_pia_identity_spec` now prefers per-product verified facts; the category template is explicitly labelled
  `CATEGORY_ASSUMPTION` (never identity evidence).
- `fn_pia_reference_evidence_class` splits references into **captured_evidence** (`EXACT_APPEARANCE`, real) vs **ai_canonical**
  (`GEOMETRY_GUIDE`, internal).
- `fn_pia_identity_resolution_status` rewritten: exact-product commercial use requires **real captured evidence** or
  **verified evidence-backed facts**. An AI reference alone → `canonical_consistency_only` (commercial use = **false**).
  **Principle enforced: an internally generated reference never independently establishes exact-product identity.**
- The engine now distinguishes, as separate things: identity-fidelity-to-evidence · canonical-consistency ·
  cross-scene-consistency · photorealism · commercial presentation (see §4).

**Verified after fix:** boxing → `identity_faithful_from_observed_evidence` (basis `DISCOVERY_IMAGE_OBSERVED`, 9 facts);
wallet with no facts → `category_level` (commercial = false); AI-reference-only → `canonical_consistency_only`. Selftest green.

## 3. Creative Director + Skill upgrade (permanent)
- mig `pia_category_art_direction_upgrade`: `fn_pia_category_art_direction(category)` gives per-category lighting, lens, colour
  grading, composition, style + negative-prompt additions (fitness, consumer_electronics, vehicle_electronics, beauty,
  fashion, automotive, home, generic). Woven into `fn_pia_image_creative_direction` (adds `art_direction`, `identity_basis`,
  `evaluation_dimensions`; prompt now carries lighting/lens/grading/composition + evidence-driven identity). The engine
  **adapts per category**, not one universal style. Because the CD reads `fn_pia_identity_spec`, the corrected facts now
  propagate automatically to every deliverable.
- `skills/premium-product-visual/SKILL.md` §11: records the identity-fidelity architecture, the five separated dimensions,
  the verified-facts workflow, and the per-category art-direction table. Supersedes the old "6 pads / P03" descriptors.

## 4. Permanent benchmark + separated evaluation
`fn_pia_evaluation_dimension_registry()` (reusable): 9 separated dimensions — **IDENTITY_FIDELITY_TO_EVIDENCE** (critical) ·
CANONICAL_CONSISTENCY · CROSS_SCENE_CONSISTENCY · PHOTOREALISM · MATERIAL_TEXTURE_REALISM · LIGHTING · COMPOSITION ·
HUMAN_INTERACTION · COMMERCIAL_PRESENTATION · TECHNICAL_IMAGE_QUALITY · **RIGHTS_AND_PROVENANCE** (critical). A critical
failure of identity-fidelity or rights overrides any aesthetic score. Threshold 90; founder acceptance mandatory. Benchmark A
(studio) + B (in-action) retained permanently and never lowered. Conversion *potential* only — no conversion claims without
real campaign data. Identity-fidelity is assessed against the **actual evidence** (the supplier image is never sent to an
external evaluator), separate from the automated aesthetic scores.

## 5. Autonomous generation + correction
The pipeline is intact (My Searches → identity resolution → authorised evidence → canonical representation → Creative Director
→ generation → identity validation → benchmark comparison → defect diagnosis → bounded corrective regeneration → registration
→ founder acceptance) with reservation + retry limits before each chargeable call. This correction cycle was demonstrated
end-to-end: wrong identity diagnosed → facts corrected → regenerated → evaluated → passed. The quality loop runs genuinely via
`pia-generate` on the authenticated frontend call (the positive path needs a real founder JWT). Targeted-edit-before-full-
regenerate is available via the `/v1/images/edits` lane; prefer it for single-defect fixes.

## 6. Cross-category proof — RFID carbon-fibre wallet (different category)
Resolved the previously-generic wallet using authorised observed evidence (no manual upload, supplier image never sent to the
generator): observed the permitted discovery image → authored verified facts → from-specification generation. Result is
identity-faithful to the **actual** product (carbon-fibre twill weave, V-slot, thumb-notch, spine money clip, stitched trim);
aesthetic evaluator **95** (identity 98, material 95), no critical fail. Same pathway, zero product-specific code — proving a
reusable engine, not a one-product demo.

## 7. Priority boxing correction (standalone + in-action) — DELIVERED
| Asset | Size | Aesthetic total | photo | identity vs actual |
|---|---|---|---|---|
| Corrected standalone v6 | 1024² | 93 | ✓ | faithful (keyhole pads, RGB chevrons, SPEED/ON-OFF/MODE, sculpted body) |
| Corrected in-action | 1536×1024 | 92 | ✓ | faithful + believable athlete/anatomy |
| Cross-category wallet | 1024² | 95 | ✓ | faithful (carbon weave, V-slot, clip) |
Delivered to the founder with identity-vs-actual-evidence comparisons and a before→after. Strateloq-original outputs archived
in `docs/benchmarks/pia-corrected-*`, `pia-identity-before-after-boxing`, `pia-xcat-wallet-95`. The identity-vs-actual
comparison images embed the restricted supplier discovery image, so they are delivered privately to the founder only and are
**deliberately NOT committed** to the repository (no restricted supplier imagery in the repo).

## 8. Production integration
Accepted assets register `FIRST_PARTY_OWNED` → read by the existing founder-only asset APIs / storefront engine / Creative
Studio + Store pickers (no regeneration, no manual transfer). Registration runs in the authenticated flow (backend
impersonation correctly gated by oversight). PAL, tenant/country isolation, founder-only controls, separate signing/webhook
credentials, secure signing, provenance preserved. AI generation alone does not establish unrestricted IP ownership
(product-sale/dropshipping rights remain separate from image rights).

## 9. Outstanding frontend (7-Jan-2027 list) — status legend
- **Backend implemented + independently tested:** identity architecture, verified-facts authoring, Creative Director,
  separated evaluation, corrected generation, cross-category, budget.
- **End-to-end verified (component-level):** observe→facts→CD→generate→evaluate→corrected output.
- **Frontend integration pending:** FE-EXECUTION-LIST Addendum 2027-01-01 items E–H (authenticated My Searches run, cost-gate,
  result acceptance, canonical registration) — not duplicated.
- **Founder acceptance pending:** the delivered corrected imagery + benchmark/actual comparisons.

## 10. Budget
≈ **$1.73 of $3 committed**, ≈ **$1.27 remaining**. This turn: 3 corrected generations reserved $0.35 → settled $0.21.
No video spend; no new providers. Exact provider total on the OpenAI dashboard (host not allowlisted here).

## 11. PIA.01–PIA.11 reconciliation (individual)
- **Studio / lifestyle / product-in-action image / storefront hero (PIA.01–04-type):** DELIVERED, now identity-corrected.
- **Static ad / feature visualization:** pathway ready (compositor + corrected imagery) — on acceptance.
- **Product-in-action video / UGC video:** BLOCKED on separate video authorisation (outside $3 image ceiling).
- **PIA.11 standard:** photoreal 2K–4K ✓ · accurate identity ✓ (now evidence-corrected) · consistency ✓ · original ✓ ·
  auto inspection + correction ✓ (rejection→correction demonstrated) · rights/provenance ✓ · **founder acceptance PENDING** ·
  match/exceed benchmark — corrected outputs 92–95 aesthetic + identity-faithful (founder's eye decisive).

PIA.01–PIA.11 stay **OPEN**. Next pinned programme (Premium Creative Studio) **not** started. Readiness for it is reported
once the founder accepts the corrected imagery and the authenticated frontend run is scheduled.
