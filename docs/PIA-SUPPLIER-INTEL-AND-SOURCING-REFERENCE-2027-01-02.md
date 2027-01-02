# PIA — Automated Supplier Intelligence, Founder-Only Sourcing & Sourcing-Reference-from-Facts — Acceptance Report
**Date:** 2027-01-02 · **Tenant:** founder `7c8ddf9d…228b61` · **Supabase:** `nxaunmyihhjixxxljcqt`
**Budget:** ledger verified **$2.1347 / $3.00 committed, $0.8653 remaining**. No chargeable operation this turn.

---

## 1. Preserved (not restarted)
Commit `af83ae2` and all prior validated infrastructure are preserved. The fictional mug fixture (scores 90–93, identity
consistency 95, no critical fail) stands as **evidence of generation quality + cross-image consistency only** — not as
identity fidelity to a physical product. It was **not** regenerated. No new fictional fixtures were produced.

## 2. Two separate supplier capabilities (§2) — built + security-proven, no duplication

**A. Automated Supplier Intelligence (subscriber-safe, read-only).** Reuses the existing resolution/economics/ranking/risk
stack (`get_product_supplier_state`, `fn_resolve_supplier_economics`, …). New `get_supplier_recommendation(product, market)`
is a thin, tenant-scoped, read-only composer: supplier state + economics (landed cost / net profitability where resolved) +
**candidate vs exact-verified** labelling + "sourcing required without inventing a supplier relationship." It exposes **no**
sourcing-initiation path.

**B. External sourcing (founder-only).** `fn_pia_prepare_sourcing_request`, `fn_pia_sourcing_apply_result`,
`fn_pia_supplier_resolution_status` and the `fn_cj_execute_gate` are all **founder-guarded server-side**.

**§10 security — proven statically and behaviourally** (`fn_supplier_permission_selftest` → ok):

| Surface (as a non-founder `1111…5555`) | Result |
|---|---|
| `fn_pia_prepare_sourcing_request` | `founder_only` |
| `fn_pia_sourcing_apply_result` | `founder_only` |
| `fn_pia_supplier_resolution_status` | `founder_only` |
| `fn_pia_sourcing_reference_spec` / `fn_pia_reference_class` | `founder_only` |
| `fn_cj_execute_gate` | `allowed:false` (and founder-guarded) |
| `get_supplier_recommendation` on a non-owned product | `product_not_found_or_forbidden` (tenant isolation) |

Subscribers cannot initiate or approve sourcing on any RPC/edge/gate surface. CJ live-calls master switch remains **OFF**.

## 3. Sourcing reference from permitted FACTUAL evidence (§3/§4) — the genuine unlock

The image-transfer wall only ever applied to **restricted discovery/supplier imagery**. A reference generated **purely from
verified facts** (from-spec, *never* conditioned on the restricted discovery image) is **Strateloq-owned synthetic** and is
therefore clear to transfer on our rights side. Built:

- **`fn_pia_sourcing_reference_spec(product)`** — assembles verified facts; readiness keys on **distinctive visual identity**
  (colours, component_count, geometry, distinctive_features); dimensions/materials are recommended (reported, non-blocking,
  lower confidence) — **never fabricated**; `generation_mode = FROM_SPEC_FACTS_ONLY`, `conditioning = NONE`.
- **`fn_pia_reference_class(product)`** — distinct eligibilities: **sourcing_reference** (synthetic, Strateloq-owned,
  generatable pre-supplier, **not** commercial-publication-eligible, CJ-transferable on our side; provider acceptance of AI
  refs flagged UNCONFIRMED) vs **commercial_package** (needs verified identity + commercial rights + ≥5 images + ≥90).
- **`fn_pia_reference_validation_method(product)`** — validates the from-spec reference against the **actual discovered
  product** (discovery image, internal evaluator comparison, display-only — never transferred, never used to condition
  generation), not merely against another AI reference.

**Boxing `bfdb199d` is now demonstrably ready.** Five verified facts were recorded from the founder's own authoritative
description (session correspondence) + internal discovery-image observation, basis `DISCOVERY_IMAGE_OBSERVED` (identity
understood; commercial rights **not** implied). Dimensions were deliberately left unrecorded (unverified, not fabricated).
Result: `ready_to_generate: true`, confidence **MODERATE**, `rights_clear_to_transfer_to_cj: true`,
`qualifies_commercial_publication: false`. The one non-fabricated gap (dimensions) is reported, not invented.

## 4. CJ sourcing policy (§5) — reconciled from CJ's own docs; no duplicate enquiry needed

Read directly from `developers.cjdropshipping.com/api2.0`:
- **`product/sourcing/create`**: `productName` + `productImage` **required**; `productUrl` is optional and does **not**
  replace the image. **No URL-only API path.**
- **Ticket API** (section 10): real (`ticket/create`, `ticket/order/create`, optional attachments) but has **no
  sourcing-creation category** — its only sourcing-linked ticket (`PRODUCT_ISSUE`) requires a **pre-existing `sourcingId`**.
  So the Ticket API cannot originate sourcing from a URL + specs.
- **Merchant portal**: a **link/URL-based** sourcing path appears to exist (distinct from the API, founder-operated), but
  whether it accepts URL + specs with **no image** could not be confirmed — CJ's help host (`cjdropshipping.com`) is not in
  the session allowlist.

**Conclusion:** the API answer is definitive (image required); no provider API enquiry is warranted. The **one** residual
external unknown is whether CJ's merchant portal accepts URL + specs with no image — **founder-answerable directly** in
My CJ → Sourcing, or by allowlisting `cjdropshipping.com`. The sourcing-reference-from-facts pathway makes this moot: it
produces a Strateloq-owned image to satisfy the mandatory `productImage`.

## 5. Priority products (§7) & existing requests (no duplication)
- **Boxing `bfdb199d`** (GB, £8.54, Kalodata `1730017373109787254`): genuine My Searches; exact workspace record used (not
  `3a3e39c8`, P03, keyhole-petal, or any inferred/fictional product). Reference **ready** (from facts). Orchestration
  `PIA-bfdb199d-GB` currently `IMAGE_BLOCKED` — the new from-facts reference is the compliant way to clear it.
- **Pig `7090afad`** (US, $17.85): genuine My Searches; 0 verified facts yet — needs its distinctive visual facts recorded
  before a reference can be generated (reported, not fabricated).
- **Ski-mask `56a6af36`**: `SUBMITTED_AWAITING_CJ_REPLY` (CJ ticket `T202612241211272061`, 2026-12-24) — reconciled, no
  duplicate. **Nitro `CSPU958989970`**: `PENDING_EXTERNAL_CJ_SOURCING` (founder-confirmed, dashboard authoritative) —
  reconciled, no duplicate.

## 6. Manual pathway (§8) & visual standards (§9)
Manual pathway intact (`fn_pia_register_uploaded_image` / `_register_enhanced_asset`; owned uploads = captured evidence,
no CJ needed; originals preserved; enhanced outputs versioned + synthetic-flagged; discovery imagery never an enhancement
source). Selftest ok. Benchmark A/B standards, five-image package, 2K/4K, 1:1/4:5/9:16/16:9, ≥90, no critical identity/rights
failure — all unchanged. Photorealism never overrides identity (enforced by the separated evaluator dimensions).

## 7. Frontend (§11) & budget (§12)
FE list updated with the **two-tier** surface (items R–W): subscriber recommendation panel, supplier comparison/confidence,
exact-match badge, founder-only sourcing controls (hidden for subscribers), sourcing-reference vs commercial classification,
founder-only reference preparation. No duplication of A/E–Q/I–L; spec-only; **no Lovable spend**.

**Projected cost for the next real-product pilot (for founder approval — nothing dispatched):**
one **from-spec boxing sourcing reference** at 2K, high quality ≈ **$0.11**, validated internally (non-chargeable) against
the discovery image. Budget after ≈ $0.75. The 5-image **commercial** package remains separately gated on commercial rights
(confirmed supplier or owned image), not on this reference.

## 8. Status
PIA.01–PIA.11 remain **OPEN** (automated real-product generation + identity-fidelity verification + founder acceptance
outstanding). No chargeable operations, subscriptions, purchases or video. One consolidated external unknown (CJ portal
image-optionality) is founder-answerable. Next programmes (Premium Creative Studio completion) **not** started, pending
founder review of this report.
