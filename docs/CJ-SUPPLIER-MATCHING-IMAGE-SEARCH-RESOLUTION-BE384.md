# BE384 — CJ supplier matching resolution (image-search endpoint + GPD.16/19 reconciliation)

**Executed:** 2026-12-05 · **Continues** BE352 (CJ GPD.16/19), BE357 (CJ provider response), BE366/367 (supplier engine). **Inspection + rights/eligibility determination + reuse + reconciliation. No new CJ build, no new provider integration, no API expenditure, no account upgrade, no Lovable, no production rights change, no store/fulfilment/advertising, $0.** **GOLD 11/22 unchanged; GPD.16/19 NOT accepted.**

---

## 1. Existing CJ integration + supplier-matching inspected (reuse-first; no duplication)

- **No CJ edge function / live API caller exists.** The edge inventory has Kalodata, DataForSEO, FastMoss (retired), Meta, Bright Data, billing, creative — **no `cj-*` caller**. Per BE352, this session holds no authenticated CJ portal session, the environment network **blocks `cjdropshipping.com`**, no machine is attached, and a CJ call is a paid provider call with no approved budget. CJ operates via **founder-authorized external access → `ingest_cj_*`**, not an automated caller.
- **Supplier-matching architecture (DB, strict):** `fn_cross_supplier_exact_variant_check` → `fn_resolve_cross_supplier_identity` (BE246 engine — resemblance never → EXACT); `fn_supplier_identity_evidence_ledger`; `fn_supplier_sourcing_link_readiness`; `fn_record_supplier_product_url` + `fn_resolve_cj_product_url`; `fn_record_supplier_identity_confirmation`; `fn_product_supplier_state` (4-state reader); `fn_cj_image_display_classification`; the `fn_stage2_cj_*` keyword/text search pipeline (plan/claim/complete/finalize/pagination/budget); `fn_cj_normalize_stock`, `fn_cj_variant_evidence_is_fresh`.
- **Cached CJ catalogue:** **1,317** `commerce_supplier_products` rows (`source='cjdropshipping'`) — reusable with no new acquisition.
- **GOLD:** GPD.16 (supplier identity) and GPD.19 (signed-in journey) both **NOT ACCEPTED** (BE352); GOLD 11/22.

## 2. Image-search endpoint status — ABSENT (never implemented, tested or rejected)

`POST /api2.0/v1/product/queryProductsByImage` (CJ docs §1.12): **not present anywhere** — 0 code references (the only `ByImage` grep hits are unrelated image-audit docs), no CJ edge, and the `fn_stage2_cj_*` pipeline is **keyword/text**-search only. It was **never implemented, never tested, and never previously rejected** — simply absent.

## 3. Account eligibility (CJ Level 3+) — UNVERIFIED (escalate)

`queryProductsByImage` requires a **CJ account at Level 3 or above**. This is an **external account property**: it is **not recorded in our DB**, and it is **not verifiable from this session** (no authenticated CJ session; `cjdropshipping.com` network-blocked; no CJ credential/level stored). **Additionally, no CJ API is callable from this session at all** (no edge, network-blocked, no approved budget). → **Account-eligibility BLOCKER: founder to confirm the CJ account tier (≥3) and whether the endpoint is enabled under existing credentials.** Not assumed either way.

## 4. Image onward-transmission rights — NOT ESTABLISHED (blocker)

`queryProductsByImage` accepts a **publicly-accessible `imageUrl`** of the reference product — i.e. it requires **transmitting a reference image to a third party (CJ)**. Two independent problems:
- **Product Asset Lock conflict.** Our reference images are access-controlled (private storage, signed URLs, PAL). Exposing a **public** URL to hand to CJ conflicts with PAL and the private-storage posture.
- **Rights.** **No image source carries onward-transmission-to-third-party clearance.** Workspace **display** rights are **not** transmission rights (as directed): Kalodata images = research-display-only (+ attribution; raw resale prohibited; reuse not covered); CJ supplier images = `SUPPLIER_PROVIDED_REFERENCE_ONLY` / `RIGHTS_UNVERIFIED`; DataForSEO/Google images = not auto-licensed (fail-closed, 0 cleared); subscriber-uploaded images = the subscriber's own, but still access-controlled and workspace-display-scoped, not cleared for onward transmission to a third-party API.
→ **Rights BLOCKER: a rights-cleared, PAL-compatible reference-image source + an onward-transmission determination are required before any image may be sent to CJ.** Not assumed from display rights.

## 5. Implementation decision (point 5) — NOTHING implemented live

Point 5 is explicitly conditional ("**IF** the endpoint is available **AND** the necessary rights exist"). **All preconditions are unmet:** account eligibility unverified (§3), onward-transmission rights absent + PAL conflict (§4), no approved budget, no callable CJ path from this session, and a live automated image-caller would be a **new CJ build** (restricted). → **No code written, no endpoint added, no call made.** Escalated (§9).

**Design note for when the blockers clear (no code now):** `queryProductsByImage` would be a **candidate-GENERATION** mode feeding the existing `fn_stage2_cj_*` → `fn_resolve_cross_supplier_identity` pipeline. Its output is **candidates only** — `CANDIDATE_REQUIRES_VERIFICATION` until authoritative identity + a designated exact variant pass. It would require a rights-cleared PAL-compatible public reference URL, CJ Level-3+ credentials, and an approved budget, via the founder-authorized access pattern (not an unattended caller).

## 6. Spec + variant verification (point 6) — enforced; visual similarity never establishes a match

The strict engine already enforces that **resemblance never → EXACT**: `fn_cross_supplier_exact_variant_check` / `fn_resolve_cross_supplier_identity` require authoritative same-product identity + a designated exact variant. **Image-search results, if ever enabled, are candidates that MUST pass this engine** — a visual match alone yields `CANDIDATE_REQUIRES_VERIFICATION`, never a bound supplier. Confirmed green: `fn_cross_supplier_identity_selftest` 13/13, `fn_exact_variant_verification_selftest` 11/11.

## 7. Supplier-first discovery pathway (point 7) — reusable now, without the image endpoint

The pathway exists and is reusable over the **1,317 cached CJ records** with **no new acquisition**: `fn_supplier_backed_scan`, `fn_supplier_candidates_from_canonical`, `fn_supplier_candidate_lookup_stored`, `fn_market_supplier_match`, `fn_product_supplier_candidate` (built/validated under BE261 CX.02 / BE265). It discovers products with **known CJ identities** and routes them to the **independent, country-isolated** opportunity evaluators (country isolation preserved). The image endpoint is **not required** for supplier-first discovery; it would only be an additional candidate source feeding this same pathway (candidates-only, §6).

## 8. Preservation (point 8) — all intact (no change made)

No code/flag change → supplier URL validation (`fn_record_supplier_product_url`/`fn_resolve_cj_product_url`), stock verification (`fn_cj_normalize_stock`/`fn_supplier_stock_state`), evidence freshness (`fn_cj_variant_evidence_is_fresh`), tenant isolation, country isolation, and Product Asset Lock are all preserved — corroborated by the green selftests (§10).

## 9. Section 7 Product Feed (Whitelist) (point 9) — DEFER to post-launch

The Product Feed (whitelist) would give **bulk catalogue** access — valuable for **scaling** supplier-first discovery (more known-CJ-identity products). But: (a) it is a **bulk catalogue integration = a new build** (restricted); (b) it is **not needed for the Discovery-only launch** — 1,317 cached CJ records + the existing pathway suffice; (c) it requires **whitelist approval** (external). → **Defer bulk catalogue integration until after launch** (not genuinely necessary now). Recorded as a post-launch enhancement, not actioned.

## 10. Validation (point 10) — five cases covered by existing green tests; no defect

| Case | Covered by | Result |
|---|---|---|
| Genuine product match | `fn_cross_supplier_identity_selftest` (SAME_PRODUCT_IDENTITY bind) + `fn_record_supplier_identity_confirmation_selftest` (VALID_RECORDED_AND_RESOLVER_EXACT) | 13/13, 8/8 |
| Ambiguous candidate | `fn_cross_supplier_identity_selftest` (SIMILAR_ONLY → not bound) + ledger CANDIDATE_REQUIRES_VERIFICATION | 13/13, ledger 6/6 |
| Incorrect variant | `fn_exact_variant_verification_selftest` + cross-supplier exact_sku_strict_gate | 11/11 |
| Unavailable stock | `fn_product_supplier_state_selftest` (stock-dependent states) + `fn_cj_normalize_stock` | 5/5 |
| No match | `fn_cross_supplier_identity_selftest` (DIFFERENT_PRODUCT rejection) + readiness BLOCKED | 13/13, 4/4 |

All green (no regression after BE380/381). **No demonstrated defect → no code change** (not inventing one; matching not weakened).

## 11. GPD.16 / GPD.19 reconciliation (point 11) — both remain NOT ACCEPTED

- **GPD.16** (exact-SKU supplier/stock/variants bound via authoritative identity): **NOT ACCEPTED** — `CANDIDATE_REQUIRES_VERIFICATION` preserved (BE352). The image endpoint **does not satisfy** it: an image match is **not** authoritative identity; candidates still require a shared authoritative identifier + founder-verified CJ URL + designated exact variant. Unchanged by BE384.
- **GPD.19** (signed-in journey incl. verified-supplier-positive leg + browser sighting): **NOT ACCEPTED** — backend + FE unverified-candidate handling verified correct (BE352); browser sighting still pending (no prod creds / no Lovable). Unchanged by BE384.
- **GOLD 11/22 unchanged; no checkbox flipped; no completion claimed.**

## Exact remaining blockers (escalated) & recommended compliant path

**Blockers for CJ image-search (`queryProductsByImage`):**
1. **Account eligibility** — confirm the CJ account is **Level 3+** and the endpoint is enabled under existing credentials (external; founder). *(No CJ API is callable from this session regardless — network-blocked, no edge, no budget.)*
2. **Image onward-transmission rights + PAL** — a rights-cleared, **PAL-compatible** reference-image source and an onward-transmission determination (workspace display rights are insufficient).
3. **Expenditure/execution authority** — `queryProductsByImage` is a paid CJ call; needs an approved budget via the founder-authorized access pattern.

**Recommended compliant path:** (a) founder confirms CJ tier ≥3 + endpoint availability; (b) rights determination on a PAL-compatible reference-image source for onward transmission; (c) on both clearing, the endpoint is added as a **candidate-generation** mode feeding the existing strict pipeline (candidates only, never a match) under an approved budget — **not** an unattended caller. Until then: supplier-first discovery proceeds over the **1,317 cached CJ records** (no image endpoint needed); Section 7 feed deferred to post-launch. GPD.16/19 remain gated on their existing authoritative-evidence + browser-sighting dependencies (BE352), which image search does not remove.

**Restrictions honoured:** no duplicate CJ build; no new provider integration; no API expenditure; no account upgrade; no Lovable; no production rights change; no store/fulfilment/advertising enablement; no individual-sourcing-ticket substitute; country/tenant isolation + PAL preserved; GOLD 11/22. Records: this report + master-doc Addendum 157 + Build Evidence BE384 + GOLD GPD.16/19 annotated in place. Next BE id (if needed): BE385.
