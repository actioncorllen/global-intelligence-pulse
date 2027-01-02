# PIA — Unified Automated + Manual Product Visual Intelligence Engine — Acceptance Report
**Date:** 2027-01-02 · **Tenant:** founder `7c8ddf9d…228b61` · **Supabase:** `nxaunmyihhjixxxljcqt`
**Budget:** image pilot committed **$2.13 / $3.00**, **$0.87 remaining** (this run spent $0.40).

---

## 1. Headline outcome — the engine now produces a complete five-image package end-to-end

The long-standing blocker was never the generator; it was **evidence rights** — no provider permission allows
transferring a discovered product's reference image to a third party, and the automated (My Searches → CJ) path
stalls there. This assignment's **manual pathway** removes that dependency: an **owned/licensed** image is real
captured evidence, so the product is identity-established and commercial-rights-confirmed **without** any supplier
resolution. Demonstrated today with an authorised test fixture:

| # | Deliverable | Format | Evaluator total | Identity | Critical fail | Looks like photo |
|---|-------------|--------|-----------------|----------|---------------|------------------|
| 1 | Uploaded original (fixture) | 1:1 | — (input) | — | — | yes |
| 2 | Three-quarter studio | 1:1 | **91** | 95 | none | yes |
| 3 | Alternative angle | 4:5 | **90** | 95 | none | yes |
| 4 | Macro / feature detail | 1:1 | **92** | 95 | none | yes |
| 5 | Lifestyle / in-action | 16:9 | **93** | 95 | none | yes |

All four generated shots clear §7 (≥90, no critical identity failure, no CGI appearance) and preserve one identity
across the set (same matte-charcoal body, bamboo lid, silicone grip band, brushed-stainless rim). Evaluator:
`pulse-saas-quality-judge` (Gemini vision). Generator: `gpt-image-2.6-sunburst` quality `high`, reference-conditioned.

> **Fixture disclosure (§10).** The fixture is a **Strateloq-owned, clearly-fictional demo object** (a generic
> travel mug, no brand), standing in for a user's owned upload. It is **not** a verified photo of a physical sample
> and makes **no** claim about a real My Searches product. It demonstrates the mechanism and the quality bar only.

Delivered to the founder: the five full-resolution images + a labelled contact sheet.

---

## 2. What was built this date (manual pathway — §5) — reuses all existing infrastructure

Migration `pia_manual_pathway_uploads` (no new engine; extends the existing gates):

- **`fn_pia_register_uploaded_image(product, storage_ref, display_url, mime, ownership, provenance)`** — founder-only,
  cross-tenant rejected; requires an explicit ownership basis (`OWN_PRODUCT` / `SUPPLIER_PERMISSION` / `LICENSED`);
  registers the upload as **`CUSTOMER_OWNED`** (provider `USER_UPLOAD`). Owned uploads count as **captured evidence**.
- **`fn_pia_register_enhanced_asset(product, source_asset, storage_ref, enhancement, provenance)`** — registers an
  enhanced/generated output as a **separately versioned `FIRST_PARTY_OWNED`** asset, **synthetic-flagged**, with a
  `derived_from` lineage; **refuses** any source that is not owned/licensed, so **restricted discovery imagery can
  never become an enhancement source**. Originals are preserved (never overwritten).
- **`fn_pia_commercial_rights_state`** and **`fn_pia_visual_evidence_sufficiency`** updated to treat owned/licensed
  uploads as captured evidence → a manually-supplied product is **eligible with no CJ resolution required** (§5/§3).
- Selftest `fn_pia_manual_pathway_selftest()` → **ok**.

Reused unchanged: secure signer `pia-ref-sign`, executor `pulse-creative-image`, evaluator + identity validator,
model-selection, `pia-generate` orchestrator, budget reserve/settle, PAL, product-binding + four-gate architecture.

---

## 3. Automated pathway (My Searches → CJ — §3/§4) — complete but evidence-gated

The automated path is built and correct; it is held only at the **authorised-image** step, by design:

- **Sourcing contract completed + tested (non-chargeable).** `fn_pia_sourcing_cj_request_body` builds the full
  documented CJ `sourcing/create` body (`thirdProductId/VariantId/Sku`, mandatory `productName`+`productImage`,
  `productUrl`, `price`, **`acceptSimilar=0`**) with image-rights validation (rejects missing/blank,
  `pulse-research-reference`, signed-private token URLs, non-http). `fn_pia_sourcing_contract_test` → **ok**. This is
  the exact body `cj-execute` must send; wiring it in is a safe deploy-time step, unneeded until an authorised image exists.
- **CJ sourcing policy (§4), from the provider's own docs + prior correspondence — no new enquiry needed for these:**
  CJ `sourcing/create` **requires `productImage`** (no URL-only pathway). The one remaining open question — *will CJ
  source from a public URL + written specs alone, with no image-transfer rights?* — is the single consolidated enquiry
  already prepared (reconciled against the 2026-12-08 CJ thread), for the founder to send. No portal bypass.
- **Evidence-transfer rights (§4), definitive:** the `catalogue_source_rights` matrix shows **no** source clears
  creative reuse or commercial redistribution (Kalodata = research display with attribution only; DataForSEO Merchant
  = reference only; PricesAPI excludes retailer images; AliExpress fail-closed). **Public accessibility ≠ permission.**

**Net:** the automated path reaches an exact CJ match + prepares a compliant request; it **cannot submit a reference
image** until either (a) an authorised image-acquisition pathway exists, or (b) CJ confirms URL/spec-only sourcing.
The manual pathway is unblocked and is the recommended route for founder-owned/own-supplier products meanwhile.

---

## 4. Acceptance checks (§10)

| Check | State |
|-------|-------|
| Correct My Searches product cannot be replaced by a similar product | PASS — four-gate membership (discovery-run + provenance + method), exact-match only, `acceptSimilar=0` |
| Sourcing preparation can run before supplier confirmation | PASS — `fn_pia_prepare_sourcing_request` prepares independently of supplier match |
| Unauthorised sourcing submissions rejected | PASS — image-rights validation rejects restricted/discovery/signed-private imagery |
| Founder can approve an eligible CJ sourcing request | PASS (FE items J/K spec'd) — backend submit is budget-gated `cj-execute`; master switch default OFF |
| Restricted image transfers remain blocked | PASS — validation + rights matrix; no signed-URL circumvention |
| Manually uploaded authorised images can be used or enhanced | PASS — `fn_pia_register_uploaded_image` + `_register_enhanced_asset` |
| Five-image package preserves exact product identity | PASS — demonstrated, identity 95 across all four generated shots |
| Assets reusable across existing modules | PASS — accepted assets register `FIRST_PARTY_OWNED` for Creative Studio / Store / Shopify / ads (unified library) |
| Budget controls effective | PASS — reserve $0.40 → settle $0.40; ceiling enforced; $0.87 remaining |

Selftests: `fn_pia_manual_pathway_selftest` ok · `fn_pia_sourcing_contract_test` ok · `fn_pia_five_image_selftest` ok.

---

## 5. Frontend (§9) — reconciled against the 7 Jan list, no duplication

`docs/FE-EXECUTION-LIST-2027-01-07.md` now carries: item A (manual upload), E–H (automated My Searches generation),
I–L (sourcing surface), and the new **M–Q (manual Ad Creative Studio enhancement surface)** — upload owned image,
use-or-enhance, original-vs-enhanced comparison, angle/lifestyle variations, unified-library reuse. All spec-only;
no Lovable credits consumed; build awaits the authorised date + estimate.

---

## 6. Budget, safety, status

- **Budget:** $2.13 / $3.00 committed, **$0.87 remaining**. No new providers/subscriptions/video. Reserve→settle honoured.
- **Security/rights preserved:** separate asset-signing vs webhook credentials; PAL, tenant/country isolation, founder-only
  beta controls, CJ master switch OFF, `acceptSimilar=0`, exact-match-only, no auto-purchase — all intact. No discovery
  imagery transferred externally; no signed-URL circumvention; synthetic outputs flagged and never presented as photos of
  physical samples.
- **Genuine external items (unchanged, for founder):** (a) an authorised image-acquisition pathway **or** CJ URL/spec-only
  confirmation, to unblock the automated CJ submission for boxing `bfdb199d` / pig `7090afad`; ski-mask + Nitro remain
  reconciled and awaiting CJ. The manual pathway needs none of this.
- **PIA.01–PIA.11:** remain **OPEN** pending full automated end-to-end (authorised-image dependency) + founder acceptance
  of the manual-pathway demonstration.
