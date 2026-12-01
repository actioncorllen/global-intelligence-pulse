# BE369 — Production Subscription, Billing & Entitlement Readiness

**Executed:** 2026-12-01 · **Resumes** the mandatory Strateloq launch sequence after BE368 (launch unit 3.09 server-side deny; mig_395). **Targets launch units 4.07 + 4.13.** **Migration:** `mig_396` (prod version `20261201170000`). **Scope:** verification + one non-chargeable test + records; no new Stripe products/prices invented; no live financial transaction; no pilot charge; no production pricing change; no provider enquiry resent; no unrelated integration. **GOLD 11/22 unchanged.** Conditional 18 Dec 2026 launch target preserved.

---

## Headline finding (honest)

**The production subscription / billing / entitlement engine is COMPLETE, DEPLOYED, and VERIFIED. The remaining gaps are FOUNDER DECISIONS + live financial authorisation + one UI-polish frontend deploy — not missing engineering.**

A no-duplication inspection (per directive §2) confirmed billing is **already fully deployed on production** (`nxaunmyihhjixxxljcqt`): tables `billing_plan`, `billing_event`, `account_entitlement`, `billing_pilot_allowlist`, `billing_pilot_state`, `billing_profile`, `plan_feature_allowance`, `psp_webhook_event`; functions `fn_billing_apply_event`, `fn_billing_create_checkout_intent`, `fn_billing_list_plans`, `fn_billing_portal_intent`, `fn_billing_reconcile_candidates`, `fn_entitlement_active/_status`, `fn_grant_founding_member_*`, `fn_submit/review_founding_application`, `fn_psp_*`; edges `billing-checkout` (v10), `billing-webhook` (v9), `billing-portal` (v6), `billing-availability`, `billing-gate-selftest`, `billing-admin-setup`, `stripe-webhook`, `stripe-card-setup`, `stripe-wallet-topup`. Prior Stripe work (BE349/350/351 + the BE29 billing-frontend recovery) is intact; no part was rebuilt.

**Current production config (read-only, verified; unchanged by BE369):**
- `billing_plan`: 4 rows, **all `active=false`** — `ecommerce_monthly` (€0, no price, not pilot-only), `strateloq_starter` (€29, pilot-only, no price ref), `strateloq_growth` (€59, pilot-only, test `price_1UbTtvLJ39O6Uk8CrCkCbPRI` + live `price_1UbVC0PpGrdXlAmDDL3doMLV`), `strateloq_pro` (€119, pilot-only, no price ref).
- `billing_pilot_state.pilot_active = true` (public checkout intentionally closed); 1 allowlisted pilot user.
- `account_entitlement`: 4 COMP, **0 paid**. `plan_feature_allowance` fully configured for all 4 plans.

Because every plan is `active=false` and the pilot is closed, **every checkout attempt currently fails closed** — a live read-only probe (founder context) returned `unknown_or_inactive_plan` for both the Discovery plan and the Growth plan, and `fn_billing_list_plans()` returned `[]`. This is correct, intended fail-closed behaviour, not a defect.

---

## §2 — No-duplication inspection (what already exists; not repeated)

| Area | Already built (verified) | Re-run? |
|---|---|---|
| Subscription lifecycle (checkout intent → event apply → entitlement → renewal/cancel/expiry/past-due) | `fn_billing_selftest` | **36/36 green** — not rebuilt |
| Paid-access entitlement gating (active/trialing OPEN; inactive/expired/canceled/past-due BLOCKED) | `fn_paid_access_selftest` | **17/17 green** — not rebuilt |
| Founding-member access control (invitation intake, no self-provision, expired/revoked/consumed/wrong-email/bad-token rejected) | `fn_founding_access_control_selftest` | **12/12 green** — not rebuilt |
| Subscriber denied founder-only store/creative/ad routes | `fn_founder_only_access_matrix_selftest` (BE368) | **10/10 green** — reused, not rebuilt |
| Billing/checkout/payment/portal frontend (`/workspace/plans`, credits, Stripe handoff) | deployed Lovable project `12db6c84-161b-4c23-aac4-e19e8cd24ab1` + full Vitest suites | not rebuilt |

**The single genuine non-chargeable engineering gap closed in BE369:** the checkout-**intent** gate's pilot/comp/already-active/ok layers had no durable selftest (the live probe only exercises the inactive-plan layer, because all real plans are inactive). `mig_396` adds `fn_billing_checkout_gate_selftest()`.

---

## §3 — Subscription-readiness: 13 items (each verified)

`fn_billing_create_checkout_intent(p_plan_code)` is **STABLE / read-only** — it returns an intent object and makes **no Stripe call**; the `billing-checkout` edge creates the Stripe Checkout Session only from a successful intent. Its fail-closed layering (verified live + by `fn_billing_checkout_gate_selftest` 6/6): `unauthenticated` → `unknown_or_inactive_plan` (requires `active`) → `comp_member_no_checkout` → `pilot_not_open` (pilot_active OR plan.pilot_only, and not allowlisted) → `already_active` → `ok` (intent only).

| # | Item | Status | Evidence |
|---|---|---|---|
| 1 | Plans + prices represented | **Verified (engine)** / founder pricing pending | 4 plans configured; only `strateloq_growth` has a live Stripe price ref; others have none (founder pricing decision) |
| 2 | Stripe product/price mappings | **Verified mechanism** / founder must create live product+price | `billing_plan.provider_price_id` / `provider_price_id_live` columns live; growth has a live ref; starter/pro/ecommerce do not |
| 3 | Checkout session creation | **Verified (fail-closed)** | `fn_billing_create_checkout_intent` + `billing-checkout` v10; gate selftest 6/6; ok-path returns `provider_price_id` with no Stripe call |
| 4 | Approved founding-member access | **Verified** | `fn_founding_access_control_selftest` 12/12 (no self-provision; bad/expired/consumed/wrong-email tokens rejected) |
| 5 | Activation on payment | **Verified** | `fn_billing_apply_event` sets entitlement ACTIVE on `checkout.session.completed`/`invoice.paid` (lifecycle selftest 36/36) |
| 6 | Entitlement assignment | **Verified** | `account_entitlement` + `fn_entitlement_status`; selftests 36/36 + 17/17 |
| 7 | Renewal / cancellation | **Verified** | lifecycle selftest covers renewal + `cancel_at_period_end`; `billing-portal` v6 wired FE |
| 8 | Failed payment (past_due) | **Verified** | `PAST_DUE` status handled; `fn_paid_access_selftest` blocks past_due |
| 9 | Expiry | **Verified** | `fn_entitlement_active(status,current_period_end)` expires on period end; selftest 17/17 |
| 10 | Duplicate-webhook idempotency | **Verified** | `psp_webhook_event` dedup + `fn_psp_*`; lifecycle selftest 36/36 |
| 11 | Customer / tenant isolation | **Verified** | entitlement keyed per `auth_user_id` (UNIQUE); paid-access + founding-access selftests enforce per-tenant |
| 12 | Billing status visibility | **Verified (deployed)** | `/workspace/plans` reads `fn_entitlement_status` + `fn_feature_usage_status`; coming-soon until `checkout_open` |
| 13 | Subscription management | **Verified (deployed)** | `billing-portal` edge + FE `portalRefusalEffect`; only `billing.stripe.com` URLs followed |

**Remaining §3 gaps = founder decisions, not engineering:** (a) choose + price a launch plan and create its live Stripe product/price; (b) set that plan `active=true` and server-set `checkout_open=true`; (c) add the pilot member to `billing_pilot_allowlist` **or** lift `pilot_active`; (d) legal/tax signoff (units 4.09/4.10); (e) authorise the first live charge. No code change is required for any of these.

---

## §4 — Paying-member access enforcement: 7 items (each verified)

| # | Enforcement | Status | Evidence |
|---|---|---|---|
| 1 | Public (unauthenticated) blocked from workspace | **Verified** | `fn_paid_access_selftest` auth-required branch; checkout-gate `unauthenticated` |
| 2 | Unapproved applicants cannot register / bypass invitation | **Verified** | `fn_founding_access_control_selftest` 12/12 (intake creates no account; no self-provision) |
| 3 | Approved members get only authorised entitlements | **Verified** | `fn_entitlement_status` + source gating (COMP/PROVIDER/MANUAL); selftests 17/17 |
| 4 | Unpaid / expired / canceled / past_due blocked | **Verified** | `fn_entitlement_active`; `fn_paid_access_selftest` 17/17 |
| 5 | Active paying members access Discovery | **Verified** | paid-access OPEN branch + BE368 Discovery `fn_product_supplier_state` OPEN for subscriber-owned products |
| 6 | Subscribers denied founder-only store/creative/ad routes | **Verified (reused BE368)** | `fn_founder_only_access_matrix_selftest` 10/10 — not rebuilt |
| 7 | Unauthorised provider data inaccessible regardless of subscription | **Verified** | `catalogue_source_rights` display flags gate independent of entitlement; AliExpress fail-closed (BE366/367); candidate readers return `not_owned` cross-tenant |

No defect found. All seven are satisfied by existing green selftests + the BE368 matrix + the new checkout-gate selftest.

---

## §5 — Consolidated frontend deployment package (ONE package; no credit spend)

**The billing / checkout / payment / entitlement / portal frontend is already BUILT and DEPLOYED** (Lovable project `12db6c84-161b-4c23-aac4-e19e8cd24ab1`, published). It is fail-closed and auto-activates when the founder sets a plan `active` + `checkout_open=true` server-side — no FE change required for it. Deployed, verified by their own Vitest suites:
- **Plans & Subscription** page live at `/workspace/plans` (`src/routes/workspace_.plans.tsx` → `SubscriptionPlansView`). Plan buttons enable **only** when `billing-availability.checkout_open === true` (server-derived; the browser never computes availability and `billing-checkout` is never called to probe). During the pilot all plans show a disabled `coming-soon-badge`.
- **Checkout/billing states + payment success/failure:** `subscription-plans-view.tsx`, `billing-credits-view.tsx` ("Checkout was cancelled — nothing was charged"; post-return wallet read), `stripe-handoff.tsx` (follows only validated `checkout.stripe.com` / `billing.stripe.com` URLs; refusals mapped via `checkoutRefusalEffect`/`portalRefusalEffect`, never raw reasons; test-mode confirmed as test first; provider ids/prices/amounts never sent or read).
- **Paid onboarding** shows a `paid-coming-soon` notice and cannot confirm (`membership-banners.tsx`).
- **Subscription management:** `billing-portal` edge wired.

**The ONLY undeployed subscription-launch frontend is BE351 Patches 1–8** (`docs/BE351-FRONTEND-PATCHES.md`) — the founder-only **nav hide + route guards** (defence-in-depth over the authoritative, deployed server-side gates BE346/BE350/BE368). Confirmed still unapplied in the live project (grep 01 Dec 2026): `FounderGuard` absent; `myCampaignsItem` renders unconditionally at `app-sidebar.tsx:133` and `mobile-nav.tsx:130`. Because the server gates are authoritative and deployed, this is a UI-polish gap, **not** a security hole — a subscriber already cannot create or read any store/creative/campaign object server-side.

**Consolidated package = BE351 Patches 1–8, verbatim:**
1. `app-sidebar.tsx` — hide My Store + My Campaigns for non-founders.
2. `mobile-nav.tsx` — same (mobile).
3. `product-commerce-actions.tsx` — founder early-return (hide Create Ad / Create Free Store / Add to My Store / creative generator).
4. new `founder-guard.tsx` — server-authoritative founder route guard (fails closed).
5–7. route guards on `workspace_.creative.tsx`, `workspace_.my-campaigns.tsx`, `workspace_.store.tsx`.
8. tests: `founder-guard.test.tsx` + nav/commerce access-matrix assertions.

**Exact Lovable dependency + scope:** one founder-authorised Lovable build applying Patches 1–8 verbatim, then run the Creative-Studio / nav / commerce suites + the new `founder-guard.test.tsx` + full suite + typecheck + build; signed-in sighting (founder sees all; subscriber sees none and is redirected from the 3 routes; Discovery/Compare/Research/Save/Monitoring work for both; mobile 375px). This single build **also closes the FE half of launch unit 3.09** (BE368). No new FE needs designing; no billing FE change; no credit spent in BE369.

---

## §6 — E2E production acceptance sequence (ONE sequence; run only after founder authorisation)

Prerequisites (founder): a launch plan `active=true` with a real live Stripe product/price, `checkout_open=true`, the pilot account in `billing_pilot_allowlist` (or `pilot_active=false`), legal/tax signoff (4.09/4.10). Use the **authorised pilot account only**. Steps 1–3, 8–9 and the gate checks are **non-chargeable**; step 4→7 involve a real Stripe subscription and must use founder-authorised live keys (the single chargeable segment — do **not** run it until the founder authorises a charge; BE369 did not).

1. **Invitation** — founder issues a founding-member invitation; confirm `fn_submit/review_founding_application` records it and no account self-provisions (non-chargeable; `fn_founding_access_control_selftest` already proves the controls).
2. **Activation** — pilot account accepts the invitation and signs in; confirm workspace access + Product Discovery OPEN (non-chargeable).
3. **Plan selection** — at `/workspace/plans`, confirm the active plan now shows an enabled button (not `coming-soon`) because `billing-availability.checkout_open === true` (non-chargeable).
4. **Stripe checkout** — click Subscribe → `billing-checkout` returns a validated `checkout.stripe.com` URL (chargeable segment; founder authorisation required).
5. **Payment confirmation** — complete payment on Stripe hosted checkout (chargeable).
6. **Webhook** — `billing-webhook` receives `checkout.session.completed`/`invoice.paid`; confirm `psp_webhook_event` dedup + `fn_billing_apply_event` (chargeable-flow verification).
7. **Entitlement activation** — `account_entitlement` → ACTIVE (source PROVIDER); `/workspace/plans` shows active status + renewal date.
8. **Discovery access** — confirm the now-paying member has full Product Discovery / Research / Compare / Save / Monitor access (non-chargeable).
9. **Founder-only denial** — confirm the same paying member is denied every store/creative/campaign route (server-side, already proven by `fn_founder_only_access_matrix_selftest` 10/10; plus the BE351 FE hide once deployed) (non-chargeable).
10. **Cancellation / expiry** — via `billing-portal`, cancel at period end; confirm `cancel_at_period_end` then expiry → access blocked by `fn_entitlement_active` (lifecycle + paid-access selftests already prove this; a live portal pass completes acceptance).

Until the founder authorises step 4→7 with live keys, steps 1–3/8–10 and all gate selftests are runnable non-chargeably and are already green.

---

## §7 — Unit classification

- **4.07 Stripe SaaS subscriptions + permitted research entitlements** → **Existing implementation verified (BUILT); remains NOT DONE.** Engine deployed + fully verified (selftests 36/36, 17/17, 12/12, gate 6/6); blockers are founder pricing/activation + legal/tax + authorised first charge. Checkbox unchanged (BUILT ✓ / DONE ✗).
- **4.13 First authorised LIVE paid member onboarding** → **Production acceptance pending (external/founder).** Inherently requires a real authorised charge, which BE369 is forbidden to execute; the 10-step E2E sequence is prepared. Checkbox unchanged (NOT BUILT / DONE ✗).
- **BE369 own work** → **Newly built and tested:** `fn_billing_checkout_gate_selftest` (mig_396) 6/6, fail-closed, zero residue, no Stripe call. **Frontend deployment pending:** BE351 Patches 1–8 (shared with 3.09). No GPD gate touched; GOLD 11/22 unchanged; no launch-unit count changed.

---

## §8 — Consolidated founder-action list (exact)

Launch-critical, in order. None can be self-resolved by engineering; each is a founder decision, a financial authorisation, or needs Lovable credits.

1. **Pricing decision (commercial):** confirm the launch plan(s) and monthly price(s) for the Product Discovery subscription. *(Do not invent prices — founder's call.)*
2. **Create live Stripe product/price** for the chosen plan(s), and record the live `provider_price_id`/`provider_price_id_live` on the `billing_plan` row(s). *(Growth already has a live price ref; starter/pro/ecommerce do not.)*
3. **Activate** the chosen plan: set `billing_plan.active=true` and server-set `checkout_open=true` for it.
4. **Open access for the pilot:** add the authorised pilot member to `billing_pilot_allowlist` (keep `pilot_active=true`), or set `pilot_active=false` for public checkout.
5. **Legal/tax signoff** (units 4.09/4.10): SaaS terms, Irish Revenue/CRO + VAT/invoicing for subscriptions.
6. **Authorise the first live charge** and run the §6 E2E acceptance sequence with the pilot account (this closes unit 4.13).
7. **Authorise the Lovable build** to deploy BE351 Patches 1–8 (founder-only nav/route hide) — the single remaining subscription-launch FE deploy, which also closes the FE half of unit 3.09.

---

## Records / next

Records: this report + master-doc Addendum 141 + launch-tracker 4.07/4.13 annotations (no DONE flip; GOLD 11/22 preserved) + Build Evidence row BE369. **Applied to production DB:** `mig_396` (`fn_billing_checkout_gate_selftest`; additive; no existing function changed; CJ/Discovery/billing config untouched). **No live financial transaction, no pilot charge, no production pricing change, no provider enquiry, no credit spend.** Remaining launch-critical items are all founder decisions / live financial authorisation / one Lovable deploy (see §8). 18 Dec 2026 target preserved.
