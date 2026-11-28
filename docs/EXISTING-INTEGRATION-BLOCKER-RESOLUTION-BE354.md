# BE354 — Existing-integration blocker resolution (continues BE353)

**Executed:** 2026-11-28 · **Authority:** founder "BE354 — resolve existing-integration blockers; continue from BE353; do not start new-provider integrations or repeat completed audits." **NOTHING deployed (production remains `df1e2f6` = BE336); 0 paid provider calls; no rights flag changed; no URL invented; no matching requirement downgraded; no member store/ad enablement; 18-country + tenant isolation preserved; original GOLD 11/22 unchanged; no unaccepted criterion marked complete. No new-provider integration proposed — all feasible existing-provider work is done or documented-blocked.** No code change was warranted this cycle (nothing is broken; the BE353 `mig_385` fix stands); the deliverables are precise reconciliations, verified evidence, a minimal reversible release procedure, and the exact deploy authorization.

---

## Task 1 — DataForSEO: GPD.01 reconciled; the single outstanding decision; minimal reversible release procedure
**Aggregate-display protections are IMPLEMENTED + ENFORCED (reused, verified live):** the rights-safe aggregate competitor/demand presentation (BE241/242, `mig_361`) + the customer-facing competitor/ad rights-gate (BE264, `mig_336/337`) hold — `fn_product_competitor_evidence_selftest` 6/6, `fn_product_ad_evidence_selftest` 16/16, `fn_gpd01_aggregate_display_selftest` ok (this cycle); eBay offers excluded, Meta advertiser evidence withheld `NOT_AUTHORISED`, verbatim seller lists withheld, aggregate ranges only. Legal package exists: `docs/GPD01-LEGAL-REVIEW-PACKAGE.md`.

**The single outstanding rights decision (precisely):** a qualified counsel sign-off on the one narrow Google-Shopping/Merchant **derived-aggregate-display** question (may derived, aggregated analytics computed from DataForSEO-Merchant data sourced from Google Shopping / Amazon public listings be shown to paying subscribers, raw rows never redistributed?) — **or** a formal founder decision to adopt the already-built aggregate presentation as the firm's interpretation. Provider permission is necessary-not-sufficient: `analyse_cleared=true`, but customer **display** rides this one decision.

**Minimal, reversible release procedure (verified preconditions; flags NOT changed here):**
- *Preconditions (verified live this cycle):* `catalogue_source_rights`: `DATAFORSEO` + `DATAFORSEO_MERCHANT` `analyse_cleared=true`, `display_derived_cleared=FALSE`; `customer_source_release`: 5 `dataforseo_merchant` rows all `released=false`; aggregate protections enforced (selftests green); `eBay`/`Meta` remain uncleared/withheld.
- *Release steps (founder, on the §1 decision + controlled-deploy approval):* (1) `UPDATE catalogue_source_rights SET display_derived_cleared=TRUE WHERE source_provider='DATAFORSEO'` (GPD.06 demand); (2) same for `DATAFORSEO_MERCHANT` (GPD.08/10/11 aggregate seller/price/saturation); (3) `UPDATE customer_source_release SET released=TRUE, released_at=now(), released_by='<founder>' WHERE source_store='dataforseo_merchant'` (5 rows). Touch nothing else (eBay/Meta/TikTok/Reddit, raw/cache-image flags untouched).
- *Post-release verify:* re-probe `fn_product_competitor_evidence` for a released product across ≥2 markets (per-market exclusions distinct, offers≠sellers, aggregate range, UNKNOWN preserved where absent); confirm a non-released product still shows UNKNOWN.
- *Rollback (fully reversible, flag-only, no code):* set the two `display_derived_cleared` back to FALSE and the 5 `released` back to FALSE → customer display reverts to UNKNOWN/withheld immediately (fail-closed). No schema/function change involved.

**Status:** GPD.01 OPEN (one legal/founder decision); GPD.06/08/10/11 ENGINEERING DONE, display blocked on it. No flag changed.

## Task 2 — CJ: product-level vs verified-variant binding reconciled; ski-mask investigated first
**Reconciliation (three distinct layers, correctly gated):** for the genuine ski-mask match `56a6af36` (GB) ↔ CJ `2609290358281623700` (sku `CJMZ3207828`):
- **Product-level identity** — `commerce_cross_supplier_identity` `bound=true`, tier `SAME_PRODUCT_IDENTITY`, confidence MEDIUM, `product_form_match=true`, **8 of 35 variants correspond** to the old-man-face concept. Provenance: "same underlying product confirmed at product level… exact variant not visually verified." This is a product-form match, not an exact-variant binding.
- **Verified-variant binding** — `variant_verified=false`; `commerce_concrete_supplier_resolution` `bound=false`, `identity_result=NO_VALID_CJ_MATCH`, `selected_variant=null`. Missing: `variant_image_vision_unavailable`, `no_shared_product_identifier`, `exact_variant_unverified`.
- **Verified supplier (customer surface)** — `fn_product_supplier_state` = `SUPPLIER_UNKNOWN`, `view_supplier_allowed=false`, `supplier_url=null`. The **stricter verdict correctly governs**: a product-level match is never promoted to a verified exact-variant supplier or a View-Supplier link.

**Official URL + variant evidence via available authorized access:** `supplier_product.product_url=null`; `fn_resolve_cj_product_url`=UNRESOLVED; CJ's authorised product/query API returns no product-page URL (BE267); the environment network blocks `cjdropshipping.com`; no authenticated CJ portal session; no attached machine. **No official URL is obtainable from this session, and none was invented.** Exact-variant evidence is likewise unobtainable here (image-vision unavailable; no founder-designated exact variant; no shared GTIN — the sampled variant "Black Cat with Velvet" is OUT_OF_STOCK, factory-replenishable). Strict identity verification preserved; matching not downgraded.

**Completion path (external/founder):** the founder retrieves the official CJ product-level URL from the CJ merchant portal and records it via `fn_record_supplier_product_url`, and designates/confirms the exact variant via `fn_record_supplier_identity_confirmation` (both ready + tested) → the resolver returns EXACT and the View-Supplier/supplier-positive journey becomes sightable. **GPD.16/19 remain NOT ACCEPTED** (GOLD rows 17/20 carry this, BE352/354).

## Task 3 — Kalodata: BE312–314 social evidence traced; BE353 "zero rows" explained
**Why BE353 reported zero rows:** `kalodata_video_research` is a dedicated video-research table that **was never populated** (0 rows — correctly empty). The genuine BE312–314 creator/community evidence lives in **`commerce_signals`**, not there:
- `COMMUNITY_ATTENTION` — **11 rows**, `visibility=TENANT_PRIVATE`, provenance `signal=INFERRED`, latest **2026-09-05**.
- `COMMUNITY_CREATOR_EVIDENCE` — **1 row**, `visibility=TENANT_PRIVATE`, provenance `signal=PLATFORM_REPORTED`, latest **2026-10-19**.
- (`social_post_results`: 3 META_FACEBOOK rows = founder-only **outbound** publishing infra, 2026-10-04 — not inbound social-demand.)

**Characterization (reused, no paid call):** the evidence is genuine but (a) **TENANT_PRIVATE** (gated, never released to customers), (b) **sparse** (12 rows total; the creator signal is a single PLATFORM_REPORTED row), (c) **aged** (Sep–Oct 2026), and (d) **INFERRED** for attention. The structured Kalodata creator/video COUNT metrics remain NULL (BE293). So BE353's statement was literally correct about `kalodata_video_research` but incomplete as a claim about "Kalodata social evidence"; this is the accurate trail. **GPD.07 social-demand is still NOT satisfiable** for customer display (private + uncleared community sources + sparse/aged) — not false-passed. No paid call was repeated.

## Task 4 — Regression + release readiness
**Backlog classification (`mig_379`–`mig_385`):**
| Migration | Class | Purpose |
|---|---|---|
| `mig_379` cs04 authorised-reference resolver | PRODUCTION (founder-only creative) | CS.04 |
| `mig_380` ORIGINAL_CONCEPT provenance | PRODUCTION (founder-only creative) | BE343 |
| `mig_381` product image metadata fns | PRODUCTION (CS.02 dimension surfacing) | BE345 |
| `mig_382` `fn_is_founder_uid` + creative RPC founder gates | PRODUCTION (security) | BE346 |
| `mig_383` My-Campaigns/Creative read founder gates | PRODUCTION (security) | BE350 |
| `mig_384` Discovery-only billing plan config | PRODUCTION (billing config) | BE350 |
| `mig_385` ecommerce_intelligence selftests rights-aware | **TEST-ONLY** (no product/customer function) | BE353 |

Edges (deploy-gated): `commercial-concept-generate`, `commercial-image-generate`, `commercial-video-generate` (founder-only creative), `product-media-verify` (CS.02). All are founder-only / future-scope except `product-media-verify` (CS.02 support) — none is on the subscriber Discovery launch path except as hardening.

**Non-chargeable tests re-affirmed this session (0 provider calls):** supplier 72/72 (BE352); billing 36/36 (BE348); market-intelligence (competitor 6/6, ad 16/16, demand-sellers 12/12, gpd01 ok, spend-control ok, budget-bypass 8/8); stage1 (early-opportunity 20, invariants 8, evidence-identity 10, research-bridge 8, supplier-resolution 21); discovery/media (explorer 10, media-discovery 7, media-auth 5, kalodata-adapter 17); and the two `ecommerce_intelligence` suites now pass under the BE353 `mig_385` correction (validated on live data). FE regression NOT runnable (Lovable only; no credits).

**Exact authorization needed for production deployment:** a **founder-approved controlled backend deploy** that applies `mig_379 → mig_380 → mig_381 → mig_382 → mig_383 → mig_384 → mig_385` in order (**`mig_383` strictly after `mig_382`**, which defines `fn_is_founder_uid`; `mig_385` is test-only with no runtime effect), deploys the four edges, and provisions their edge secrets (the n8n webhook secrets + `PULSE_GEMINI_*` model envs). Rollback per migration is documented in each file (additive gates reverse via `CREATE OR REPLACE`; `mig_384` reverses by deleting the 5 allowance rows + nulling provider; `mig_385` reverses to the prior selftest bodies). **Separately**, the launch-critical GPD.01 display release needs the Task-1 legal/founder decision + the flag flip (flag-only, no deploy). Nothing was deployed.

## Remaining external dependencies + deployment status
1. **GPD.01** — one counsel sign-off (or founder aggregate adoption) + the founder release flip (Task 1 procedure). Flag-only; reversible.
2. **GPD.16/19** — founder-retrieved official CJ product-level URL (`fn_record_supplier_product_url`) + exact-variant designation/confirmation (`fn_record_supplier_identity_confirmation`); no authorized-access path exists from this session.
3. **GPD.07** — external social analysis/display licence (Reddit/TikTok) or a founder-approved Kalodata creator/video-count ingest; current evidence is TENANT_PRIVATE/uncleared/sparse.
4. **Deploy** — founder-approved controlled deploy of `mig_379–385` + the four edges + edge secrets (Task 4 ordering/rollback). Production remains `df1e2f6`.
5. **7 Dec** Lovable credits (FE regression + BE351 FE patches + browser sightings); **9 Dec** CRO/Revenue registration (billing activation).

## Strict controls — all honoured
Continued from BE353; no completed audit repeated; no new-provider integration proposed (all feasible existing-provider work done or documented-blocked). No rights flag changed; no restricted source data released; no URL invented; no matching requirement downgraded; strict identity verification preserved; 0 paid provider calls; no member store/ad enablement; 18-country + tenant isolation preserved; original GOLD 11/22 unchanged; no unaccepted original criterion marked complete; nothing deployed (production `df1e2f6`). Evidence: this report, master-doc Addendum 125, Build Evidence row **BE354**, LIVE MASTER — GOLD unchanged (GPD.16/19 rows carry BE352/354; GPD.01/06/08/10/11/07 unchanged). Next BE id: **BE355**.
