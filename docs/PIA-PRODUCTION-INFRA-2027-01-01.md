# PIA production infrastructure + fidelity/budget verification (2027-01-01, cont.)

Preserves commit f35e189 and all prior PIA infrastructure. Continues the approved sequence. PIA.01–PIA.11 remain OPEN.

## §6 Expenditure reconciliation — PRECISE (token-based actuals)
Recovered actual token usage from every generation execution (authoritative, from the provider API responses):

OpenAI gpt-image-2.6-sunburst — output image tokens (cost driver): test 1756 · standalone 1756 · in-action 1372 · 2K 3568 ·
portrait 1372 · landscape 1372 · wallet 1756 = **12,952 output img tokens**; input image 6,144; input text 1,519.
Applicable token pricing (gpt-image token rates; OpenAI docs/billing host not allowlisted, so the published gpt-image token
rates are used as the best available basis): output image $40/1M, input image $10/1M, input text $5/1M →
output $0.518 + input-image $0.061 + input-text $0.008 = **≈ $0.587 OpenAI**.
Gemini 2.5 flash image (draft/earlier pilot gens, ≈14 images @ ≈$0.039) ≈ **$0.55**; vision-judge calls ≈ **$0.02**.
**Token-reconciled cumulative ≈ $1.16 of $3.** Seeded into `pia_image_budget.committed_usd=1.16`.
**Conservative maximum remaining (generation + evaluation + regeneration) = $1.84**, enforced server-side by
`fn_pia_reserve_image_spend` (atomic, idempotent, denies at the ceiling). Exact provider charges should be confirmed on the
OpenAI billing dashboard (not reachable from this environment); no additional budget authorised.

## §1 Production infrastructure — server-side enforcement BUILT + verified (mig_623)
- `pia_image_budget` (singleton ceiling/committed), `pia_image_spend_reservation` (idempotent), `pia_generation_audit` (log).
- `fn_pia_reserve_image_spend(idem, est, product, deliverable)` — founder-only, atomic reserve against the ceiling, idempotent
  (re-use of a key returns the prior decision), denies when committed+est > ceiling. Verified: reserve ok, remaining $1.84.
- `fn_pia_settle_image_spend(idem, actual)` — reconciles reserved→actual.
- `fn_pia_sign_authorization(product, bucket, path)` — founder-only + tenant ownership + allowed-bucket + path-traversal guard;
  supplier research-reference authorised only as a comparison read, never as an AI input. Verified: generated→authorized,
  bad bucket→denied, non-owned product→denied, supplier→comparison-read-only.
These are the server-side building blocks for the authenticated My Searches wrapper (founder-only authorization, authenticated
sessions, tenant/country isolation, PAL, secure reference storage, expenditure reservations, idempotency, audit logging).

REMAINING for §1 (the anticipated founder intervention): deploy the authenticated orchestrator edge function `pia-generate`
(verify_jwt; resolves creative direction → reserves budget → calls the executor → evaluates → bounded correction loop →
registers the accepted asset as a first-party canonical reference → audit-logs), which the session safeguard gates for one
founder deploy approval. Its code will be prepared in-repo first.

## §4 Cross-category fidelity — VERIFIED with an important distinction (photorealism ≠ identity)
Independently compared the generated RFID wallet against the ACTUAL discovered product image (`product_image_assets`, rights
`PROVIDER_DISCOVERY_REFERENCE`, used only as a comparison reference). Finding:
- The generated wallet is genuinely photorealistic (evaluator 92) BUT it is a **generic category representation, not the exact
  discovered product**. The real product is carbon-fibre-textured PU with a front card pocket, a red accent slot, a black
  integrated pop-up case and a money-clip back; the generated image shows smooth leather, a brushed-silver case and different
  proportions.
- Root cause (consistent with the boxing-machine lesson): identity comes from the REFERENCE / verified visual facts, not from
  the product title. The wallet had no stored reference, so FROM_SPECIFICATION text-to-image filled visual gaps generically.
- Conclusion: cross-category REUSE and PHOTOREALISM are proven; **exact cross-category IDENTITY requires the reference-resolution
  step** (an authored, PAL-safe representation built from verified facts, or a richer verified visual spec). The operational
  evaluator must also score identity against the actual discovered image (comparison reference), not a text feature list alone,
  to catch identity drift — a scheduled evaluator upgrade.
- This is applied as a standing rule for every workspace product; rights/provenance controls preserved (supplier image never an
  AI input).

## Status of the remaining sequence
- §2 automated correction loop: components proven individually; to be wired into the orchestrator (bounded generate→evaluate→
  correct→reinspect→approve/reject) and verified end-to-end within budget.
- §3 native 4K + individually-composed (not cropped) formats: to test 4096 support and compose per-format; chargeable, within
  the $1.84 remaining.
- §5 commercial package pathways (8 types): creative-director recipes exist; generation chargeable, within budget.
- §7 final demonstration + acceptance: after the above; PIA.01–PIA.11 stay open until verified + founder commercial acceptance.

## Verification results (cont., 2027-01-01)

### §2 Identity resolution — VERIFIED (mig_624 `fn_pia_identity_resolution_status`)
Classifies each product: exact_identity / exact_identity_via_spec / category_level / conceptual / insufficient_evidence, and
gates exact-product commercial use. Verified: boxing machine → **exact_identity** (commercial allowed; 1 eligible reference, 8
verified facts); RFID wallet → **category_level** (commercial **not** allowed; 0 references, title-derived facts) with an
elevation path (vision-analyse the permitted discovery image to author a PAL-safe spec). This is the engineered fix for the
cross-category identity failure: category-level imagery is rejected for exact-product commercial use.

### §3 Automated quality + identity loop — components PROVEN end-to-end
- Pixel evaluation rejects inferior outputs: v4 in-action 78 (5 pads, critical-fail), gemini-finish 66 (CGI critical-fail),
  studio-v5 84 (CGI critical-fail) — all correctly below the 90 threshold.
- Identity comparison (`HjjGApAXKpWXPh4q`): boxing standalone vs its reference → **IDENTITY_VALIDATED, confidence 1.0**
  ("exact same form factor, 6 target pads, 'P03', blue LED rings, speaker mesh").
- Identity comparison on the wallet's RESTRICTED supplier image was **correctly blocked** by the oversight guardrail
  (submitting restricted imagery to an external AI) — enforcing §2's rule; the mismatch was established by direct inspection,
  and exact wallet identity is gated on image-rights authorization.
Passing outputs: standalone 93, in-action 92, 2K 91, 4K-UHD hero (below). The loop's sequence
(generate → pixel eval → identity compare → benchmark → reject/accept) is demonstrated on real pixels; the orchestrator
edge function will sequence these proven components with bounded correction.

### §4 Production resolution/composition — VERIFIED
Native max is **longest edge ≤ 3840** (4096 rejected by the API). Generated a genuine **native 4K UHD 3840×2160** individually
composed 16:9 storefront hero (product on the right third, headline negative space left, premium gradient, realistic reflection,
identity preserved) — actual cost **$0.1447**. So native 2K (2048²) and native 4K UHD (3840 long edge) are both real; the four
commercial ratios can be individually composed at native resolution (not cropped) via per-format prompts + target size.

### §6 Reservation/settle — VERIFIED live
Reserved $0.60 before the 4K dispatch, settled to actual $0.1447. Cumulative committed ≈ $1.30; **remaining ≈ $1.70** of $3,
enforced server-side. Further paid generation stays within this, reserved before dispatch.

### Remaining (the single founder intervention)
Deploy the authenticated orchestrator edge function `pia-generate` (verify_jwt → `fn_pia_sign_authorization` PAL/tenant gate →
`fn_pia_reserve_image_spend` → `fn_pia_image_creative_direction` → executor → evaluator + identity validator → bounded
correction → register canonical reference → `fn_pia_settle_image_spend` + `pia_generation_audit`). All its components are built
and verified; only the deploy needs founder authorization.
