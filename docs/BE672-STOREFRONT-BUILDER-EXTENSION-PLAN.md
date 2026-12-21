# BE672 — AI Website / Storefront Builder: Extension Plan (zero-expenditure preparation)

**Date:** 2026-12-21 · **Status:** PREPARATION ONLY — no Lovable dispatch, no paid provider calls, all **13 Lovable credits preserved**. Presented for founder authorization.
**Strategy:** Finish → Extend → Connect → Commercially Validate. **Extend what exists; do not rebuild or replace the architecture.**
**Inspected (all non-chargeable):** live Supabase (`nxaunmyihhjixxxljcqt`) tables + functions + edge functions; the Lovable project (`12db6c84…`) source + roadmap + plans; backend repo docs + 353 migrations (repo recon).

---

## 0. Scope & terminology (do not conflate three different things)
- **This plan = the storefront / AI-website builder** — the **Universal Conversion Template System + Pulse storefront runtime (Phase 8)**: the engine that turns an approved product decision into a published, conversion-focused product/store page per market.
- **NOT the public marketing landing** (BE671 "Option B", live `www.strateloq.com`, Lovable commit `092659e`; Option C rollback `9c09cb4`). That is closed.
- **NOT "Product-in-Action" (PIA.01–11)** — PIA is a **pinned, founder-only commercial-CREATIVE** quality standard (premium product imagery/video), governed by the LOCKED Creative Studio quality standard. PIA relates to the storefront **only as an asset source** (the premium media that populates storefront sections), not as a page-builder requirement. Requirement #3 ("reconcile premium storefront design requirements with pinned Product-in-Action requirements") is reconciled in §4 below.

## 1. Architecture reality (load-bearing)
- The storefront builder is **two codebases**: (a) **backend contracts + runtime** in this repo (Supabase migrations + the `storefront` edge function); (b) **visual system + in-workspace builder UI** in the **separate Lovable project**.
- **Division of labour is explicit and binding** (`docs/PULSE-ECOM-P8-UNIVERSAL-CONVERSION-TEMPLATES-001.md:134-160`): **Lovable produces the visual design system** (spacing, typography, motion, premium ecommerce appearance per section/family); **the Pulse renderer (backend `supabase/functions/storefront/index.ts`) implements it. Lovable is NOT the runtime renderer.** This determines where credits go: the *design language* is a Lovable deliverable; the *public rendering* is backend (zero Lovable credits).

## 2. What is BUILT / OPERATIONAL — REUSE, do not rebuild
Backend runtime is built, hardened and regression-proven (**65/65 selftests**; store-page ~96%):
- **Reference registries** (mig_224): `conversion_template_families` (8 locked families), `conversion_section_types` (22 sections), `conversion_hero_variants` (7 heroes); RLS-on, authenticated-read.
- **Selection + gate** (mig_225): `fn_storefront_test_eligibility` (fail-closed hard TEST gate, reason codes), `fn_select_conversion_template` (deterministic, evidence-gated, label BEST_FIT — never "PROVEN_BEST"). Selection inputs already include **product, category, market, audience, buyer_pain, buyer_intent, traffic_source, offer, price/economics, evidence availability**.
- **Generation + assembly** (mig_226/232): `fn_generate_storefront_runtime` (gate→select→copy→assets→persist locked contract), `fn_resolve_storefront_assets` (asset safety incl. PRODUCT_VIDEO).
- **Lifecycle / destination / handoff** (mig_227): `fn_storefront_transition_state` (DRAFT→IN_REVIEW→APPROVED→PUBLISHED→ARCHIVED), `fn_storefront_set_destination` (PULSE_STORE vs EXISTING_STORE), `fn_storefront_ad_addressable`, `fn_storefront_change_country` (re-resolves Product×Country, never a currency-only conversion).
- **Publish + serve** (mig_230/237): `fn_storefront_publish`, `fn_public_storefront_render(slug)` (allowlist-only, PUBLISHED-only, secret-stripped), `fn_storefront_publish_context` (tenant-scoped page_id + readiness for the Lovable UI). Public edge function `storefront` (live), `verify_jwt=false`, CORS, noindex, **checkout CTA hard-disabled**.
- **Merchant theming** (mig_234): `fn_resolve_merchant_theme` — customer sees the merchant brand; Strateloq brand customer-facing only when Strateloq is the merchant; never fabricates a palette. "Why this page?" explainability.
- **Builder draft / edit**: `commerce_product_pages.builder_draft` (jsonb) + `builder_draft_updated_at` **exist** (server-persisted); `fn_edit_pulse_store_page` recomputes economics on price edit and **blocks editing PUBLISHED**; `fn_store_builder_payload` feeds the 6-step builder.
- **Publish image guard** (mig_264): blocks publishing a product-linked page with no AVAILABLE canonical image.
- **Frontend (Lovable), preview-verified:** 6-step Product Page Builder, `StorefrontRenderer`, My Store manager, hosted-store UI, `src/lib/storefront/*` wired to `fn_storefront_publish`/`fn_storefront_publish_context`, add-to-store flows (`fn_hosted_store_get`), Gemini image action. The full roadmap of storefront items is `[x]` **"preview only / without publishing."**
- **Preservation constraints already enforced:** Product Asset Lock (identity validation; rejects `reference_only`/marketplace assets), product identity (no silent HIGH-CONFIDENCE upgrade), authorized imagery (`rights_state ∈ SUPPLIER_PROVIDED/LICENSED/OWNED`), editable content, localized pricing/FX, founder-only writers (mig_300/301/382/395), tenant isolation (cross-tenant → DENIED_CROSS_TENANT).

## 3. What is PARTIAL
- **Premium visual rendering** — the current public renderer is deliberately **plain/neutral** (`supabase/functions/storefront/index.ts`); the premium per-family/per-section visual system is not implemented. *(This is the headline gap — §5.)*
- **Builder-draft FE wiring** — the backend column + `fn_edit_pulse_store_page` exist, but the Lovable builder has no direct caller for `fn_create_pulse_store_draft`/`fn_edit_pulse_store_page` (it routes via the `storefront` edge/payload path). Needs a one-pass confirmation that merchant edits persist server-side → republish, not device-only.
- **Real end-to-end** — "Real Ecommerce E2E ~68%": every roadmap item is preview-verified; **live authenticated publish has never been exercised** (blocked pending an authenticated test-tenant + eligible storefront record).
- **Creative Studio** — generation/gates built (founder-only); composition layer (§12), caption compositor (§13), real-asset motion path, automated aesthetic gates, performance-feedback loop are MISSING; video-provider entitlement blocked.

## 4. Reconciliation — premium storefront design requirements ↔ Product-in-Action (PIA) pins
- The **premium storefront design requirements** are fully specified in the P8 contract: the 22-section registry, 8 template families (incl. **PREMIUM_LUXURY**: lifestyle hero, gallery, specs, understated CTA), the mandatory **mobile-first acceptance** contract (responsive hero/media, sticky CTA, no horizontal overflow, focus/contrast/labels), and evidence-safety (sections **hide/degrade**, never fabricate). The taxonomy + selection + assembly are **built**; the **premium visual expression** is the gap.
- **PIA.01–11** is the **creative-quality benchmark for the media** (premium Product-in-Action imagery/original AI imagery/video) that populates storefront sections (HERO, PRODUCT_GALLERY, PRODUCT_VIDEO, VISUAL_DEMO, LIFESTYLE). It enters storefronts as `GENERATED_CREATIVE` assets (`origin_kind=GENERATED`) via the same `fn_resolve_storefront_assets` safety rules, under the LOCKED Creative Studio quality standard and Product Asset Lock.
- **Reconciliation:** a premium storefront needs premium *layout* (storefront design system — this plan) **and** premium *media* (PIA — a separate, founder-only, policy-gated creative track). They meet at the asset contract. **This plan does not start PIA** (it is pinned/founder-only and media-generation is provider/spend-gated); it ensures the storefront renderer and asset slots are ready to display PIA-grade media when PIA is separately authorized.

## 5. Genuine GAPS (net-new — extend, don't rebuild)
1. **Premium per-family/per-section visual rendering** *(headline)* — Lovable premium design system for the 22 sections + 8 families, implemented in the Pulse renderer (and the Shopify adapter). Taxonomy/selection/assembly already exist; only the visuals are missing.
2. **Multi-page "website" model** — today it is a single product/store **page**; no navigation/catalog/multi-page site. A true "website" (home + catalog + product + policies) is net-new modelling.
3. **Demographic/audience-specific visual variants** — `audience` is already a *selection* input; audience-specific *visual variants* are not rendered.
4. **Merchant contact details** on the page — no merchant-contact field in the contract (not modelled). Net-new (small).
5. **Shopify section adapter** (EXISTING_STORE) — only the Pulse-store path is exercised.
6. **Performance-learning template dimensions** — extend `campaign_performance_snapshots` + Phase 15 with template_family/version/section_composition/hero/cta (contracted, not wired).
7. **Checkout provider** — always fail-closed `CHECKOUT_NOT_CONFIGURED` (no provider). **Policy-gated: no live billing authorized.**
8. **Order management** — **no orders/order_items/checkout_session/payment tables anywhere**. Genuine net-new; also policy-gated (follows checkout).

## 6. Connections (requirement #6) — status
| Connection | Status | Mechanism |
|---|---|---|
| Product discovery → builder | **BUILT** | `opportunity_decision_id` / `product_opportunity_decisions` → `fn_generate_storefront_runtime` (WATCH decisions refused) |
| Supplier intelligence → builder | **BUILT** | `supplier_asset_refs` + supplier gates feed the TEST gate |
| Creative Studio → builder | **PARTIAL** | assets enter as `GENERATED_CREATIVE` via `fn_resolve_storefront_assets`; composition layer missing |
| Checkout | **POLICY-GATED / off** | fail-closed; no provider; no live billing authorized |
| Order management | **MISSING** | no tables; net-new; follows checkout |
| Campaigns / Ad Studio | **BUILT (handoff; activation off)** | `fn_storefront_ad_addressable` + `fn_ad_studio_handoff`; spend $0 |
| Commercial performance tracking | **SCAFFOLDED** | Phase 14/15 snapshots + learning exist; template-dimension wiring + live Pixel pairing pending |

## 7. Proposed implementation sequence (Finish → Extend → Connect → Commercially Validate)
Each unit: **Reuse** (what it builds on) · **Work** · **Acceptance** · **Est. expenditure** (Lovable credits are *best-effort ranges, not platform-enforceable ceilings* — a Lovable message bills atomically and cannot be stopped mid-build).

### FINISH (prove + complete what exists)
- **F1 — Live authenticated end-to-end verification + first real publish.** Reuse: the entire built runtime. Work (backend/ops, **0 Lovable credits**): stand up an authenticated isolated test-tenant with an eligible storefront record; run generate → review → edit → publish → `fn_public_storefront_render(slug)`; confirm the public page serves, checkout stays disabled, assets are rights-safe, tenant isolation holds. Acceptance: one real page published to a `/store/{slug}` and served; 65/65 selftests still green; founder visual sighting. **Est: 0 credits.** *(Highest value, lowest cost — recommended first.)*
- **F2 — Builder-draft persistence confirmation.** Reuse: `builder_draft` column + `fn_edit_pulse_store_page`. Work: confirm/complete FE wiring so merchant edits persist server-side and republish (not device-only). Acceptance: edit → reload (new device) → edit persists → republish updates public page. **Est: backend 0; small Lovable 1–3 if FE wiring is needed.**
- **F3 — Merchant contact details (gap #4).** Work (backend additive field + builder control + conditional render): add contact email / optional phone / support text to the contract; render only when supplied; never invent. Acceptance: contact renders when set, absent when not; claim-safe. **Est: backend 0; Lovable 1–2.**
- **F4 — Premium visual design system — FIRST SLICE (gap #1, headline).** Reuse: 22-section registry + families. Work: Lovable premium design system for the **shared section components** covering the most common dropshipping families first (PROBLEM_SOLUTION, VISUAL_DEMO, PREMIUM_LUXURY) — premium hero, gallery, editorial story, feature grid, specs, trust, FAQ, sticky CTA, final CTA; mobile-first mandatory; then the **backend Pulse renderer implements it** (`storefront/index.ts`, 0 Lovable credits). Acceptance: the mobile-first contract (§12) passes; evidence-safe hide/degrade preserved; a published page renders premium at 390/834/1280; no fabricated elements. **Est: Lovable ~8–14 for the shared premium system (one atomic build is the main cost); backend renderer 0. The full 8-family premium system exceeds 13 credits — see §8.**

### EXTEND (new capability on the proven base)
- **E1 — Demographic/audience visual variants (gap #3).** Reuse: `audience` selection input + variant field on sections. Work: audience-conditioned section variants/content emphasis (backend variant selection + Lovable variant visuals). Acceptance: same product+country, different audience → materially different, evidence-safe presentation. **Est: backend small; Lovable ~3–6.**
- **E2 — Multi-page "website" model (gap #2).** Reuse: page runtime + store project slug/public_route. Work: model a multi-page site (home/catalog/product/policies) + nav; backend assembly + Lovable site chrome. Acceptance: a hosted store serves a navigable multi-page site; single-page path unchanged. **Est: backend moderate; Lovable ~6–12 (phased).**
- **E3 — Shopify section adapter (gap #5).** Work (backend): map canonical sections → Shopify theme sections/metafields via the merchant connection (`secret_ref`, scopes). Acceptance: an EXISTING_STORE page writes to a connected test store; Pulse never forces Pulse-hosting. **Est: backend only; provider = merchant's own Shopify (no Strateloq spend).**

### CONNECT (policy-gated — founder decision required before any of these)
- **C1 — Checkout provider (gap #7)** and **C2 — Order management (gap #8)**: **BLOCKED by the no-live-billing policy.** Net-new order/payment tables + a checkout provider connection. **Do not start without explicit founder authorization to activate live billing.** **Est: significant backend + provider fees; deferred.**
- **C3 — Creative Studio composition → premium storefront media (PIA bridge):** complete Creative Studio §12/§13 so PIA-grade media flows into storefront asset slots. **Founder-only + media-generation is provider/spend-gated.** Deferred to a separate PIA authorization.

### COMMERCIALLY VALIDATE
- **V1 — Performance-learning template dimensions (gap #6).** Work (backend): add template_family/version/section_composition/hero/cta to `campaign_performance_snapshots` + Phase 15 learning. Acceptance: snapshots carry template dimensions; learning stays BEST_FIT (never PROVEN) until real evidence; tenant-isolated. **Est: backend only, 0 Lovable; real learning needs live Pixel pairing (Phase 13, provider/permission-gated).**

## 8. Expenditure summary (honest)
- **Zero Lovable credits:** F1 (live E2E + publish), the backend Pulse-renderer implementation of F4, E3 (Shopify adapter), V1 (performance dimensions), most of F3. This is a large share of the value and is **entirely within the current budget**.
- **Lovable credits (the premium visual system):** the biggest consumer. A realistic first slice (F4 shared premium system for 3 core families) is **~8–14 credits in one atomic build** — which **may not fit inside the 13 remaining and carries genuine overrun/out-of-credits risk**. The **full 8-family premium system + multi-page website (E2) exceeds 13 credits** and would need either a credit top-up or phased delivery across several authorizations.
- **Policy-gated / provider cost (not authorized):** C1/C2 (checkout + orders, live billing), C3 + any PIA media generation, live performance ingestion.
- **No purchase, no provider calls, no live billing** are proposed here. Everything above awaits explicit founder authorization per item.

## 9. Recommendation
Do the **zero-credit, highest-value work first**: **F1 (live authenticated end-to-end verification + first real publish)**. It proves the ~96%/68%-built system actually works live, de-risks everything downstream, costs **0 Lovable credits and $0 providers**, and preserves all 13 credits. Then decide the premium-visual slice (F4) with eyes open on its atomic cost — ideally scoped to **one flagship family first**, or after a deliberate top-up, rather than attempting the full system inside 13 credits.

## 11. F1 — Live authenticated end-to-end verification + first controlled publish (2026-12-21) — PASS
**Authorization:** founder-approved; **0 Lovable credits, $0 providers, no new subscriptions** (confirmed — only `execute_sql`/edge reads + Playwright screenshots; no Lovable or provider calls). Isolated test tenant = the founder principal (the storefront/retail model is founder-owned and publish is founder-only + owner-matched); the page was clearly marked a TEST DEMONSTRATION with an authorized Strateloq-owned placeholder image, and **fully withdrawn** afterwards.

**Baseline (live):** 65/65 self-tests PASS before and after (runtime 38, publish 9, publish-lifecycle 10, branding 8) — no regression.

**End-to-end walk (live DB, founder account):**
1. **Generate** `fn_generate_storefront_runtime` (persist) → `product_page_id d8220975…`, `store_project_id db5be0ca…`, `generation_state=GENERATED`, `ad_match_ref` present. Inputs carried product + **country (US)** + **demographic/audience** (`audience` selection input accepted).
2. **Identity + Product Asset Lock:** `fn_resolve_storefront_assets` → `ASSETS_AVAILABLE`, `usable_count=1`, rights `OWNED`, `origin_kind=SOURCE_SUPPLIER`, `rejected_count=0`, `no_fabricated_replacement=true`. (Self-test separately proves rejection of UNKNOWN-rights, sourcing-reference and marketplace assets.)
3. **Template selection:** deterministic `FEATURE_TECHNOLOGY` v1 (`BEST_FIT`), evidence-gated.
4. **Copy/pricing/currency/imagery/theming/claims:** price 49.00 USD; primary image embedded (rights-safe); merchant-theme resolver (branding self-test 8/8); claim-safe (no reviews/ratings/testimonials, no fabricated discount/urgency).
5. **Lifecycle:** DRAFT→IN_REVIEW→APPROVED→**PUBLISHED** all `ok`; slug `pd82209751012`; URL `https://nxaunmyihhjixxxljcqt.supabase.co/functions/v1/storefront/pd82209751012`.
6. **Edit/save/reopen:** `fn_edit_pulse_store_page` (edits nested under `page_model`) persisted a content edit + price change to 59.00 with **economics honestly recomputed to UNKNOWN** (no landed-cost basis on the synthetic test product — not fabricated); confirmed on reopen.
7. **Unpublish → render NOT_FOUND**, `review_state` preserved at APPROVED (**rollback/version persistence intact**); **republish → render OK** (same slug). (First combined checks showed false `OK`/`remaining=1` from single-statement MVCC snapshots; re-checked in fresh transactions → correct.)
8. **Founder-only + tenant isolation:** non-founder principal → `FORBIDDEN_FOUNDER_ONLY` (publish + transition); wrong-owner actor → `DENIED_CROSS_TENANT`.
9. **Controlled-publish safeguards:** `X-Robots-Tag: noindex,nofollow` + `<meta robots noindex>`; checkout hard-disabled (`CHECKOUT_NOT_CONFIGURED`, disabled "Checkout coming soon"); no orders/payments/PII; no directory/enumeration; service-role used only server-side.
10. **Complete withdrawal:** deleted page + store project + test asset → 0 rows, render `NOT_FOUND`; pre-existing data untouched.

**Genuine defect / gap found (not a safe code fix):** the public endpoint serves the HTML as **`Content-Type: text/plain`** (with `nosniff`), so a browser shows source, not a rendered page — the well-known Supabase Edge Functions policy that downgrades `text/html` on the `*.supabase.co/functions` domain. The `?format=json` contract serves `application/json` correctly (CORS-enabled), confirming the relay only downgrades HTML; the function's deployed source already contains the attempted fix. **Resolution is architectural** (serve via a custom domain, or render the JSON contract from the frontend) — i.e. Strateloq's own native publishing domain, consistent with the strategic requirement — **not a safe edit to a working endpoint and beyond F1's $0 authorization.** Logged as the top gap for the next package. (Faithful desktop/mobile screenshots were produced by rendering the endpoint's exact HTML bytes with the correct content type.)

**Minor notes:** `fn_edit_pulse_store_page` returns `ok` with `edited_fields:[]` for edits not nested under `page_model` (no-op but reports ok — mild FE footgun); its published-edit guard checks the legacy `status` column rather than `publication_state` (aligned in normal flow). `source_currency` from the generate context did not persist (null). None are correctness defects in the engine.

**Reusable-confirmed (don't rebuild):** generation, selection, assembly, publish lifecycle, unpublish/republish/rollback, merchant theming, asset/claim safety + Product Asset Lock, localized pricing + honest economics recompute, founder-only + tenant isolation, public JSON contract. **Expenditure: 0 Lovable credits, $0 providers.**

## 10. Non-goals / guardrails (restated)
No rebuild, no replacement architecture. No Lovable dispatch and no paid provider calls until authorized. No live billing / checkout / order activation without explicit founder authorization. Preserve Product Asset Lock, product identity, authorized-imagery rights, editable content, localized pricing, merchant contact (when added), founder-only access, tenant isolation, evidence safety (hide/degrade, never fabricate). GOLD 11/22 unchanged (storefront P8 is not itself a GOLD unit). All 13 Lovable credits preserved.
