# Frontend Execution List — 7 January 2027

_Strateloq Technologies · founder-only commercial surfaces · Lovable project `12db6c84-161b-4c23-aac4-e19e8cd24ab1`_

**Scope:** wire the frontend to the backend completed in commits `45ec68f → a38eec0` (publication-rights gate, Shopify
synchronization, premium multi-page store generation, Creative video-composition runtime) and the reconciled regression.
**Spec only — no Lovable credits to be spent until the founder approves each item.** Reuse existing components; add
sections/fetches, not redesigns. All surfaces are **founder-only** (gate on `fn_is_founder`), tenant-isolated, and must
preserve: no live checkout/payment, no paid generation without the founder cost-gate, authorized-media-only display.

Backend is live and `authenticated`-granted unless noted. Full backend regression: **15 selftest suites green**
(`fn_backend_regression_suite()` = 12/12, 129 assertions; plus `publish_rights`, `preview_contract`, `public_parity` 10/10).

---

## 1. Publication-rights UX (P0.1) — blocks before any publish

**Backend:** `fn_storefront_publish_context(page_id)` (per-row `content_ready` vs `publication_ready`,
`PUBLISHABLE_COMMERCIAL_ASSET`, `IMAGE_RIGHTS_NOT_AUTHORIZED` blocker); `fn_storefront_publish` / `fn_storefront_transition_state`
return `BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED` when 0 images are `storefront_display`-authorized.

**FE tasks:**
1. On the page/store editor, read `fn_storefront_publish_context` and show two distinct states: **Content ready** (copy/layout
   done) and **Ready to publish** (content + ≥1 merchant-authorized image). Never conflate them.
2. If `publication_ready=false` due to image rights, show a non-blocking banner: "Images need per-image own-store
   authorization before this product can go live." Link to the clearance capture (item 1a).
3. (1a) Per-image clearance capture UI: for each gallery image, let the founder record own-store authorization
   (writes a `commerce_supplier_image_rights` row via a founder-only RPC — **RPC to be added if not present; do not write the
   table directly from the client**). Surface the CJ 22-Nov-2026 rule verbatim: own-store display generally permitted; SaaS
   not auto-licensed; per-image verification required.
4. Acceptance: publishing a page with 0 authorized images shows the block (never a success toast); the dash-cam page
   currently has 0 authorized images (expected).

## 2. Shopify synchronization (P1)

**Backend:** `fn_shopify_build_sync_payload(page_id, connection_id)` (preview the rights-enforced payload),
`fn_shopify_sync_apply(page_id, connection_id, operation, idempotency_key, mock_response)` (operations
`FULL|INVENTORY|PRICE|PUBLISH|UNPUBLISH`), `fn_shopify_sync_status(connection_id)`, `fn_shopify_revoke_connection(connection_id)`.
Reuses existing connection management (`fn_store_connection_*`). **No live OAuth yet** — with no `mock_response` the apply
returns `PENDING_LIVE_CALL` + the prepared contract.

**FE tasks:**
1. Connection panel: list the merchant's Shopify connections + state (reuse connection management). Show "Not connected"
   until the founder completes OAuth (separate, founder-gated — out of scope here).
2. Per-product "Sync to Shopify" action: call `fn_shopify_build_sync_payload` first and show a **preview** (title, price,
   variants, **authorized images only**, `authorized_image_count`). If `authorized_image_count=0`, disable sync and point to §1.
3. On confirm, call `fn_shopify_sync_apply(..., operation:'FULL', idempotency_key: <uuid-v4 per intent>)`. Generate the
   idempotency key client-side once per sync intent and reuse it on retry (so a retry returns `SKIPPED_IDEMPOTENT`, not a
   duplicate). Render `PENDING_LIVE_CALL` as "Prepared — awaiting live Shopify connection"; render `APPLIED` (mock/live) as synced.
4. Status view: `fn_shopify_sync_status` → per-product map (gid, sync_state, authorized_image_count, last_synced_at) + recent
   sync log (operation, status, time). Surface `STALE_REVOKED` after revocation.
5. Inventory/price-only re-sync buttons → `operation:'INVENTORY'|'PRICE'`.
6. Revoke: `fn_shopify_revoke_connection` → confirm dialog; on success show all maps as revoked/stale.
7. Acceptance: dedup (one map per product/connection), idempotent retry, media-rights block, revocation staling — all
   already covered by `fn_shopify_sync_selftest` (11/11); FE must not bypass the payload preview.

## 3. Premium multi-page store (P1)

**Backend:** `fn_public_store_render(slug|id)` (public, anon+authenticated) → premium store model (design system,
navigation, homepage sections, collections, product refs, cart, policies, SEO structured data, responsive contract),
PUBLISHED + authorized-media only, public-safe. `fn_store_set_policies(store_id, policies)` (founder).

**FE tasks:**
1. Store preview/renderer: consume `fn_public_store_render` and render homepage (HERO_EDITORIAL, FEATURED_COLLECTION,
   PRODUCT_GRID, EDITORIAL_TRUST, POLICY_BAND), collection pages, and product links. Honour the `design_system` tokens
   (palette, type scale, spacing, grid, motion) — editorial Still&Form/Restwell/Arcwave quality, not a basic template.
2. Inject `seo.structured_data` (Organization, WebSite, BreadcrumbList, per-collection ItemList) as JSON-LD; apply
   `responsive.breakpoints`; wire the cart contract with the **safe** checkout state (`CHECKOUT_NOT_CONFIGURED` — no payment).
3. Policies editor (shipping/returns/privacy/contact) → `fn_store_set_policies`; re-render to confirm.
4. Empty state: `status:'OK_EMPTY_STORE'` when the merchant has no published+authorized products (expected today).
5. Acceptance: covered by `fn_store_multipage_selftest` (15/15); FE must show only published + authorized products.

## 4. Creative Ad Studio — video composition (P1)

**Backend:** `fn_ad_compositor_runtime_manifest()` (internal conventional compositor `AVAILABLE_NOW`; paid generative-AI
`SEPARATE_OPTIONAL` + founder-gated; asset-rights boundary). `fn_ad_compositor_validate_output(expected, probe)`. The
reusable render worker is `scripts/ad-compositor/compositor.mjs` (ffmpeg + ImageMagick, no paid AI); it executes the
existing `media_video_jobs.render_spec → render_asset_ref` lane.

**FE tasks:**
1. Capability panel: read `fn_ad_compositor_runtime_manifest` and clearly separate **Conventional composition (included,
   no per-creative cost)** from **Generative AI video (optional, paid, founder approval required)**. Never present the paid
   path as default or free.
2. Video brief → render: let the founder assemble a render spec (scenes, captions, branding, format
   vertical/square/landscape) from **owned/licensed/synthetic** assets only (enforce the rights boundary: supplier images are
   storefront-only, never ad-eligible). Submit through the existing video-job pipeline (`fn_media_create_video_job` →
   render lane); show render status + the validated output (via `fn_ad_compositor_validate_output` result).
3. Any generative-AI image→motion step must route through the founder cost-gate (`fn_creative_generation_cost_gate` /
   `fn_video_generation_authorization_state`) and never fire without explicit approval.
4. Acceptance: `fn_ad_compositor_runtime_selftest` (9/9); demonstrated real renders exist (3 formats, test fixtures).

## 5. Cross-cutting guardrails (apply to every surface above)

- Founder-only: hide/disable all store/sync/creative write actions for non-founder sessions (`FORBIDDEN_FOUNDER_ONLY`).
- Authorized-media only: never display or sync an image that the backend did not return as authorized.
- No live checkout/payment; no paid generation without the founder cost-gate; no auto-publish.
- Treat all backend `status` enums as the source of truth; render blocks/pending states honestly (do not show success on a
  block). Preserve the 2,423 PricesAPI credits, CJ closure + ticket `T202612241211272061`, PAL, tenant/country isolation.

---

## Sequencing for 7 Jan 2027

1. §1 publication-rights UX (unblocks everything visible). 2. §3 multi-page store preview (highest demo value). 3. §2
Shopify sync preview + status (no live OAuth). 4. §4 Creative video capability panel + conventional render path. Each item
is an additive section/fetch; estimate per item before spending Lovable credits, and get founder approval per item.

---

## Addendum — 2026-12-30 (Store Creation / Creative programme; no duplication)

Backend-ready or dependency-gated; FE work to reconcile here (estimate + founder approval per item before Lovable spend):

A. **Owned-photo upload → PAL `CUSTOMER_OWNED` ingestion** — founder uploads product photography; recorded via
   `fn_media_register_source_asset` with `rights_state=CUSTOMER_OWNED` + `rights_confirmed=true`; unlocks storefront /
   advertising / ai_input / video. (Unblocks photographic parity with the benchmark packs and the video seed.)
B. **Creative/Store quality-gate verdict surface** — show `fn_creative_commercial_acceptance` result (ACCEPT_PENDING_
   FOUNDER / REVISE / REJECT + failed checks) in the Studio; founder-accept toggle flips launch-safe. (mig_611 ready.)
C. **Product-in-action video review** — list generated clips (IDENTITY_REVIEW_REQUIRED), play, approve/reject per the
   existing `commercial-video-generate` lifecycle. Gated on the §R3 spend authorization.
D. **Reusable-engine storefront preview** — render the `scripts/storefront-engine` output in the builder with the
   design-system + category selectors (MINIMALIST/CONVERSION/TECH × category profile).

These supersede the earlier "§4 Creative video capability panel" line by making it concrete; no other items duplicated.

## Addendum — 2027-01-01 (PIA automated original-imagery surface; complements item A, no duplication)

The PIA engine is now operational: it generates original, identity-exact, benchmark-quality commercial imagery **automatically**
from a product the founder selects in My Searches — **without routine manual uploads**. This is the automated counterpart to
Addendum item A (manual owned-photo upload, which stays as the fallback ingestion path); it does **not** duplicate it.

**Backend (live):** edge `pia-generate` (authenticated, founder session; unauthorized → 401), secure signer `pia-ref-sign`,
`fn_pia_image_creative_direction`, `fn_pia_identity_resolution_status`, `fn_pia_reserve_image_spend`/`_settle_image_spend`,
`fn_pia_register_first_party_reference`; n8n executor + pixel-evaluator + identity-validator. Model `gpt-image-2.6-sunburst`.

**FE tasks (spec only; estimate + founder approval before Lovable spend):**
E. **"Create original imagery" on the My Searches / product drawer** — founder selects a product + deliverable(s)
   (studio / alt-angle / detail / lifestyle / in-action / 2K / 4K storefront hero); the client calls `pia-generate` with the
   founder session. Show the identity-resolution state first: **exact-identity → proceed**; **category-level / no reference →
   block with "needs a founder-accepted canonical reference first"** (never silently generate a generic substitute).
F. **Cost-gate confirm** — show the reserved amount + remaining ceiling from `fn_pia_reserve_image_spend` before dispatch;
   never generate without explicit founder confirmation; honour the $3 pilot ceiling (backend-enforced).
G. **Result review + acceptance** — show each generated asset with its evaluator score + identity verdict; founder
   accept/reject per asset (accept registers it `FIRST_PARTY_OWNED` for Creative Studio / Store reuse — no regeneration).
H. **Consolidated founder acceptance test (one run)** — the single end-to-end demo: pick the boxing machine in My Searches →
   Create original imagery → standalone studio → confirm cost → generate → evaluate → (auto-correct if <90) → accept →
   asset appears in the Creative Studio / Store asset picker. This is the one authenticated run that closes PIA §2.

These add the automated path; item A (manual upload) and items B–D (quality-gate surface, video review, storefront preview)
are unchanged and not duplicated.

## Addendum — 2027-01-02 (autonomous supplier sourcing surface; no duplication)

Backend: `fn_pia_prepare_sourcing_request` (idempotent, dedup vs `cj_sourcing_requests`, evidence-gated, `acceptSimilar=0`,
reject-substitutes, recovers the public TikTok PDP URL), `fn_pia_sourcing_status`, `fn_pia_sourcing_apply_result` (webhook
target), `pia_sourcing_orchestration` table; reuses `cj-execute` (sourcing.create / sourcing.query_list). Live submission is a
budget-gated `cj-execute` call; results are async.

**FE tasks (spec only; founder-only; estimate + approval before build):**
I. **Supplier-search / sourcing status** on the product drawer — show `fn_pia_sourcing_status`: none / PREPARED /
   EVIDENCE_BLOCKED / AWAITING_CJ / RESULT_RECEIVED / VERIFIED / REJECTED, with the request_key + reject reason.
J. **Sourcing request submission** — a founder-only "Find supplier (exact)" action that submits the PREPARED request
   (`acceptSimilar=0`); show the cost/quota note; never auto-accept quotations or place orders.
K. **Sourcing progress + quotation/supplier evidence** — poll status; when CJ returns a candidate, show supplier PID/VID/SKU,
   price, MOQ, shipping + the exact-match verification state (separate gate).
L. **Exact-match + commercial-rights + eligible-generation** — surface the four gates (discovery membership / supplier
   resolution / visual-evidence / commercial rights); enable the five-image "Create imagery" action only when all pass.
These extend the supplier/sourcing surface; nothing above duplicated.

## Addendum — 2027-01-02b (manual Ad Creative Studio enhancement surface; extends item A, no duplication)

Backend (live this date): `fn_pia_register_uploaded_image` (owned/licensed upload → `CUSTOMER_OWNED` = captured evidence;
ownership basis `OWN_PRODUCT`/`SUPPLIER_PERMISSION`/`LICENSED` required; founder-only; cross-tenant rejected),
`fn_pia_register_enhanced_asset` (enhanced/generated output → separately versioned `FIRST_PARTY_OWNED`, synthetic-flagged,
`derived_from` lineage; **refuses** any source that is not owned/licensed — discovery imagery can never be an enhancement
source). `fn_pia_commercial_rights_state` / `fn_pia_visual_evidence_sufficiency` now treat owned/licensed uploads as
captured evidence, so a manually-supplied product is eligible **without** CJ supplier resolution. Reuses the same executor
(`pulse-creative-image`, `gpt-image-2.6-sunburst`), evaluator (`pulse-saas-quality-judge`, ≥90 + no critical identity fail),
signer (`pia-ref-sign`), budget reserve/settle.

**FE tasks (spec only; founder-only beta; estimate + approval before Lovable spend):**
M. **Upload owned product image(s)** in Ad Creative Studio — multi-upload + an explicit ownership/permission confirmation
   (OWN_PRODUCT / SUPPLIER_PERMISSION / LICENSED); calls `fn_pia_register_uploaded_image`. No CJ step required for these.
N. **Use original as-is OR enhance** — background remove/replace, lighting/clarity/resolution uplift; each enhanced output
   registers via `fn_pia_register_enhanced_asset` (original preserved; enhanced = a new version, synthetic-flagged).
O. **Original vs AI-enhanced comparison + select** — side-by-side; founder picks original or an enhanced version per asset.
P. **Generate angles / lifestyle / marketing variations** from the owned image (same five-image package engine) — only when
   visual-evidence sufficiency passes; each output scored + identity-checked before it can be accepted.
Q. **Accepted manual assets feed the same unified asset library** (item G path) → Creative Studio / Store / Shopify / ads,
   with provenance + rights class shown; download restrictions + tenant isolation unchanged.
These extend item A (manual upload) with the enhancement/variation surface; items A, E–L unchanged and not duplicated.

## Addendum — 2027-01-02c (two-tier supplier intelligence + sourcing-reference classification; extends I–L, no duplication)

Backend (live this date): `get_supplier_recommendation` (subscriber-safe, tenant-scoped, READ-ONLY; bundles supplier state +
economics; labels candidate vs exact-verified; never initiates sourcing), `fn_supplier_permission_selftest` (proves the
two-tier split), `fn_pia_sourcing_reference_spec` / `fn_pia_reference_class` / `fn_pia_reference_validation_method` (founder-
only; sourcing reference = from-spec, Strateloq-owned synthetic, distinct from commercial publication). Sourcing functions
(`fn_pia_prepare_sourcing_request`, `fn_pia_sourcing_apply_result`, `fn_pia_supplier_resolution_status`, cj-execute gate)
are all founder-guarded server-side; a non-founder probe returns `founder_only` / `allowed:false` / cross-tenant blocked.

**FE tasks (spec only; estimate + approval before Lovable spend):**
R. **Subscriber supplier recommendation panel** (`get_supplier_recommendation`) on the product drawer — read-only; candidate
   vs **exact-verified** label; landed cost + net profitability where a supplier is resolved; confidence; evidence sources;
   verification timestamp; "Sourcing required" when no exact match — **with no sourcing-initiation control rendered**.
S. **Supplier comparison + confidence indicators** — compare multiple suppliers where available (price/inventory/warehouse/
   delivery/shipping/landed cost); show confidence + "candidate, not confirmed" where unverified.
T. **Exact supplier-match status badge** — exact-verified / candidate / not-yet-verified (never invents a supplier URL).
U. **Founder-only sourcing controls** — sourcing opportunities, prepare/review/approve, submit — **entirely hidden for
   non-founder** (server already enforces; the FE must not render these for subscribers).
V. **Sourcing-reference vs commercial-image classification** (`fn_pia_reference_class`) — show the two distinct eligibilities;
   mark a sourcing reference **synthetic / not a verified photo / not for commercial publication**.
W. **Founder-only sourcing-reference preparation** — reference-spec readiness + missing evidence + confidence + the internal
   validation result against the actual discovered product, shown before any founder-approved CJ use.
These extend the founder sourcing surface (I–L) with the subscriber recommendation tier + reference classification; A, E–Q,
I–L unchanged and not duplicated. Existing frontend spending restrictions stand.

## Addendum — 2027-01-02d (Product Visual Identity Lock + one-click Generate Product Images; extends E–H, no duplication)

Backend (live this date): PVIL (`fn_pia_build_identity_lock` / `fn_pia_get_identity_lock` — versioned, evidence-tagged,
bound to exact product/variant/tenant); generation routing (`fn_pia_select_generation_method` → A product-preserving edit /
B reference-conditioned / C from-facts approximate); analysis-vs-generation rights (`fn_pia_source_processing_rights`);
10-criteria `fn_pia_commercial_acceptance`; `fn_pia_correction_plan`; one-click `fn_pia_oneclick_plan`; autonomous
`fn_pia_spec_acquisition_plan`; `fn_pia_visual_regression_suite` (16/16). All founder-only; subscriber supplier recs stay
read-only; restricted imagery never externally processed/transferred.

**FE tasks (spec only; estimate + approval before Lovable spend):**
X. **"Generate Product Images" one-click action** on the My Searches product drawer — runs the `fn_pia_oneclick_plan`
   flow (resolve → acquire evidence → identity lock → rights → method → budget → generate → evaluate → correct/reject →
   register → return). **No manual prompt or product description required.** Show the 11-step progress.
Y. **Identity-lock status panel** — show the PVIL (colour / geometry / design characteristics) with each characteristic's
   evidence source, verification status (VERIFIED / OBSERVED / UNVERIFIED / UNKNOWN) and confidence; separate observed vs
   unknown; show version + variant binding.
Z. **Generation-method + evidence-blocker display** — which method (A/B/C) was selected and why; and the genuine blocker
   verbatim (e.g. "needs an authorised supplier/owned image for exact commercial — an approximate sourcing reference is
   available meanwhile"). Never show a blocked generation as success.
AA. **Automatic-correction progress** — show which specific facet failed, the localised correction attempt, and the full
   re-validation result (a model response is not proof); show retry/budget bound.
AB. **Accepted-assets presentation + reuse** — the accepted commercial package with per-image evaluator score + identity
   verdict; accepted assets flow to the unified library (Creative Studio / Store / ads). Download restrictions unchanged.
These extend the automated generation surface (E–H) with the identity-lock + one-click + correction UI; A, E–W unchanged
and not duplicated. Existing Lovable spending restrictions stand.
