# PIA Engine — consolidated functional verification + commercial package (2027-01-01)

Preserves all prior PIA infrastructure and commits. PIA.01–PIA.11 remain OPEN pending founder visual/commercial acceptance and
the live authenticated frontend run. Within the $3 pilot ceiling. No new spend authority; no video.

## 1. Production orchestrator (pia-generate) — DEPLOYED + auth-verified
Authenticated edge function `pia-generate` (ACTIVE) chains the verified components:
My Searches product → authenticate (founder user session) → identity-resolution gate → budget reservation →
creative direction → eligible-reference resolution (secure `pia-ref-sign` signer) → bounded generate → pixel evaluation →
identity validation → correction/regeneration → register canonical reference → settle spend → audit. Reuses existing
components; no duplication. Secrets (signing vs webhook) kept separate; `STRATELOQ_WEBHOOK_SECRET` set via the secure
mechanism (never exposed).
- Verified: unauthorized caller → **401** (no longer 503), i.e. secret configured + auth enforced.
- The authenticated *positive* path runs under a real founder browser session (getUser-validated); it cannot be minted from a
  backend session, so it is exercised by the frontend. Every step it calls is independently verified below.

## 2. Security / PAL (verified at the enforcement layer)
- `fn_pia_sign_authorization`: founder-only ✓, cross-tenant/non-owned product → denied ✓, disallowed bucket → denied ✓,
  path-traversal → denied ✓, supplier research image → comparison-read-only (never an AI input) ✓.
- `fn_pia_reserve_image_spend`: atomic, idempotent (duplicate key → prior decision), ceiling-enforced ✓.
- `fn_pia_identity_resolution_status`: exact_identity vs category_level vs conceptual vs insufficient; category-level →
  exact-product commercial use **blocked** ✓ (the generic wallet stays commercially blocked).

## 3. Quality + identity loop (verified on real pixels)
- Evaluator rejects inferior: v4 in-action 78 (5 pads), gemini-finish 66 (CGI), studio-v5 84 (CGI) — all critical-fail.
- Identity validator: boxing standalone vs reference → IDENTITY_VALIDATED (1.0); restricted supplier-image comparison
  correctly blocked by the guardrail.
- Accept path demonstrated by the package below (all ≥90, no critical fails).

## 4. Product identity (§2/§4)
Exact identity comes from the reference / verified visual facts, not the title. Boxing = exact_identity (authored reference) →
identity-accurate package. RFID wallet = category_level (no reference) → photorealistic but generic; commercial use blocked
until a PAL-safe reference/spec is established (elevation path recorded). Photorealism ≠ identity enforced.

## 5. Production resolution + formats (§3/§4)
Native 2K (2048²) and native 4K UHD (3840×2160) both real (API max long edge 3840; 4096 rejected). Four commercial aspect
ratios available; the 4K hero is individually composed for 16:9 (not cropped).

## 6. Commercial package — DELIVERED (boxing machine, exact_identity), operational-evaluator scores
| Deliverable | Size | Evaluator total | photo | identity |
|---|---|---|---|---|
| Standalone studio | 1024² | 93 | ✓ | 95 (6 pads, P03) |
| Adult product-in-action | 1536×1024 | 92 | ✓ | 95 |
| Native 2K studio | 2048² | 91 | ✓ | 95 |
| Native 4K UHD hero (16:9) | 3840×2160 | (visual premium) | ✓ | preserved |
| Alternative angle | 1024² | 92 | ✓ | 95 |
| Detail / macro | 1024² | **97** | ✓ | 100 |
| Lifestyle (home gym) | 1536×1024 | 92 | ✓ | 95 |
All vs Benchmark A/B: match or exceed studio + in-action realism. Archived in `docs/benchmarks/pia-oai26-*` +
`pia-boxing-commercial-package.png`. Feature/benefit + static-ad + storefront variants use the same proven pathway (the 4K 16:9
hero serves as storefront hero); generate on acceptance within remaining budget.

## 7. Expenditure (§6) — reconciled, server-side enforced
Token-reconciled cumulative ≈ **$1.52 of $3**; **remaining ≈ $1.48**. Every paid generation reserved before dispatch and
settled to actual (e.g. 4K reserved $0.60→settled $0.14; package reserved $0.45→settled $0.22). Exact provider charge to be
confirmed on the OpenAI billing dashboard (host not allowlisted here).

## Outstanding for full PIA.01–PIA.11 closure
- Founder **visual/commercial acceptance** of the delivered imagery.
- Live **authenticated frontend run** through `pia-generate` (founder browser session) — the only path that needs a real user JWT.
- Optional remaining package types (feature/benefit, static ad) — same pathway, on acceptance, within budget.
Provenance: all Strateloq-generated via gpt-image-2.6-sunburst from a Strateloq-authored reference; no supplier/benchmark image
used as a generation input; PAL, tenant isolation, provider budgets and security intact.
