# BE368 — Launch unit 3.09: server-side DENY of founder-only store/creative/advertising routes

**Executed:** 2026-12-01 · **Resumes the mandatory Strateloq launch sequence** after the BE366/BE367 AliExpress foundation (accepted; on external-dependency hold). **Migration:** `mig_395` (prod versions `20261201160000`/`160500`/`161000`). **Scope:** surgical; reuse the canonical `fn_is_founder()` gate (BE346); no provider spend; no Lovable credits; no edge/FE deploy. **GOLD 11/22 unchanged.** Conditional 18 Dec 2026 launch target preserved.

---

## Why this unit
Launch unit **3.09 "Deny customer Store / Add Product / Campaign APIs and UI"** was the highest-priority launch-critical engineering unit **completable now without external provider permissions** (its blocker was explicitly *"server-side deny for every store/creative/ad route unverified"*). For a Product Discovery-only **paid** launch, a subscriber must be denied every founder-only store/creative/advertising/spend route server-side. The other open launch units are externally blocked (GPD.01 legal/upstream, GPD.06/08/10/11 paid evidence + GPD.01, billing E2E needs Stripe live keys + founder browser, FE needs Lovable credits).

## Defect found (closed)
The store-creation, campaign, storefront and creative-**generation** entry points were already founder-gated (BE346/BE350). But a set of founder-only **mutating** routes trusted a **caller-supplied** `p_actor`/`p_tenant` instead of `auth.uid()`/founder and were `EXECUTE`-granted to `authenticated` (one to `anon`). A non-founder subscriber (or anon) could therefore invoke founder-only creative/advertising/spend capabilities directly via a PostgREST RPC. These are SECURITY DEFINER (bypass RLS), so the function body was the only guard — and there was none.

## Fix (BUILT AND TESTED)
Reused the canonical `fn_is_founder()` (TRUE for an active `founder_principal` and for service_role/internal contexts; FALSE for subscribers and anon). Added `IF NOT public.fn_is_founder() THEN <forbidden> END IF;` as the first statement of each founder-only mutator — denying subscribers/anon while preserving both the founder's direct calls and the founder's service_role edge path. **10 routes gated:**
- **Creative assets:** `fn_register_concept_asset` (+ `REVOKE EXECUTE … FROM anon` — it was anon-executable), `fn_register_generated_commercial_asset`.
- **Advertising spend:** `fn_create_spend_authority`, `fn_approve_spend_authority`, `fn_pause_all_advertising`.
- **Ad studio:** `fn_ad_studio_build_brief`, `fn_ad_studio_add_offer`, `fn_ad_studio_approve_angle`, `fn_ad_studio_edit_angle`, `fn_ad_studio_generate_angles`.

**Intentionally NOT gated (verified Discovery-pipeline callers — gating would break Product Discovery for subscribers):** `fn_ingest_meta_ads` (caller `fn_research_ingest_source` — GPD.09 competitor advertiser evidence) and `fn_persist_reference_image` (callers `fn_dataforseo_merchant_ingest_candidates` / `fn_kalodata_ingest_candidates` / `fn_persist_kalodata_product_detail` — discovery reference-image persistence). Verifying callers before gating avoided a self-inflicted Discovery outage.

## Verification (all green; no rows written; no spend)
- **`fn_founder_only_access_matrix_selftest` all_pass (10/10):** under a simulated non-founder subscriber every gated route returns/raises `forbidden_founder_only`; under a simulated founder (`7c8ddf9d…`) the gate passes into normal logic (downstream validation fails with no write); Product Discovery (`fn_product_supplier_state` on the subscriber's own product) stays **OPEN**.
- **Regression unaffected:** `fn_creative_studio_founder_only_selftest` 8/8, `fn_ad_creative_identity_selftest` 8/8, `fn_ad_production_engine_selftest` 10/10, `fn_ad_render_selftest` 10/10, `fn_ad_static_creative_selftest` 10/10, `fn_ad_studio_lineage_selftest` 16/16, `fn_creative_production_selftest` 6/6 (the founder/service-role internal flows that call the now-gated functions still pass, because the gate is TRUE for them).

## Launch-unit 3.09 status (honest)
**Server-side DENY half: BUILT AND TESTED.** The other half of 3.09 — "Real subscriber UI hidden" — was prepared in BE351 (FE nav hide + Create-Ad hide + founder route-guards) and is **not deployed** (needs a Lovable build + founder authorization); a **live signed-in negative-role browser sighting** also remains. So 3.09 stays **not DONE** in the launch tracker (BUILD STATE PARTIAL), with its server-side-deny blocker now cleared. GOLD 11/22 unchanged; no GPD gate touched.

## Production vs undeployed
- **Applied to production DB (`mig_395`):** 10 founder-only mutators gated + `anon` revoke on `fn_register_concept_asset` + the matrix selftest. CJ/Discovery unaffected; the founder's own routes preserved.
- **Undeployed / external:** FE subscriber-UI-hiding (BE351 prepared); live signed-in browser sighting; billing/Stripe E2E (separate, external).

## Records / next
Records: this report + master-doc Addendum 140 + Build Evidence row BE368 + launch-tracker 3.09 annotation. **Next outstanding launch-critical units (all currently gated on external dependencies):** production billing/subscription deploy + Stripe live keys + founder browser checkout (units 4.07/4.13), GPD.01 legal/upstream rights (unit 4.01), paid market-evidence units (GPD.06/08/10/11), FE subscriber-UI-hide deploy (Lovable credits). 18 Dec 2026 target preserved.
