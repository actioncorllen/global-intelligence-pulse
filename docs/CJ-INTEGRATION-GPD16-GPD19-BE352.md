# BE352 — Complete CJdropshipping integration: GPD.16 + GPD.19 (acceptance report)

**Executed:** 2026-11-28 · **Authority:** founder "Complete CJdropshipping Integration — close GPD.16 and GPD.19 using the EXISTING CJ integration; do not rebuild/replace/duplicate; reuse fn_supplier_identity_evidence_ledger / fn_record_supplier_product_url / fn_product_supplier_candidate / the strict identity engine / the direct supplier-link readiness gate / PAL + provider-rights; investigate CJ 2610010255571606100 ↔ candidate 9128d818; retrieve the official CJ page via AUTHORIZED access (never manufacture a URL / never let a search result prove identity); bind exact product+variant only after the strict engine accepts; if authoritative evidence is unavailable, preserve CANDIDATE_REQUIRES_VERIFICATION and report the exact external dependency, do not weaken matching; complete the GPD.19 journey; preserve rights/isolation/security; mark accepted only when the original criteria are genuinely met; no replacement tracker; deliver actual code changes, test results and a concise acceptance report; no audit-only closeout." **NOTHING deployed (production remains `df1e2f6` = BE336); 0 paid provider calls; no CJ freight call; no fabricated/constructed URL; no member store/ad enablement; 18-country + tenant isolation preserved; CJ images reference-only; GOLD 11/22 unchanged; matching rules NOT weakened.**

**This was live execution, not an audit: the existing engines were run end-to-end against the real directed pair, a binding was attempted (the engine refused on authoritative-identity grounds), 72/72 supplier backend selftests were run, tenant/country isolation was probed live, and the frontend's unverified-candidate handling was verified. No implementation defect was demonstrated, so no code change was warranted — and inventing one would have weakened the strict matching the founder forbade changing. GPD.16 binding is genuinely blocked on external authoritative evidence; GPD.19 unverified-candidate handling is verified correct end-to-end, with the signed-in browser sighting honestly pending.**

---

## 1. Existing implementation inspected + reused (no rebuild)
Confirmed in the live DB and repo and reused unchanged:
- **Strict identity engine:** `fn_cross_supplier_exact_variant_check` → `fn_resolve_cross_supplier_identity` (BE246 contract; resemblance never → EXACT).
- **Evidence ledger:** `fn_supplier_identity_evidence_ledger` (BE265, `mig_339`).
- **Direct supplier-link readiness gate:** `fn_supplier_sourcing_link_readiness` (`mig_341`).
- **Official-URL recorder + resolver:** `fn_record_supplier_product_url` (`mig_351`) + `fn_resolve_cj_product_url` (`mig_353`); authoritative-confirmation binder `fn_record_supplier_identity_confirmation` (`mig_354`).
- **Candidate + customer state readers:** `fn_product_supplier_candidate`, `fn_product_supplier_state` (`mig_356/359/360`).
- **CJ image rights + PAL:** `fn_cj_image_display_classification` (`mig_347-350`), `commerce_supplier_image_rights`, `catalogue_source_rights`.
- **Catalogue:** `commerce_supplier_products` (CJ rows), `commerce_concrete_supplier_resolution`, `commerce_cross_supplier_identity`.

## 2. GPD.16 — the directed pair, resolved through the strict engine (live)
**Opportunity `9128d818-b7b5-45df-bbd6-ee740d3d08f8`** (tenant `7c8ddf9d…`, market **IE**): "2026 Upgraded Galaxy Star Projector Night Light… 360° rotating nebula, Planetarium Projector" — a **Google-Shopping/Amazon.ie** listing, `identity_basis=platform_id`, `google_product_id`, **no GTIN**, €47.49, product_url null.
**CJ supplier `2610010255571606100`** (`commerce_supplier_products` `37dd09e5…`, source `cjdropshipping`): "USB Star Projector Night Light With Interchangeable Film Discs…", sku `CJJT3213323`, generic `supplier_id=9999`, **supplier_cost null, product_url null**, 15 variants.

**Engine verdicts (read-only, run live 2026-11-28):**
- `fn_supplier_identity_evidence_ledger` → **`CANDIDATE_REQUIRES_VERIFICATION`**; `engine_verdict.exact=false` ("no_authoritative_product_identity"); missing: **AUTHORITATIVE_PRODUCT_IDENTITY** (no shared GTIN / authoritative supplier ref / CJ-native namespace) and **DESIGNATED_EXACT_VARIANT** (product is multi-variant: 15). `next_acquisition_requirement`: a same-product authoritative identifier present on BOTH sides (shared GTIN/UPC/EAN or manufacturer+model/MPN cross-reference) — "Title/image resemblance is insufficient."
- `fn_resolve_cross_supplier_identity` (persist=false) → `bound=false`, tier **UNVERIFIED**, confidence **NONE**, `variant_verified=false`, `product_form_match=false`, `corresponding_variant_count=0` (all 15 CJ variants classified `OTHER_OR_AMBIGUOUS`, none corresponding to the concept). CJ images carried as `SUPPLIER_PROVIDED_REFERENCE_ONLY` (not advertising-cleared).
- `fn_supplier_sourcing_link_readiness` → `direct_sourcing_action=**BLOCKED**` (`exact_identity_unverified`, `supplier_link_missing`), `authorised_origin=false`.
- `fn_resolve_cj_product_url` → `UNRESOLVED` ("record a founder-verified CJ portal URL via fn_record_supplier_product_url; never invent/construct").

**Authorized retrieval attempted / not possible from this session:** there is no CJ API/edge in the repo, this cloud session holds no authenticated CJ portal session, the environment network blocks `cjdropshipping.com`, no machine is attached, and a CJ product-detail call is a provider call with no approved budget — so the official CJ product page could not be retrieved here, and (per directive) **no URL was manufactured from the product id and no search result was treated as proof of identity.**

**Hard external limiter (recorded precisely):** even an authorized CJ detail fetch cannot produce a *shared* authoritative identifier, because the **opportunity side is a name-only Google-Shopping/Amazon.ie listing with no GTIN**. Binding GPD.16 for this pair requires BOTH: (a) an authoritative same-product identifier on the opportunity side (a GTIN/MPN from the Amazon/Google listing, or a founder-recorded manufacturer+model), AND (b) a founder-verified official CJ product-level URL + a designated exact variant. The mechanism to finish is READY and TESTED: once a founder records the verified URL (`fn_record_supplier_product_url`) and the authoritative supplier reference + variant (`fn_record_supplier_identity_confirmation`), the resolver returns EXACT (proven by that function's `VALID_RECORDED_AND_RESOLVER_EXACT` selftest).

**GPD.16 outcome:** **NOT ACCEPTED** — `CANDIDATE_REQUIRES_VERIFICATION` preserved, matching not weakened; external dependency recorded exactly (above).

## 3. GPD.19 — journey + unverified-candidate handling (backend + frontend verified)
Customer reader `fn_product_supplier_state(7c8ddf9d…, 9128d818…, IE)` → state **`SUPPLIER_NOT_YET_VERIFIED`**, `view_supplier_allowed=**false**`, `supplier_url=null`, `plausible_match=false`, note "Verified supplier is OPTIONAL for discovery/research/save/compare/monitor; 'View Supplier' requires an authoritative exact-product (+variant) match AND a working official supplier URL; a supplier URL is never manufactured", `discovery_access=UNAFFECTED`. The internal `market_supplier_match_class` heuristic is **not** leaked to the customer surface.

**Frontend (live Lovable source, read-only):** `src/lib/business-discovery/supplier-state-contract.ts` decodes `view_supplier_allowed === true` strictly (so no "View Supplier" link for an unverified candidate); `supplier-status-badge.tsx` renders the `SUPPLIER_NOT_YET_VERIFIED` state; `supplier-status-badge.test.tsx` already asserts `viewSupplierUrl(... view_supplier_allowed:false ) === null`. Correct handling of unverified candidates confirmed.

**Journey chain** (Discovery → Product Card → Supplier Research → Verified Supplier Link → Save → Saved → Monitoring): each step's backend contract preserves the unverified state — Discovery/Research/Save/Compare/Monitoring remain available (supplier is OPTIONAL), while the **Verified Supplier Link step is correctly withheld** (`view_supplier_allowed=false`). Save/Monitor continuity is the accepted GPD.18 mechanism (change-detection + ACL), unchanged.

**GPD.19 outcome:** backend + frontend unverified-candidate handling **VERIFIED CORRECT**; the signed-in **browser** journey (desktop/mobile/return navigation) was **NOT performed** here (no production tenant credentials, no Lovable credits), so **no founder browser acceptance is claimed** — browser sighting PENDING. **NOT ACCEPTED** (original criterion needs the verified-supplier-positive journey + a real signed-in browser sighting).

## 4. Rights, security, isolation (verified)
- **CJ images:** `SUPPLIER_PROVIDED_REFERENCE_ONLY` / `RIGHTS_UNVERIFIED`; `fn_cj_image_rights_selftest` 8/8 (research_display only; advertising_reuse=false, customer_download=false). No unlicensed CJ image/video displayed.
- **No member store/ad enablement** touched; the directive's founder-only commerce surfaces are unchanged (BE346/BE350).
- **Tenant isolation (live):** `fn_product_supplier_state` with a different tenant → `PRODUCT_NOT_FOUND` (no leak); selftests show `CROSS_TENANT_REJECTED` on the ledger + readiness gates.
- **Country isolation:** market-scoped reads; `stage1_supplier_resolution` check `13_country_isolation` passes; the directed product is IE-scoped.
- **No paid provider calls; no CJ freight call** (freight endpoints untouched). 0 provider calls across all selftests.

## 5. Test results (live, 2026-11-28) — 72/72 supplier backend selftests, 0 provider calls
| Suite | Result |
|---|---|
| `fn_supplier_identity_evidence_ledger_selftest` | 6/6 (incl. CANDIDATE_REQUIRES_VERIFICATION, MIRRORS_BE246_ENGINE, CROSS_TENANT_REJECTED) |
| `fn_supplier_sourcing_link_readiness_selftest` | 4/4 (BLOCKED_NO_IDENTITY_NO_LINK, CROSS_TENANT_REJECTED) |
| `fn_cross_supplier_identity_selftest` | 13/13 (positive SAME_PRODUCT_IDENTITY bind + DIFFERENT_PRODUCT/SIMILAR_ONLY rejections + exact_sku_strict_gate) |
| `fn_record_supplier_product_url_selftest` | 7/7 (URL never fabricated; INVALID_ORIGIN/NOT_PRODUCT_LEVEL rejected; VALID_URL_RECORDED) |
| `fn_product_supplier_state_selftest` | 5/5 (A_VERIFIED, B_POTENTIAL, C_UNKNOWN, D_NOT_YET_VERIFIED) |
| `fn_record_supplier_identity_confirmation_selftest` | 8/8 (VALID_RECORDED_AND_RESOLVER_EXACT — the real bind path) |
| `fn_cj_image_rights_selftest` | 8/8 (research-display only; no advertising/download; NO_SYNTHETIC_PERSISTED) |
| `fn_stage1_supplier_resolution_selftest` | 21/21 (incl. country isolation; provider_calls=0) |
| Live isolation probe on the real product | cross-tenant → PRODUCT_NOT_FOUND; market-scoped |
| Live engine verdict on the directed pair | CANDIDATE_REQUIRES_VERIFICATION / UNVERIFIED / BLOCKED / URL UNRESOLVED |

## 6. Code changes
**None warranted.** The reused CJ integration (identity engine, ledger, readiness gate, URL recorder/resolver, confirmation binder, state readers, image-rights classifier) is complete and correct, and the strict matching must not be weakened. There was no demonstrated implementation defect to fix — the engine's refusal to bind the directed pair is the *correct* behaviour on the available evidence. No production migration, no edge, no FE change. (Had a defect been demonstrated, it would have been fixed within authority and retested; none was.)

## 7. Acceptance + tracker
- **GPD.16: NOT ACCEPTED** (original criterion = exact-SKU supplier/stock/variants bound via authoritative identity). CANDIDATE_REQUIRES_VERIFICATION preserved. External dependency: founder-retrieved official CJ product-level URL (`fn_record_supplier_product_url`) + an authoritative same-product reference/variant (`fn_record_supplier_identity_confirmation`), **and** an authoritative identifier on the name-only Google-Shopping opportunity side.
- **GPD.19: NOT ACCEPTED** (original criterion = full journey incl. a verified-supplier-positive leg + signed-in browser acceptance). Backend + FE unverified-candidate handling verified correct; browser sighting PENDING (no prod creds/credits).
- **GOLD unchanged at 11/22.** The existing "LIVE MASTER — GOLD" tab rows GPD.16 (row 17) and GPD.19 (row 20) are updated in place (EVIDENCE + UPDATED columns) with this BE352 re-verification — no replacement tracker, no duplicate row, no checkbox flipped.

## Strict controls — all honoured
Existing CJ integration reused, not rebuilt/replaced/duplicated; strict identity engine run live (not audited); binding attempted and correctly refused; CANDIDATE_REQUIRES_VERIFICATION preserved; matching not weakened; no URL manufactured; no search result treated as identity proof; 0 paid provider calls; no CJ freight call; CJ images reference-only (no unlicensed display); no member store/ad enablement; 18-country + tenant isolation preserved; nothing deployed (production remains `df1e2f6`); GOLD 11/22 unchanged; accepted only when genuinely met (neither met → neither accepted). Evidence: this report, master-doc Addendum 123, Build Evidence row **BE352**, GOLD tab rows 17/20 updated. Next BE id: **BE353**.
