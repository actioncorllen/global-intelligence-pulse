# STRATELOQ TECHNOLOGIES — AUDIT CORRECTION PACKAGE 2: COMMERCIAL RIGHTS CLOSURE

**Status:** COMPLETE (read-only reconciliation) · **Date:** 2026-12-10
**Continues from:** commit `61c11ea` (Package 1 — Security Lockdown), migration `mig_422`, Addendum 203, Build Evidence row ~450
**Author session:** https://claude.ai/code/session_01QYpwmuq5sVjprZxHXB2bXA
**Supabase prod:** `nxaunmyihhjixxxljcqt` · **Branch:** `claude/sharp-archimedes-n0l0tl`

## 0. Scope, authority and non-negotiables honoured

This package is a **read-only commercial-rights reconciliation**. Per the founder's standing
constraints, in this package I have made:

- **No** additional paid provider calls, CJ points, Kalodata credits, cash, or Lovable spend.
- **No** new provider enquiries or integrations.
- **No** migrations, edge deployments, or schema changes.
- **No** changes to any rights flag, `candidate_source_enabled`, supplier activation, pricing or billing.
- **No** undoing of accepted work. BE389 remains **OPEN**; AWD.01 remains **pinned**; GOLD remains **11/22**.

Everything below is sourced from **existing** evidence already on file: the `catalogue_source_rights`
register, stored product evidence, the deployed `cj-execute` edge source, existing selftests
(re-run read-only), and prior Build-Evidence records (BE372/373/376/377, BE233/234, BE389). Where a
permission is not yet on file, I name the **precise outstanding instrument** rather than request it.

**Central distinction carried throughout (founder's §7 anchor):**
> *Rights clearance ≠ technical acceptance. Permission alone does not close a GOLD criterion that
> requires functional evidence; functional evidence alone does not grant a right the provider has
> not given.* A provider can be **green on rights and still OPEN on GOLD** (needs live functional
> proof), or **green on function and still blocked on rights** (needs a contractual instrument).

---

## 1. Bright Data — exact commercial dependency resolved

### 1.1 What is granted (evidence on file)
Register row `BRIGHTDATA` (updated 2026-12-02), sourced from **ticket #764233** (Alp Baruch,
2026-12-01), retrieved by the founder and recorded verbatim in BE372/BE373/BE376:

| Dimension | Flag | Basis |
|---|---|---|
| Internal analysis | `analyse_cleared = TRUE` | #764233 extract (1): derived use "generally permissible" |
| Derived display (in principle) | `display_derived_cleared = TRUE` | #764233 — provider permission **received in principle** |
| Raw / near-raw display | `display_cleared = FALSE` | #764233 extract (1): raw/near-raw outputs to end users need a specific Order Form |
| Image cache / raw redistribution / creative reuse | all **FALSE** | #764233 extract (2): no rights granted in third-party content |
| Retention of derived data | permitted | #764233 extract (3): independently-created derived structured data not required to be deleted on subscription end |

So: **AI-assisted internal analysis ✓**, **retention of derived intelligence ✓**, **derived
aggregate display to subscribers ✓ in principle** — provided the output is **not raw/near-raw**
and the **specific dataset's upstream is covered**. Strateloq's design displays only derived
aggregates (seller counts, price ranges, saturation; verbatim seller list withheld; no raw
snippets/images), which satisfies the "not raw/near-raw" condition (see §6).

### 1.2 The structural gap (the honest finding, per BE376)
The outstanding permission is **not** "provider says yes" — that is received in principle. It is
**upstream source-use clearance for the specific dataset**, and this gap is **structural**:

- It does **not** change by pointing Bright Data from Google Shopping to Amazon/Walmart. Switching
  the target marketplace does **not** by itself create a clearance.
  - *Self-serve scraper mode:* Strateloq directs collection → the target site's ToS governs →
    #764233 disclaims third-party-site rights and the MSA places upstream-IP risk on Strateloq.
    Same rights structure as Google Shopping.
  - *Licensed/pre-collected dataset mode:* Bright Data represents lawful collection and licenses
    it, **but** the MSA grants **no explicit derived-display right** (deferred to a per-dataset
    Order Form, §10.3.IV, unpublished) and §3.5/§8 indemnify Bright Data for third-party IP.
- Therefore the alternative dataset (Amazon primary; Walmart optional via GTIN) operates
  **technically independently** of Google Shopping, but carries the **same rights structure**.

### 1.3 The precise remaining contractual permission
> A **Bright Data Order Form (or written scope statement) under ticket #764233** that (a) names the
> specific dataset (recommended: Amazon eCommerce; Walmart optional), (b) confirms the licensed
> **derived, non-raw, internal-SaaS-display** use is permitted, and (c) confirms Bright Data's
> lawful-collection representation covers it so **no separate upstream Amazon/Walmart permission**
> is required.

**Status of that instrument:** the consolidated #764233 follow-up requesting exactly this was
**drafted in BE376 §5** and is recorded. There is **no reply on file** granting dataset-specific
derived-display scope (BE379 §8: "Google-Shopping-specific customer-publication permission is not
expressly established; raw/near-raw end-user display would additionally require an Order Form (not
intended)"). Per this package's constraints I do **not** send it; I record it as the exact
outstanding external document. **EXTERNALLY BLOCKED** — founder/provider action.

### 1.4 Verdict
Bright Data is **rights-cleared for internal analysis and retention now**; **customer-facing
derived display is contractually gated** on the dataset-specific Order Form. No code defect; the
register already encodes this correctly (`display_cleared=false` fail-closed). **Classification: B.**

---

## 2. DataForSEO — two distinct data products, separated

Two register rows, both governed by the same captured ToS (BE234, 2026-11-20; document stamp
12 June 2026 on file) plus Kate's 20 Nov permission (Gmail `1a1fb5da11e1432d`: storage +
resale-to-clients, no attribution required):

| Row | Product | `analyse_cleared` | `display_derived_cleared` | Usable now |
|---|---|---|---|---|
| `DATAFORSEO` | Google-Ads **keyword demand** | TRUE | FALSE | Internal demand analysis ✓ |
| `DATAFORSEO_MERCHANT` | Merchant / Shopping listings | TRUE | FALSE | Internal analysis ✓ |

**Key separation (founder's §2 — do not treat all DataForSEO as blocked by one permission):**

- **Keyword-demand (DATAFORSEO):** internal analysis, storage, retention and monitoring are
  **cleared now**. This powers GPD.06 search-demand evidence **internally**. The only thing not
  cleared is **customer-facing display**, because the *display* decision (not the *analysis*
  decision) is tied to the Google upstream question (GPD.01 leg B).
- **Merchant/Shopping (DATAFORSEO_MERCHANT):** same — internal analysis cleared; customer display
  of derived competitor/price aggregates is gated by the same Google-upstream judgment.

Both `display_derived_cleared=FALSE` flags are therefore **correct and intentional**: they fail
closed on the *one* outstanding decision (Google upstream for customer display), not on analysis.

**The single outstanding decision (GPD.01 leg B):** whether derived, non-identifying aggregates
built from Google-sourced merchant/keyword data may be **displayed to paying subscribers**. This is
a legal/founder judgment on upstream source terms — **EXTERNALLY BLOCKED** (not a code change). The
reversible release procedure (preconditions + rollback, no flag flipped) is already on file from
BE354 T1 / BE355 T1. **Classification: B** (launch-relevant, display gated; internal analysis cleared).

---

## 3. CJ — freight & supplier-research compliance, WITH ACTUAL EVIDENCE

The founder required actual supporting evidence, not a conclusion. Here is the evidence, then the
determination.

### 3.1 Actual stored freight evidence (macro lens, read-only, 2026-12-10)
From `commerce_supplier_products.supplier_enrichment → freight.US` (the only freight record on file):

```
method:       freightCalculate
disclaimer:   "Shipping ESTIMATE from CJ freightCalculate (research figure, not a transactional
               quote; CJ terms 2026-11-22). Shipping estimate != guaranteed delivery."
provenance:   "BE389 single live freightCalculate, net_request_id=298, cj_code=200, 2026-12-08"
origin_basis: "stored_shipping_country_codes (CN_US, US) -> US domestic warehouse line"  (derived, not assumed)
landed_cost_us:
  total_usd: 7.00  supplier_cost_usd: 7.00  destination_shipping_usd: 0.00
  excludes: [import_duties, vat_sales_tax, customs_clearance, payment_processing,
             advertising, returns, platform_fees]
  unknown_fees_note: "Fees not returned by freightCalculate remain UNKNOWN (never zero);
                      CJ returned taxesFee=0 and clearanceOperationFee=0 for US domestic."
```
There are **no CJ image fields** stored in this record (images are never displayed from freight).

### 3.2 Actual deployed executor evidence (`cj-execute` edge, current source)
```
line 4:  // method allowlist (image search is NOT allowed) ...
line 21: const ALLOWED = ["setting.get","product.query","stock.query_by_vid",
                          "sourcing.create","sourcing.query_list","product.list","freight.calculate"]
line 150-181: freight.calculate -> POST /logistic/freightCalculate ONLY
              {startCountryCode,endCountryCode,products:[{quantity,vid}]} server-constructed;
              origin derived from stored verified shipping lines (NOT assumed); fail-closed if not
              server-constructed / products invalid / vid not bound; "shipping estimate != delivery
              guarantee; unknown fees stay UNKNOWN (not zero)".
```
There is **no** `freightOrder` / order-placement / transactional-freight endpoint anywhere in the
allowlist. The only freight call possible is the **research estimate**.

### 3.3 Economics-engine evidence
`fn_resolve_supplier_economics` / `fn_supplier_economics` label the figure
`RESEARCH_FREIGHT_ESTIMATE`, "not a transactional quote (CJ terms 2026-11-22)", treat missing
fees as **UNKNOWN (never zero)**, and never assume shipping = 0 (BE239 Task 4; preserved).

### 3.4 CJ terms (2026-11-22) and determination
CJ's 2026-11-22 wording permits: research-only freight/landed estimates **if independently
calculated and labelled approximate**, with caching permitted (consistent with inventory
refresh); it treats **transactional/live freight** differently (must be live, not cached) and does
**not** auto-license product images.

**Determination — COMPLIANT, no correction required:**
- The stored figure is CJ's `freightCalculate` **research** output, **explicitly labelled** as an
  approximate research estimate, **not** a transactional quote. ✓ (matches the "labelled
  approximate" condition)
- It is cached as **research evidence** (refresh-eligible), not presented as a live transactional
  quote. ✓
- No transactional/order freight path exists in the executor. ✓
- CJ images are **not** displayed (allowlist excludes image search; `cj_image_rights` selftest
  below proves display-gating). ✓
- `cj_image_rights` selftest (re-run 2026-12-10): **8/8 pass** — `RIGHTS_UNVERIFIED` blocked,
  `research_display` only, advertising/download/analysis **false**, image-override wins, revoked
  ignored, supplier-level scope, no synthetic persisted.

**Honest residual nuance (recorded, not a defect):** the stored figure is CJ's own
`freightCalculate` output labelled as an approximate research estimate. BE239 Task 4 already
assessed this as permitted research use under CJ terms; nothing in Package 2 changes that basis.
No evidence is deleted.

### 3.5 How subscribers get fresh supplier research without founder privileges
Live CJ calls are **founder-only** (dispatch gate `fn_is_founder_uid`; Package 1 locked grants to
`service_role`). Subscribers do **not** call CJ. They read **stored** supplier evidence through
`auth.uid()`-gated readers (`fn_supplier_research_products`, `fn_resolve_supplier_economics`),
tenant-isolated. "Fresh" research is produced by the **founder-run discovery/refresh** pipeline and
projected into subscriber workspaces — not by granting subscribers live-call privileges. This is
the correct separation and needs no change. **Classification: A** (active supplier source;
internal + research-estimate display cleared; raw/image display correctly `false` and not intended).

---

## 4. Kalodata — commercial discovery readiness verified

### 4.1 Rights (most display-cleared provider on file)
Register row `KALODATA` (BE233, reconciled from Andrew Lin <andrew.lin@kalodata.com> 2026-11-11
"Re: Commercial…"): `analyse_cleared=TRUE`, `display_cleared=TRUE`, `display_derived_cleared=TRUE`,
`display_cache_images_cleared=TRUE`; `redistribute_raw=FALSE`, `commercial_redistribution=FALSE`,
`reuse_creative=FALSE`. Research-display (incl. images, attribution, caching) is **documented and
permitted**; **raw resale is prohibited** by the same email (not intended). This is the **only**
provider cleared for customer-facing display today.

### 4.2 Operational implication of `candidate_source_enabled = FALSE` (founder's §4)
I traced every reader of the flag. `KALODATA.candidate_source_enabled=false` is read **only** by
`fn_supplier_candidate_lookup_stored` (plus its two selftests) — i.e. the **supplier-candidate
screening** path. It is **correct by design**: Kalodata is a **market/social-attention source, not
a supplier source**, so it must not surface as a sourcing *candidate*.

It does **NOT** gate any of: Product Discovery, Workspace Overview, Shared Catalogue, subscriber
research, auto-discovery, or saved monitoring. Those run off
`discovery_provider_market_config`, where **KALODATA is enabled and supported in 9 markets**
(DE, ES, FR, GB, IT, MY, PH, SG, US; IE disabled). So social-attention discovery is operationally
live where configured; the `false` candidate flag has **zero** adverse effect on discovery/display.

### 4.3 Existing authorised activation mechanism (no new flag, no AWD.01 duplication)
Activation is the **existing discovery-refresh chain**: `fn_discovery_refresh_*` →
`kalodata-discovery` edge, gated by provider budget + discovery credits + broker nonce (Package 1
confirmed `kalodata-discovery` uses `SUPABASE_SERVICE_ROLE_KEY`, so the Package 1 revokes do not
break settlement). Dependencies: open provider/market budget and discovery-credit allowance. No
flag change is needed and AWD.01 is **not** duplicated. **Classification: A** (rights-complete for
intended research display; live where configured).

---

## 5. Remaining providers — A/B/C/D classification (all 13 rows)

**Classification key:**
- **A — Launch-usable now:** integrated and rights-cleared for its intended launch use.
- **B — Launch-relevant, rights-incomplete:** needs a named external instrument before customer display.
- **C — Available / secondary, not launch-critical:** integrated or candidate-enabled but not
  required for the minimum launch; display not cleared and not relied upon.
- **D — Not used at launch:** retired or not pursued; no launch dependency.

| Provider | Role | Flags (analyse / disp / disp_derived) | Class | Rationale |
|---|---|---|---|---|
| **KALODATA** | Social-attention market intel | T / T / T (+images) | **A** | Only fully display-cleared source (email 2026-11-11); live in 9 markets; candidate=false correct-by-design. |
| **CJ** | Primary active supplier | T / F / T | **A** | Supplier research + research-estimate display cleared; raw/image display `false` and not intended; freight = research-only (§3). |
| **DATAFORSEO** | Keyword demand | T / F / F | **B** | Internal demand analysis cleared now; customer display gated by GPD.01 leg B (Google upstream). |
| **DATAFORSEO_MERCHANT** | Merchant/Shopping listings | T / F / F | **B** | Internal analysis cleared; customer display of derived competitor/price aggregates gated by GPD.01 leg B. |
| **BRIGHTDATA** | Competition/saturation market intel | T / F / T(principle) | **B** | Analysis + retention cleared; customer derived-display gated on dataset-specific Order Form (§1.3). |
| **ALIEXPRESS** | Secondary supplier candidate | F / F / F | **C** | BE366 integrated fail-closed; dev profile approved (Dropshipping Individual); commercial redistribution not confirmed; CJ is primary — not launch-critical. |
| **EBAY** / **EBAY_MARKETPLACE** | Competitor-identity candidate | F / F / F | **C** | Browse API public-data-only + deletion exemption; customer display not cleared (eBay API License Agreement; BE380/381/383 reviewed). Uncleared → excluded from customer counts (see §6). Secondary. |
| **META_AD_LIBRARY** | Advertiser evidence | F / F / F | **C** | GPD.09 advertising is **OPTIONAL** (BE349 P3 narrowed scope); display rights to confirm; not launch-blocking. |
| **TIKTOK** | Advertiser evidence (ad library) | F / F / F | **C** | GPD.09 optional; ad-library research scope; display to confirm. (Kalodata separately covers TikTok social-attention under its cleared email.) |
| **REDDIT** | Community context | F / F / F | **D** | Redistribution not intended; not a launch dependency. |
| **FASTMOSS** | (retired) | F / F / F | **D** | Retired/quarantined, dispatch-off (task #16); no clearance; not used. |

**Do-not-over-block check (founder's §5):** no unanswered enquiry is treated as a launch blocker
unless it gates an *intended* launch use. The minimum launch relies on **A-class only** (Kalodata +
CJ); B-class providers gate *optional/enhanced* customer display; C/D are not required. No approved
provider is replaced and no new integration is commissioned.

---

## 6. Rights propagation verified (reuse-first, read-only)

Package 2 changed no code, so per the founder's instruction I re-ran **existing** tests to confirm
propagation is intact end-to-end (product cards, scores, comparisons, shared catalogue, saved
products, supplier research, cached media). Results (2026-12-10, production):

| Surface / boundary | Test (existing) | Result |
|---|---|---|
| Aggregate competitor **display** (GPD.01) | `fn_gpd01_aggregate_display_selftest` | **5/5 OK** — no verbatim identity leak; aggregate counts correct; FE withholds; marketplace channels counted separately; verbatim identities withheld. |
| **Uncleared-source exclusion** at the evidence boundary | `fn_product_competitor_evidence_selftest` | **6/6 OK** — incl. `UNCLEARED_SOURCE_EXCLUDED`: **162 uncleared eBay-Browse offers excluded** from counts/range/ad-summary (retained for audit only); honest `UNKNOWN`; country isolation (JP empty); **cross-tenant rejected**. |
| CJ **image** rights classification (display vs analysis vs cache vs download) | `fn_cj_image_rights_selftest` | **8/8 OK** — `RIGHTS_UNVERIFIED` blocked; research-display only; advertising/download/analysis false; image-override wins; revoked ignored; supplier scope; no synthetic persisted. |
| CJ **freight** propagation | stored evidence (§3.1) + economics labelling | Research estimate labelled; UNKNOWN-not-zero; no image exposure. |

This confirms the `catalogue_source_rights` register **propagates correctly to the customer
boundary**: cleared sources flow to derived aggregates; uncleared sources (eBay) are withheld from
customers but retained for audit; CJ images are display-gated; tenant/country isolation holds. PAL
and release gates are untouched. Nothing new or changed to investigate.

---

## 7. Required final report — consolidated answers

**(a) Granted permissions + evidence.** Kalodata (full research display, email 2026-11-11); CJ
(supplier research + research-estimate freight/landed-cost, terms 2026-11-22, BE389
`net_request_id=298`); DataForSEO keyword + Merchant (internal analysis/storage/resale-to-clients,
Kate 20 Nov + captured ToS); Bright Data (internal analysis + retention + derived display *in
principle*, #764233).

**(b) Outstanding contractual requirements (external).**
1. **Bright Data** dataset-specific **Order Form** confirming derived non-raw internal-SaaS-display
   scope and upstream coverage (§1.3) — follow-up drafted BE376 §5, **not replied**.
2. **DataForSEO / GPD.01 leg B** — legal/founder judgment on displaying Google-sourced derived
   aggregates to subscribers (§2).
3. *(Optional)* eBay / Meta / TikTok customer-facing display authorisation — only if the optional
   enhanced scope is pursued.

**(c) Launch-critical vs unnecessary.** Critical to the **minimum** launch: **Kalodata + CJ**
(both A). Enhancing but **not** critical: DataForSEO + Bright Data (B — gate optional customer
display). Not required: AliExpress, eBay, Meta, TikTok (C); Reddit, FastMoss (D).

**(d) A/B/C/D classification.** §5 table (A×2, B×3, C×5, D×2).

**(e) GOLD-criteria each permission helps.**
- Kalodata → GPD.07 (social attention) and the social-signal inputs to GPD.06/08/10/11.
- CJ → GPD.16/19 (supplier identity/link) and supplier economics for the Discovery journey.
- DataForSEO keyword → GPD.06 (search demand, internal today).
- DataForSEO Merchant + Bright Data → GPD.01/08/10/11 (competition / seller-count / saturation —
  customer display gated).
- Rights clearance **contributes** to these units; it does **not** close them — each still needs
  functional evidence (e.g. GPD.08/10/11 share the competition/seller-count/saturation evidence gap;
  GPD.01 sole leg B is the upstream legal decision).

**(f) Technical status.** All integrations deployed and fail-closed; executor allowlist locked
(§3.2); Package 1 grants service-role-only; 3 propagation selftests green (§6). No technical blocker.

**(g) Compliance defects.** **None found.** CJ freight is COMPLIANT with evidence (§3). The `false`
display flags on DataForSEO/BrightData are intentional fail-closed states, not defects.

**(h) Smallest corrections.** **None applied and none required** — this is a reconciliation; the
register already encodes the correct rights posture. No migration, no flag change.

**(i) External dependencies.** The two instruments in (b)(1) and (b)(2) are the only true blockers,
both **EXTERNALLY BLOCKED** (provider/founder/legal), not engineering.

**(j) Minimum lawful launch scope vs full intended scope.**
- **Minimum lawful launch (available now):** Product Discovery powered by **Kalodata**
  (social-attention, 9 markets, full display rights) + **CJ** (supplier research, identity,
  research-estimate economics) + DataForSEO keyword demand used **internally**. Competition/
  saturation shown only as rights-safe derived aggregates from cleared sources (uncleared excluded).
- **Full intended launch scope (adds, once instruments land):** customer-facing derived
  competition/price/saturation display from DataForSEO Merchant + Bright Data (needs (b)(1)+(b)(2));
  optional advertiser evidence (Meta/TikTok) and marketplace-competitor display (eBay).

**(k) Rights-clearance ≠ technical-acceptance.** Reaffirmed. Kalodata and CJ are rights-cleared for
their intended launch use, yet GPD units depending on them stay **OPEN** until live functional
evidence is accepted. Conversely, Bright Data/DataForSEO are technically deployed yet their
customer-display contribution is **rights-gated**. **GOLD remains 11/22; BE389 OPEN; AWD.01 pinned.**

---

## 8. Records & next step
- This report. Master-doc **Addendum 204**. Build-Evidence Sheet row (BE390). Audit-findings doc
  annotated (AUD commercial-rights line). Commit on `claude/sharp-archimedes-n0l0tl`.
- **Package 2 is complete. STOP before Package 3** (per the founder's directive — do not begin
  Package 3 / frontend cleanup).
