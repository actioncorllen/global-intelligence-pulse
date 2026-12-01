# BE370 — Consolidated Commercial Launch Frontend Completion

**Executed:** 2026-12-01 · **Accepts** BE369 (billing/subscription/entitlement engineering; commit `2a8b5a1`, `mig_396`, Addendum 141, Build Evidence row 380 — all preserved; units 4.07/4.13 remain open). **Scope:** inspection + consolidation + implementation-ready patch preparation; **no Lovable credit spent**, no plan activation, no price selected, no live Stripe product, no financial transaction, public checkout stays closed, pilot restrictions preserved. **GOLD 11/22 unchanged.** Conditional 18 Dec 2026 target preserved. Lovable project `12db6c84-161b-4c23-aac4-e19e8cd24ab1` (published).

---

## Headline

**Almost every mandatory customer-launch frontend surface is already built and deployed.** A full read-only inspection of the published Lovable FE confirmed the Product Discovery, product-detail, evidence, supplier, profitability/opportunity, country-isolation, Saved/Compare/Monitor, founding-member, source-rights and billing surfaces are all **DEPLOYED**. The **only** outstanding mandatory customer-launch FE work is a single coordinated **founder-only restriction** package:

1. **BE351 Patches 1–8** (founder-only nav hide + route guards + `ProductCommerceActions` founder early-return) — still undeployed; all anchors re-verified intact on 01 Dec 2026.
2. **BE370 Patch 9 (new):** a founder self-gate for `CreativeStudioPanel`, which is mounted **unconditionally** in the subscriber-reachable explorer drawer (`product-explorer.tsx:1209`) and is **not** covered by any BE351 patch — it currently renders the full Creative Studio UI to any subscriber whenever a market is selected.

The authoritative **server-side** gates (BE346 `mig_382`, BE350 `mig_383`, BE368 `mig_395`) are deployed and block every store/creative/campaign/spend action for subscribers already, so this package is **presentation defence-in-depth**, not a security fix — but it is a mandatory *customer-facing* launch requirement (a subscriber must not see founder-only surfaces).

---

## §2/§3 — Classification of all mandatory customer-launch coverage

| Coverage area | State | Where (deployed) / what's outstanding |
|---|---|---|
| Subscriber navigation restrictions (hide My Store / My Campaigns) | **Implemented — not deployed** | BE351 Patches 1–2 (`app-sidebar.tsx:127-137`, `mobile-nav.tsx:124-134`); `useIsFounder` already imported in both; `myCampaignsItem` renders unconditionally today |
| Founder-only route guards (`/workspace/creative`, `/my-campaigns`, `/store`) | **Exact source patch prepared** | BE351 Patch 4 (new `FounderGuard`) + Patches 5–7; `FounderGuard` does not yet exist; routes currently wrapped only in `OnboardingGuard` |
| Remove customer Store / Add Product / Campaign actions | **Implemented — not deployed** | BE351 Patch 3 (`product-commerce-actions.tsx` founder early-return; anchors intact) |
| Remove customer Creative Studio action | **Exact source patch prepared (NEW — BE370)** | `CreativeStudioPanel` (`creative-studio-panel.tsx`) mounted unconditionally at `product-explorer.tsx:1209`; no founder self-gate (only `if (!market) return null;`) → **BE370 Patch 9** |
| Product Discovery + product details | **Already implemented & deployed** | `ProductExplorer`/`ExplorerDrawer` (`product-explorer.tsx`) on `/workspace`, `/workspace/recommendations`, `/workspace/my-products` |
| Country-specific evidence + market isolation | **Already implemented & deployed** | `ProductCountryExplorerView` at `/workspace/product-markets/$productId` (`showNextSteps={false}`) |
| Evidence provenance / confidence / freshness | **Already implemented & deployed** | `explorer-evidence-section.tsx` (freshness/asOf/first-observed/stale, provenance, confidence, UNKNOWN labels) |
| Supplier verification + unknown-supplier handling | **Already implemented & deployed** | `supplier-state-contract.ts` (4 states), `supplier-status-badge.tsx`, `supplier-candidate-section.tsx` |
| Canonical profitability + opportunity classification (BE364/BE365) | **Already implemented & deployed** | `profitability-panel.tsx` (`RecommendedClass`: HIGH_POTENTIAL/WATCH/SATURATED/UNECONOMIC/INSUFFICIENT_EVIDENCE) in the drawer aside panel |
| Saved Products / Compare / Monitor | **Already implemented & deployed** | `my-products-view.tsx`, `workspace_.product-markets.$productId.tsx`, `saved-products-monitor.tsx` (reached via hub card + notifications + in-drawer "Compare countries") |
| Subscription plans / checkout / billing states | **Already implemented & deployed** (BE369) | `/workspace/plans` → `SubscriptionPlansView`; buttons enable only when `billing-availability.checkout_open===true`; coming-soon during pilot; `stripe-handoff.tsx` validates Stripe URLs |
| Approved founding-member access | **Already implemented & deployed** | `onboarding.tsx`/`OnboardingFlow`/`OnboardingGuard`/`useWorkspaceAccess`; founding banner + `paid-coming-soon` |
| Mobile usability | **Covered by the above (375px) + new tests** | nav + drawer are responsive; the package adds a mobile nav-hide assertion |
| Source-rights / commercial-release restrictions | **Already implemented & deployed** | `commercial-readiness-badge-contract.ts` (Commercially authorised / Reference only / Rights unknown), image-rights gating `product-explorer.tsx:1085-1093`, rights rows in `supplier-candidate-section.tsx` |
| Multi-supplier cross-source comparison (AliExpress) | **Specification only — EXCLUDED (external dependency)** | Does not exist in `src`; `docs/BE367-FE-MULTI-SUPPLIER-COMPARISON-PATCH.md`; excluded from the mandatory package per directive |
| Saved/Compare **sidebar** discoverability | **Optional (not a launch blocker)** | routes reachable today via hub card/notifications/in-drawer; a sidebar entry is a UX enhancement, offered optionally below |

**No orphaned mandatory customer component was found undeployed** other than the founder-only restriction items above. Creative Studio *functionality* itself is **deferred founder-only / post-launch** — the launch requirement is only to hide it from subscribers.

---

## §4 — One consolidated, implementation-ready Lovable assignment

Apply as **one coordinated build**. Order: BE351 Patches 1–8 (verbatim; anchors re-verified intact 01 Dec 2026) → BE370 Patch 9 (new) → (optional) Patch 10 → tests → verify. **No billing FE change. No credit spent in preparation.** Conflict resolution: there are **no superseded/conflicting patches** — BE351 Patch 3 gates `ProductCommerceActions` (commerce trio + import) and BE370 Patch 9 gates the *separate* `CreativeStudioPanel`; they are complementary component-internal founder gates, consistent with BE351's pattern. The BE367 §4 AliExpress comparison patch is **excluded** (external dependency), not superseded.

### Patches 1–8 — BE351, verbatim (source: `docs/BE351-FRONTEND-PATCHES.md`)
- **1–2 Nav hide** (`app-sidebar.tsx`, `mobile-nav.tsx`): gate `myStoreItem`/`myCampaignsItem` on `isFounder` (already imported in both files). **Build evidence:** BE351 (Addendum 122). **Backend contract:** `useIsFounder` → founder-only `list-issuable-applications` edge (fails closed). **Anchors:** `.flatMap((item) => item.view === "opportunities" ? [...] : [item])` — intact at `app-sidebar.tsx:127-137`, `mobile-nav.tsx:124-134`.
- **3 `product-commerce-actions.tsx`** founder early-return (hide Create Ad / Create Free Store / Add to My Store / import). **Anchors intact:** import `commercialAssetLabel` (l.55), `useQuery({queryKey:["product-identity-resolution",...]})` (l.131-135), `React.useEffect(() => { void refresh(); }, [refresh])` (l.187-189). **Backend contract:** founder edge + server action list (`DISCOVERY_VISIBLE_ACTION_KEYS`) + BE346/350/368 server gates.
- **4 new `founder-guard.tsx`** — server-authoritative founder route guard (fails closed; reuses `FOUNDER_STATUS_QUERY_KEY` + `listIssuableApplications`).
- **5–7 route guards** wrapping `workspace_.creative.tsx` (l.68), `workspace_.my-campaigns.tsx` (l.28), `workspace_.store.tsx` (l.31) in `<FounderGuard>` inside the existing `<OnboardingGuard>`. **Anchors intact** (each imports `OnboardingGuard` and uses `component: function GuardedXPage()`).
- **8 tests**: `founder-guard.test.tsx` (founder/subscriber/anon matrix) + nav/commerce access-matrix assertions.

### Patch 9 — NEW (BE370): founder-gate `CreativeStudioPanel`
**File:** `src/components/creative-studio/creative-studio-panel.tsx`. **Build evidence:** BE370 (this doc); Creative Studio is founder-only (BE341–BE346). **Backend contract:** same founder edge as `useIsFounder`; the creative edges + `fn_ad_studio_*`/`fn_register_*` mutators are already founder-gated server-side (BE346 `mig_382`, BE368 `mig_395`). **Rationale:** `CreativeStudioPanel` renders its full UI (category/mode tabs, studio summary, capability table, concept brief) to any subscriber in the explorer drawer; only `if (!market) return null;` guards it today.

**9a — add import** (with the other `@/` imports at the top of the file):
```tsx
import { useIsFounder } from "@/hooks/use-founder-status";
```

**9b — add the hook** (unconditionally, before any early return — React hook rules):

OLD
```tsx
export function CreativeStudioPanel({ productId, market }: { productId: string; market: string | null }) {
  const q = useQuery({
```
NEW
```tsx
export function CreativeStudioPanel({ productId, market }: { productId: string; market: string | null }) {
  // BE370: the Creative Studio is founder-only. Hook called unconditionally (React rules);
  // the early return below sits after every hook. Server gates (BE346/368) remain authoritative.
  const isFounder = useIsFounder();
  const q = useQuery({
```

**9c — add the founder early-return** (immediately after the existing market guard; both are after all hooks):

OLD
```tsx
  if (!market) return null;
```
NEW
```tsx
  if (!market) return null;
  // BE370: a non-founder subscriber reaching the product drawer must not see the Creative Studio.
  if (!isFounder) return null;
```

**Acceptance criteria:** a non-founder subscriber opening any product in the explorer drawer sees **no** Create Ad / Create Free Store / Add to My Store / Import Product Image (Patch 3) and **no** Creative Studio section (Patch 9); a founder sees both unchanged; Product Discovery, evidence, profitability, supplier, Compare/Save/Monitor are unaffected for both.

**Patch 9 test** — new `src/components/creative-studio/creative-studio-panel.test.tsx`: mock `useIsFounder`; with `false` and a non-null market assert the panel renders nothing (no studio summary / capability table); with `true` and a market assert it renders; with a null market assert it renders nothing regardless (existing behaviour preserved).

### Patch 10 — OPTIONAL (not a launch blocker): Saved / Compare sidebar discoverability
Add a "Saved products" nav item (→ `/workspace/my-products`) to `app-sidebar.tsx`/`mobile-nav.tsx` for all members (Saved/Compare are subscriber features, not founder-only). **Only if the founder wants it in this build**; the routes are already reachable without it. No backend change.

### Regression tests to run in the single build
Creative-Studio / nav / commerce suites + the new `founder-guard.test.tsx` + `creative-studio-panel.test.tsx` + the billing suites (`subscription-plans-view*`, `billing-credits-view`) as a no-regression check + full suite + typecheck + build. Then the §7 signed-in sighting.

### Expected scope / credit requirement (§6)
**One coordinated Lovable build**, ~9 patches across **8 files** (`app-sidebar.tsx`, `mobile-nav.tsx`, `product-commerce-actions.tsx`, new `founder-guard.tsx`, 3 route files, `creative-studio-panel.tsx`) + **2 test files**, plus optional Patch 10 (2 files). This is a single medium build iteration, deliberately consolidated to avoid fragmented builds. Exact Lovable credit cost is a runtime value shown at build time; **no credits are spent in this preparation** and none should be spent until the founder authorises the build.

---

## §5 — Commercial-pricing configuration correction (PREPARED — NOT APPLIED)

**Finding:** `plan_feature_allowance` has no store/campaign/advertising allowances at all (those are founder-only routes, gated server-side + by the FE package above — nothing to trim there). The canonical Discovery-only reference plan `ecommerce_monthly` grants `{problem_journeys, research_actions, tracked_products}` and **zero** `product_images`/`video_metadata`. The `strateloq_starter/growth/pro` plans diverge by granting **`product_images`** (30/100/250) — *image generation/import = Creative Studio (founder-only)* — and `video_metadata` (10/40/120).

**Prepared change** (do **not** apply without founder approval; it defines what a paid plan offers and belongs with pricing/activation; nothing here activates a plan, sets a price, creates a Stripe product, or opens checkout):
```sql
-- Align the strateloq_* research plans to the Discovery-only reference (ecommerce_monthly):
-- product_images = Creative Studio image generation/import (founder-only) must not be sold to a research subscriber.
UPDATE public.plan_feature_allowance
   SET monthly_limit = 0, updated_at = now()
 WHERE feature = 'product_images'
   AND plan_code IN ('strateloq_starter','strateloq_growth','strateloq_pro');
```
**Founder decision (not auto-included):** whether `video_metadata` (video-evidence requests) is in scope for the Discovery-only research plans. The reference plan sets it to 0; the `strateloq_*` plans grant it. If video evidence is **not** part of the commercial offer, also zero it (same statement, `feature='video_metadata'`). *(Note: the Plans page only surfaces "live" features via `fn_feature_usage_status`, so an obsolete allowance is latent, not shown — but it should still be corrected before any plan is activated.)*

---

## §7 — Signed-in browser acceptance matrix (final verification plan)

Run after the single build deploys (founder-authorised). Verify **both** the visible interface **and** authoritative backend enforcement; never relax a server gate or rights control to make a UI test pass. Desktop **and** mobile (375px) for every role.

| Role | Nav (My Store/My Campaigns) | `/workspace/creative`·`/my-campaigns`·`/store` | Explorer drawer commerce+creative (ProductCommerceActions + CreativeStudioPanel) | Discovery / details / evidence / supplier / profitability | Compare / Saved / Monitor | `/workspace/plans` | Backend enforcement (must hold regardless of UI) |
|---|---|---|---|---|---|---|---|
| **Founder** | visible | render | both render | full | full | manage | `fn_is_founder()`=TRUE; all routes allowed |
| **Approved founding member** (COMP active) | hidden | redirect → `/workspace` | hidden | full | full | status shown; coming-soon until `checkout_open` | entitlement ACTIVE/COMP; founder-only matrix 10/10 DENY |
| **Active paid subscriber** (PROVIDER active) | hidden | redirect | hidden | full | full | active status + manage via portal | paid-access OPEN; founder-only DENY |
| **Expired / unpaid member** | hidden | redirect | hidden | blocked by entitlement (upgrade prompt) | blocked | coming-soon / renew | `fn_entitlement_active`=false → Discovery blocked |
| **Unapproved applicant** | n/a (no workspace) | redirect → `/auth`/onboarding | n/a | no access | no access | n/a | `fn_founding_access_control` 12/12; no self-provision |
| **Unauthenticated visitor** | n/a | redirect → `/auth` | n/a | no access | no access | redirect → `/auth` | `auth.uid()` null → all blocked; checkout `unauthenticated` |

Backend enforcement is already proven by the deployed selftests (`fn_founder_only_access_matrix_selftest` 10/10, `fn_paid_access_selftest` 17/17, `fn_founding_access_control_selftest` 12/12, `fn_billing_checkout_gate_selftest` 6/6) and is independent of this FE build — the matrix confirms the UI now *also* reflects it.

---

## §8 — Consolidated founder decisions + external dependencies

1. **Authorise one Lovable build** to apply the §4 package (BE351 Patches 1–8 + BE370 Patch 9, + optional Patch 10) and run the regression + signed-in matrix. This is the single remaining mandatory customer-launch FE deploy; it closes the **FE half of launch unit 3.09**.
2. **Commercial-pricing config (§5):** approve zeroing `product_images` on `strateloq_starter/growth/pro`; decide `video_metadata` scope. *(Prepared SQL above; apply at plan pricing/activation.)*
3. **Carried from BE369 (units 4.07/4.13):** choose + price a launch plan, create the live Stripe product/price, set the plan `active` + `checkout_open`, allowlist the pilot (or lift pilot), legal/tax signoff (4.09/4.10), authorise the first live charge + run the BE369 §6 E2E.
4. **External dependency (excluded):** AliExpress multi-supplier comparison FE remains spec-only, deferred until AliExpress activation (BE366/367 hold).

**Nothing in this package can be self-resolved by engineering** beyond the prepared patches/config: each remaining item is a founder authorisation (credits, pricing, activation, charge) or an external dependency.

---

## Records / next

Records: this report (consolidated implementation-ready package) + master-doc Addendum 142 + launch-tracker 3.09 annotation (FE package now complete + includes the new CreativeStudioPanel gap; **not** marked DONE — still undeployed) + Build Evidence row BE370. No DB change applied (the §5 SQL is prepared-not-applied; no migration recorded). No Lovable credit spent; no plan activated/priced; no Stripe product; no financial transaction; public checkout stays closed; pilot preserved. Units 3.09 / 4.07 / 4.13 remain NOT DONE. GOLD 11/22 unchanged; 18 Dec 2026 target preserved. Next BE id: BE371.
