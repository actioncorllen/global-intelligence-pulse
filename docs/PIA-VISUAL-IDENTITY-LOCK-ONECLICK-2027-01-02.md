# PIA — Product Visual Identity Lock + One-Click Exact Generation — Consolidated Report
**Date:** 2027-01-02 · **Budget:** ledger reconciled **$2.4647 / $3.00 committed, $0.5353 remaining** — **no spend this turn**.
Built on `7c50b7e`; no parallel engine; no duplicated functionality.

## 1. Existing functionality preserved (§2)
PAL, exact workspace binding, facet taxonomy, facet-by-facet fidelity rubric, autonomous spec acquisition, secure signer,
generation adapter, model selection, operational evaluator, identity validator, `pia-generate`, budget reserve/settle,
manual upload + enhancement, CJ supplier intelligence + founder-only sourcing, asset registration — all reused. Benchmark A/B
and the ≥90 minimum preserved.

## 2. New: Product Visual Identity Lock (§3)
`pia_visual_identity_lock` (versioned, per exact product/variant/tenant) + `fn_pia_build_identity_lock` /
`fn_pia_get_identity_lock`. Each characteristic is grouped into **colour identity / geometry & proportions / design &
construction** and carries **evidence source, verification status (VERIFIED/OBSERVED/UNVERIFIED/UNKNOWN) and confidence**;
observed/verified/approximate/unknown are separated; **unknown characteristics are never represented as verified**; the lock
binds to the exact workspace ID (never inherits from a similar-titled product). Built + versioned for boxing `bfdb199d`
(v1: 9 characteristics + 1 unknown; fidelity APPROXIMATE_FAMILY). Selftest ok.

## 3. New: generation-routing + acceptance + correction + one-click (§4–§8)
- **§4 analysis vs generation rights** — `fn_pia_source_processing_rights`: restricted discovery imagery = display-only
  (no external analysis, no generative transform, no transfer); supplier/owned/licensed = analysable + transformable;
  unknown = fail-closed. Analysis and generative-transformation permissions are tracked separately.
- **§5 routing** — `fn_pia_select_generation_method`: **A** product-preserving edit + **B** reference-conditioned (when an
  authorised product image exists → exact commercial possible), **C** from-facts approximate (facts only → disclosed
  approximate, never auto-elevated). Unseen-surface rule enforced. Boxing → **C** (no authorised image yet).
- **§6 correction** — `fn_pia_correction_plan`: identify the failing facet, masked/controlled edit (or targeted regen),
  preserve validated characteristics, **re-validate the whole image** (a prompt/model success is not proof), bound by
  budget + retries.
- **§7 acceptance** — `fn_pia_commercial_acceptance`: the **10 permanent criteria**; photorealism/conformance/aggregate
  never override identity; unknown never passes as exact; criteria 8/9 per-image at generation. Boxing → **not
  commercially acceptable** (approximate fidelity, discovery-only evidence, rights unconfirmed) — correctly blocked.
- **§8 one-click** — `fn_pia_oneclick_plan`: the 11-step Generate Product Images flow with current state + the **genuine
  blocker**, **no manual prompt required**, external-sourcing pause for founder approval. Boxing blocker: *"insufficient
  authorised product evidence for exact commercial output — acquire an authorised supplier/owned image; an approximate
  from-facts sourcing reference is available meanwhile."*

## 4. Regression + permission tests (§12) — `fn_pia_visual_regression_suite` → **16/16 pass**
Proven: **attractive-but-wrong rejected** (high conformance + photo but a core facet MISMATCH → DIFFERENT_VARIANT, not
exact); wrong colour / wrong count / wrong markings rejected; exact positive control; restricted imagery never analysed
externally / transformed / transferred; unknown rights fail-closed; correction requires full re-validation; generation +
sourcing founder-only (static guard on 6 functions); recommendation tenant-scoped; budget controls present. Distinct test
layers: synthetic-fixture (the classifier/rights tests), operational-backend (these functions), authenticated-production
(the real one-click run — **not yet demonstrated**, gated on authorised evidence), real-product visual validation (the
founder facet review). **Selftests alone are not presented as proof of the one-click production experience.**

## 5. Manual pathway + two-tier supplier (§10/§11) — preserved
Manual owned/licensed upload + enhancement intact (same PVIL + quality + correction architecture; originals preserved;
enhanced versioned; no CJ required). Two-tier supplier permissions intact (subscriber read-only recommendations; founder-only
sourcing). Ski-mask + Nitro reconciled; no duplication. Server-side controls unchanged.

## 6. Demonstration readiness + remaining dependency (§15)
The complete one-click architecture is **built and backend-verified**. Genuine **exact real-product imagery** for boxing is
**not yet demonstrated** — it is blocked on **authorised product evidence** (an authorised supplier/owned image via the
supplier-resolution loop). That same authorised image then lets routing choose Method A/B, acceptance pass all 10 criteria,
and the five-image commercial package generate. This is the one genuine external dependency.

## 7. Frontend (§14) & budget (§13)
FE list updated with items **X–AB** (one-click Generate Product Images, identity-lock status, method + evidence-blocker,
auto-correction progress, accepted-assets reuse) — no duplication of A/E–W; spec-only; **no Lovable spend**.
Budget **$0.5353 preserved** for a genuinely eligible commercial package; projected ~$0.35 (5 images at 2K) to be presented
once the product is exactly eligible. No fictional fixture; no boxing regeneration.

## 8. GOLD tracker / PIA status
PIA.01–PIA.11 remain **OPEN** — exact real-product imagery + the authenticated one-click workflow + founder acceptance are
not yet genuinely demonstrated (gated on authorised supplier evidence). Engine, routing, acceptance, correction, PVIL,
regression and security are implemented and verified. No next pinned programme started.
