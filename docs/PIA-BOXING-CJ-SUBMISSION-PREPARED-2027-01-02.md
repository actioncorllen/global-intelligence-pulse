# PIA — Boxing `bfdb199d` CJ Sourcing Submission — Prepared (transfer gated) + §5 Verification Complete
**Date:** 2027-01-02 · **Founder acceptance:** v2 accepted as a **sourcing-identification** reference only (not commercial
acceptance, not supplier-variant confirmation) · **Budget:** $2.3547 / $3.00 committed, **$0.6453 preserved** (no spend this turn).

## 1. Engine preserved (§1)
Permanent identity-facet taxonomy + five separated evaluation results (`ae5eb4f`) retained. No refinement regenerated; no
fictional demonstration. Budget untouched.

## 2. Founder-only CJ submission — PREPARED, image NOT transferred (§2)
The complete submission is assembled and ready. It was **not dispatched**, because the founder's own safeguard applies:
*"If CJ's acceptance of synthetic references cannot be established, use an appropriate authorised clarification channel
before transferring the image."*

**Precondition check:**
- Transfer authorised on our side: ✅ (v2 is SYNTHETIC_STRATELOQ_OWNED; embeds no restricted imagery; `rights_clear_to_transfer_to_cj = true`).
- CJ's applicable requirements permit a synthetic reference: ❌ **NOT established** — CJ's developer + portal docs are silent
  on AI-generated references (verified from CJ's own docs; `product/sourcing/create` requires a `productImage` but does not
  state whether a synthetic one is accepted). No allowlisted automated clarification channel exists (`cj-execute` does not
  expose the Ticket API, and the Ticket API has no sourcing-enquiry category — its sourcing ticket needs a pre-existing
  `sourcingId`).

**Therefore the image is retained internally and not transferred.** Per the founder's instruction, CJ's acceptance must be
clarified via an appropriate **authorised (founder-operated) channel** first — the founder's CJ account/portal or CJ account
manager (external sourcing communications are founder-only).

**Prepared submission (ready to fire once CJ acceptance is established + founder authorises the transfer):**
- `productName`: "Music Boxing Machine, Bluetooth Smart Boxing Trainer with LED Lights & Gloves"
- `productImage`: the accepted Strateloq **v2** reference (to be provisioned as a CJ-fetchable public URL at transfer time)
- `productUrl`: `https://shop.tiktok.com/gb/pdp/1730017373109787254` (verified, from the Kalodata product id)
- `acceptSimilar`: **0** · substitutes + cosmetic variants explicitly rejected
- `remark` / disclosure (verbatim, to accompany the image): *"The attached image is an AI-generated product-identification
  reference created by Strateloq from observed product characteristics — it is NOT a photograph of a verified physical
  sample. Please source this EXACT product only: a circular smart music boxing machine with six circular target pads in a
  2-2-2 layout, flat pads with Y-shaped three-section markings and silver surround rings, a central digital display with
  three control buttons, discrete multicoloured radial LED strips, Bluetooth + music, supplied with gloves. Reject any
  cosmetic or functional variant. Confirm before proceeding whether an AI-generated identification reference is acceptable."*
- No fabricated dimensions, supplier identifiers or technical specifications.

**Clarification question for the founder's CJ channel:** *"Does CJ's sourcing service accept a clearly-labelled
AI-generated product-identification reference (not a photo of a physical sample) as the required sourcing image, when
accompanied by the product name, a public product URL and written specifications?"*

**Cost/quota:** CJ sourcing is free/non-binding; account quota ample (8/1000 used historically). No monetary spend,
purchase, quotation acceptance or financial commitment is authorised or performed. CJ live-calls master switch remains OFF.

**Remaining deploy step (when transfer is authorised):** wire `cj-execute`'s `sourcing.create` to send the full documented
body via `fn_pia_sourcing_cj_request_body` (it currently sends only `{productUrl, remark}`), and provision a CJ-fetchable
public URL for the v2 reference. Deferred deliberately until the transfer is actually authorised, to avoid deploying an
untested image-transfer path prematurely.

## 3. §5 Non-chargeable verification — COMPLETE
| Surface | Result |
|---|---|
| Automated product identity resolution | ✅ boxing = `identity_understood_rights_unconfirmed`, identity_established (10 verified facts), commercial use correctly **blocked** (AI ref never establishes exact identity; discovery-only evidence never confirms commercial rights) |
| Supplier recommendations (subscriber-safe) | ✅ `get_supplier_recommendation` ok; tenant-scoped, read-only, candidate/confirmed labelled |
| Sourcing request reconciliation | ✅ boxing/pig `IMAGE_BLOCKED`; ski-mask `SUBMITTED_AWAITING_CJ_REPLY` (ticket T202612241211272061); Nitro `PENDING_EXTERNAL_CJ_SOURCING` — no duplication |
| Manual upload + AI-enhancement | ✅ `fn_pia_manual_pathway_selftest` ok |
| Original + enhanced asset registration | ✅ `fn_pia_register_uploaded_image` / `_register_enhanced_asset` (originals preserved; enhanced versioned + synthetic-flagged; discovery imagery never an enhancement source) |
| Authenticated generation orchestration | ✅ `pia-generate` (getUser-validated), signer, executor, evaluator, budget reserve/settle intact |
| Asset reuse across commercial modules | ✅ accepted assets register `FIRST_PARTY_OWNED` for Creative Studio / Store / ads (unified library) |
| Two-tier security | ✅ `fn_supplier_permission_selftest` ok; sourcing founder-only, non-founder blocked; cross-tenant blocked |
| Five separated results | ✅ `fn_pia_evaluation_result_model` — photo never overrides identity; exact requires actual-fidelity |

**Frontend (§5):** reconciled against the 7 Jan 2027 list — items A, E–H, I–L, M–Q, R–W already cover automated identity
resolution, supplier recommendations + comparison + exact-match status, founder-only sourcing controls, sourcing-reference
vs commercial classification, manual upload + original-vs-enhanced + reuse. **No genuinely missing item; no duplication.**

## 4. Subscriber / founder separation (§4) & budget (§6)
Preserved and re-verified server-side. Automated discovery/comparison/recommendations = eligible subscribers (read-only);
external sourcing submission/communications/quotations/approval = founder-only. No weakening.

**Commercial five-image package (§6):** remains gated on **actual supplier confirmation + commercial rights + visual
evidence** — not started. When the supplier is confirmed, projected cost ≈ **$0.35** (5 images × ~$0.07 at 2K) will be
presented for approval, built on the actual verified product identity, to the established benchmarks.

## 5. Status
PIA.01–PIA.11 **OPEN**. The single genuine external gate is **CJ's acceptance of a synthetic sourcing reference**, to be
clarified via the founder's authorised CJ channel before the image is transferred; everything else for the controlled pilot
is prepared and verified.
