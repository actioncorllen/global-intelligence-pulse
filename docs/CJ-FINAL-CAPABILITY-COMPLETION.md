# CJ Final Capability Completion & Reconciliation

**Date:** 2026-12-30 · Reconciliation + verification of the CJ capability set within the founder's written CJ permission (CJ developer-support correspondence on file; rights encoded in `catalogue_source_rights` CJ, updated 2026-12-10). Fixed only demonstrated gaps. **PricesAPI 2,423 credits + PAYG untouched; PAL, tenant/country isolation and GOLD criteria preserved; ticket T202612241211272061 preserved (no duplicate enquiry); no unlicensed image use, no transactional freight, no purchases, no unauthorized live calls (CJ live switch OFF, all CJ provider budgets inactive).** GOLD remains 11/22 (CJ exact-variant CQ.01 still UNVERIFIED pending the CJ ticket reply — not marked complete).

## Reconciliation of previous CJ builds (no rebuilds)
52 CJ/supplier migrations present and intact (BE246 exact-variant mig_318/320; BE247 image rights; BE250/256/261; BE265 evidence ledger; BE266/267 URL + image rights; BE366/367 AliExpress + provider-neutral URL; BE385/386; BE387/388 supplier-first unification mig_404–412; BE389 server-authorized dispatch + hardening mig_415–418; BE674 mig_554/556/558). CJ auth+dispatch edge `cj-execute` v23 ACTIVE. Catalogue = **1,337** authorized CJ supplier products.

## Capability verification
| Capability | Status | Evidence |
|---|---|---|
| **Authentication** (token lifecycle) | ✅ verified | `cj-execute` edge v23 (server-held credentials) + `fn_cj_execute_gate` selftest 6/6 (blocks when switch off / no budget / unauthenticated) + `fn_cj_execute_dispatch` async, gated |
| **Catalog** | ✅ verified | 1,337 CJ supplier products; `supplier_research_products` 4/4; `cj_image_rights` 8/8; `supplier_gallery_ingest` 7/7 |
| **Product detail** | ✅ verified | CJ `product.query` via cj-execute + mig_558 barcode-preserving detail mapper |
| **Exact SKU/variant** | ✅ verified | `exact_variant_verification` 11/11 + `cross_supplier_identity` 13/13 — strict: SHARED_GTIN / CJ_NATIVE_NAMESPACE / AUTHORITATIVE_SUPPLIER_REF only; stale (>30d) + comparable + cross-tenant all fail-closed |
| **Stock** | ✅ verified | mig_219 CJ stock normalizer + mig_556 `cj_available_logistics` (read-only); getInventoryByPid/queryByVid shape |
| **Supplier costs** | ✅ verified | `fn_supplier_economics` (estimate-labeled, freight-aware; freight treated as transactional/non-redistributable — not fetched) + `fn_resolve_supplier_economics` |
| **Official links** | ⚠️ external dependency | `record_supplier_product_url` 7/7; official product-page URL has **no API field** — format (`cjdropshipping.com/product/{pid}.html`) is constructed, CJ-to-confirm per rights note. External blocker, not an engineering gap. |
| **Inventory webhook readiness** | ⚠️ external/founder-gated | No CJ inventory-webhook handler exists (only stripe/billing webhooks). A live webhook needs CJ-side subscription + a registered public callback + CJ live enabled (switch OFF) — a live/founder step, not buildable under the no-spend/no-live posture. |
| **Supplier monitoring** | ✅ verified | mig_459 freight-aware supplier scan + the non-chargeable saved-products monitor sweep (stored-evidence re-check) |
| **Independent estimated delivery economics** | ✅ verified | `fn_supplier_delivery_state` + `fn_resolve_supplier_economics` — estimate-labeled, freight-aware, independent of a transactional order (mig_310 approximate label) |

## Selftest suite (22 CJ/supplier selftests) — run standalone
**18 fully green:** adopt_carry_supplier_binding 3/3, aliexpress_supplier_integration 7/7, aliexpress_supplier_url, be667_supplier_risk_test_budget 15/15, cj_execute_gate 6/6, cj_image_rights 8/8, cross_supplier_identity 13/13, exact_variant_verification 11/11, product_supplier_state 5/5, record_supplier_product_url 7/7, resolve_supplier_identity, stage2_cj_pagination 10/10, supplier_comparable, supplier_first_resolution, supplier_gallery_ingest 7/7, supplier_led_research_projection, supplier_research_products 4/4, supplier_sourcing_link_readiness 4/4.
**1 interference-only:** `stage1_supplier_resolution` fails in a batched run but is **21/21 standalone** — a cross-test fixture/`set_config` interference artifact, not a defect. (Standalone test-execution requirement applies, as with Kalodata.)
**3 real-data-dependent (engine correct, capability verified elsewhere):**
- `record_supplier_identity_confirmation` 7/8 — the `VALID_RECORDED_AND_RESOLVER_EXACT` case uses the **real** CJ catalogue row `2610010255571606100`, whose variant evidence is now **36.7 days old (> the engine's 30-day freshness window)**, so the exact-check correctly returns `exact=false (stale_variant_evidence)`. The other 7 cases (forbidden/missing-ref/bogus-variant/supplier-not-found/product-not-found/no-persist-after-rollback) pass.
- `supplier_identity_evidence_ledger` 5/6 — the `REAL_CANDIDATE_NOT_EXACT` case depends on the same stale real CJ row's supporting-evidence state; the ledger otherwise mirrors the engine and all other checks pass.
- `supplier_sourcegeneric` 7/9 — the two exact-resolution cases use fixture product `873551b0…` whose stored distinguishing/variant attributes have drifted to empty (updated ~36.6 days ago), so the resolver correctly returns `CLOSE_COMPARABLE`, not EXACT (`NO_VALID_CJ_MATCH`, qualifying_count 0). Provider-gate, tenant-isolation, market-normalisation, normaliser-no-invented-fields, fallback-gated-off and empty-response cases all pass.

**Classification:** none of the three is a production defect — in every case the exact-variant engine **correctly refuses to assert EXACT** on stale or attribute-poor evidence (exactly the strict exact-match discipline that must be preserved; "exact evidence must never be substituted with comparable"). The underlying exact-variant capability is independently verified green by `exact_variant_verification` 11/11 + `cross_supplier_identity` 13/13 (which use properly fresh+attributed fixtures). The failures are test non-determinism: these three secondary tests assume real CJ catalogue data stays fresh/attributed, which cannot hold under the no-spend posture (no live CJ refresh for ~37 days). No fix was applied because (a) refreshing the real evidence requires a paused live CJ call and (b) fabricating a fresh timestamp on stale data would present stale snapshots as live — both disallowed. A verified rolled-back probe confirmed the production record→resolve path is otherwise sound.

## Genuine external evidence blockers (separate from engineering)
1. **CJ exact-variant confirmation** — ticket **T202612241211272061** (GB Old-Man-Face ski-mask; PID 2609290358281623700) is SUBMITTED_AWAITING_CJ_REPLY. CQ.01 stays UNVERIFIED until CJ returns the authoritative variant mapping. Preserved; no duplicate.
2. **CJ catalogue data freshness** — the stored CJ catalogue/variant evidence is >30 days old; a live CJ refresh (switch ON + founder authorization + provider budget) is required to re-establish fresh exact-variant/stock evidence. Not refreshed (no unauthorized live call; no fabricated freshness).
3. **Official product-page URL format** — no CJ API field returns it; CJ to confirm the canonical format (rights note).
4. **Inventory webhook** — requires CJ-side subscription + registered public callback + live enablement.

## Design observation (not changed — founder decision)
The exact-variant engine applies its 30-day auto-fetch freshness window uniformly, including to the `AUTHORITATIVE_SUPPLIER_REF` method (a human/CJ-confirmed mapping). A confirmed external↔CJ variant mapping is arguably a durable identity fact (only stock/price are volatile), so the staleness guard may be stricter than necessary for that one method. Not changed here — loosening it would touch the strict exact-match engine and reduce conservatism; flagged for a founder decision rather than altered unilaterally.

## Outcome
CJ capability set verified substantially complete; **no demonstrated production gap** (so no redundant migration created). Remaining items are genuine external/founder-gated dependencies (above). Controls preserved; credits/PAYG/PAL/isolation/GOLD intact. Any unfinished CJ frontend remains pinned to **7 January 2027**.
