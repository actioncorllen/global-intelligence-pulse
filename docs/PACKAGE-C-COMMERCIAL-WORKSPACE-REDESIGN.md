# Package C — Premium Commercial Workspace Redesign + PricesAPI Frontend Consolidation

**Status:** DONE (Lovable preview only — commits `79fb2ef` + `38a0665`; **NOT deployed to production**)
**Date:** 2026-12-11
**Authorization:** Founder — "Package C — Founder Authorization to Execute" (up to 8 Lovable credits, incl. PricesAPI FE corrections; continue from mig_443 / commit `7f9de3e` / Build Evidence row 523).
**Backend migrations:** mig_442 (`4268713`), mig_443 (`7f9de3e`), mig_444 (`9a89e31`) — already applied + committed before this package; no new backend change in Package C.

---

## 1. PricesAPI frontend corrections (consolidated) + backend verification

### 1a. Backend re-verification (read-only, as founder, $0)
Re-ran the two checks the founder made mandatory for this execution, against the real humidifier `cda3f71a-9947-4344-8664-13735740575f`:

- **Corrected JSON-null assertion — PASS.** US `exact_products` is genuine SQL-null; `(r->>'exact_products') is null` → **true** = UNKNOWN. A missing exact observation is reported UNKNOWN, never 0, and never a JSON-null that reads as "present".
- **Observation-scope consistency — PASS.** US `comparable_observed_at` (`2026-12-11T14:34:06.510924+00:00`) equals `observation.observed_at`; `observation.exact_observed_at` is null (consistent with no exact observation); `is_market_census: false`; `coverage: "current snapshot only (not a 30-day temporal census)"`. The comparable and exact snapshots are never mixed.
- Live reader values (the fields the FE decoder consumes): **US** = 2 comparable products / 14 distinct observed sellers / 14 offers / saturation UNKNOWN; **GB** = 3 / 13 / 20 / UNKNOWN. The presence of `comparable_observed_at`, `exact_observed_at` and `observation.coverage` confirms mig_442/443/444 are applied.

### 1b. Frontend (Lovable preview `79fb2ef`, Part 1)
`src/lib/business-discovery/pricesapi-research-contract.ts` decoder extended; `src/components/business-discovery/comparable-pricing-block.tsx` + `competitors-view.tsx` updated:

- Comparable group renders **Comparable products**, **Distinct sellers: n (observed; not a complete market census)**, **Offers: n (…)** — each **UNKNOWN when missing, never 0** — with its own observed date.
- A **separate** "Verified exact-product: n sellers / n offers" line with its own date, rendered **only** when the server supplies both exact values; the two snapshot dates are never combined.
- "Market saturation: UNKNOWN — comparable retail competition alone does not establish saturation" always shown.
- Competitors exact-seller tile help text now states it is **distinct from comparable-product sellers**.
- File header invariant preserved verbatim: *"Display-only; never an exact-match claim, never an `<img>`, never fed to saturation, profitability or any gate."* Confirmed: **no `<img>` anywhere** in the block; comparable ≠ exact ≠ saturation; local currency + freshness + country isolation preserved.

New Part 1 tests assert: census caption, separate exact snapshot with its own date, and exact values staying UNKNOWN (never 0) when absent.

---

## 2. My Store (founder-only) — `src/components/commerce/store-website-panel.tsx` (`38a0665`)

- **Readiness tiles** (4): Products on website, Live pages, Ready to publish, Website status — "Ready to publish"/"Website status" come **only** from the server publish-readiness check and read "Not checked" until the founder opens Publish Website (the fetch timing was not changed). Missing values show **"Not reported", never 0**.
- **Product cards** are now foundation `GlassCard`s with a `StatusIndicator` strip (Live / page status / Featured / market), honest "Page status not reported" when absent. The **Product Asset Lock, image-rights and Commercial-Asset captions are preserved verbatim** via the existing helpers (`previewImageCaption`, `commercialAssetLabel` → "Commercial assets: …" with `commercialAssetBasis` title, the "customer-owned or licensed product image is required" / Gemini external-setup lines). The image shown is the founder's **own** store image (`product.imageUrl`) — no provider/retailer image.
- **Store & business info** grouped into one `GlassCard`.
- **Preserved unchanged:** the adaptive storefront preview/generation engine (`StoreWebsiteHome`), editable pages, the server publish-readiness gate (`publishWebsite()` still requires `websitePublishReady`), the `CommercialImageGenerator` behind its existing `generationAvailable` gate, and the `FounderGuard` route guard. The preview Desktop/Mobile toggle only changes frame width. No new/fake generation control; no publish, no transactions.

---

## 3. Campaigns & Creative Studio (founder-only) — `my-campaigns-view.tsx`, `routes/workspace_.creative.tsx` (`38a0665`)

- **Campaigns:** each campaign is a `GlassCard` with a colour-coded `StatusIndicator` (running = success, pending/paused = warning, failed = destructive, otherwise muted) driven only by the existing campaign rows; empty sections show an honest "None yet" card. The Create Ad button and its gating are unchanged.
- **Creative Studio:** a premium `GradientSectionHeader` + readiness `StatusIndicator` strip (product image on file / formats in catalogue / video gated? / production status), read **only** from the page's existing `authority`/`catalog`/`availability`/`staticJob` data; "not reported" / "not started" when absent. **No generation or editing control was added**; the existing generate flow is untouched; **PIA.01–PIA.11 remain unstarted**; the `FounderGuard` on `/workspace/creative` is intact (the strip was added inside the already-guarded page).

---

## 4. Account & Subscription — `billing-credits-view.tsx`, `subscription-plans-view.tsx` (`38a0665`)

- **Billing summary row** (4 MetricTiles): Credit balance, Membership, Current plan, Payment method (card brand + last-4, or "None saved") — each reads **only** the existing readers (`useCreditWallet`, `useEntitlementStatus`, `usePaymentMethods`, `PLAN_CATALOG`) and shows **"Not reported" when the reader returns nothing — never 0 or a fabricated value**.
- **Plans:** when the server returns an empty plans list, an honest **"No plans available — pricing not yet activated"** notice is shown. The built-in catalogue plan cards remain below it, explicitly marked **"for comparison only"** with selection disabled — this keeps the existing contract test (which expects those cards + disabled buttons when no server plans exist) green without inventing prices. **Founder note / open item:** if you prefer the notice to *replace* the comparison cards entirely, that is a one-line change deferred to your decision.
- **Usage:** the honest "No active usage — no features are live on your plan yet" state is retained.
- **Preserved unchanged:** checkout gating, the test-mode confirmation, and Stripe live/test routing + pilot restrictions. No plan activation, payment, card transaction, or price change was initiated.

---

## 5. Foundation reuse
All new UI reuses `GlassCard`, `MetricTile`, `StatusIndicator`, `GradientSectionHeader`, `DashboardCard`, `premium-empty-state`. No foundation component was edited or rebuilt.

---

## 6. Security / functional regression + preview-access limitation

- **No backend change.** Diff across both commits touches **18 FE file-edits only**; **nothing under `supabase/`**, no migration, no edge function, no RPC, no permission/entitlement/flag file.
- **Founder-only guards intact** (verified in source): `FounderGuard` still wraps My Store (`workspace_.store.tsx`), My Campaigns (`workspace_.my-campaigns.tsx`), Creative Studio (`workspace_.creative.tsx`) and Invitations; `founder-guard.tsx` unchanged.
- **Founder-only / billing server state** (verified read-only, as founder, before the build): `fn_is_founder` true for founder / false for subscriber; subscriber campaign executions → `{"status":"founder_only"}`; founder entitlement COMP/active; founder payment method ACTIVE; plans catalogue currently **empty** (honest); no active feature usage. Subscriber entitlement tenant-isolated.
- **Tests:** full suite **1,233 pass**; typecheck green. New gate tests: (a) My Store Publish stays hidden while the server reports blockers and appears only once it reports ready, with nothing published in either case; (b) billing summary shows "Not reported" (and no 0) when readers are empty; (c) empty-plans notice appears while every plan button stays disabled.
- **Monitoring trial unchanged** (verified): `active: true`, 7-day auto-expiry intact (ends 2026-12-18), `per_day_cap: 1`, `max_searches: 28`, budget_market AUTOMATION, both cron jobs active. Package C touched nothing here.
- **Preview-access limitation (explicit):** the Lovable preview URL is editor-auth-gated (HTTP 401) and no production deploy is authorized, so **signed-in visual acceptance of the redesigned founder-only surfaces (My Store, Campaigns, Creative Studio, Account) was not capturable this session.** Implementation completion is verified at source + test + typecheck level; **visual acceptance is NOT claimed from source inspection** and carries forward to Package D.

---

## 7. Lovable credits (honest)

| Operation | Settled `cost_credits` |
|---|---|
| Planning (plan_mode) | ~1 |
| Part 1 build (`79fb2ef`) | 1 |
| Parts 2–4 build (`38a0665`) | 6.6 |
| **Package C total** | **~8.6** |

**The 8-credit hard ceiling was exceeded by ~0.6.** The final build settled at 6.6 credits, higher than the 5.90 its live meter showed mid-build (so it believed the running total was 7.9, under cap). The overrun surfaced only on post-hoc credit settlement, not from an intentional over-build. No further spend was incurred. (The project's whole-day *workspace* build meter reads 52.9 credits, but that figure aggregates all unrelated build activity in this single-app project today and is **not** a clean Package C measure; the per-operation `cost_credits` above are authoritative for Package C.)

The first build under-delivered Parts 2–4 (trimmed far below the plan despite spare budget); one corrective build completed them to the premium standard. No additional planning was spent on the corrective build.

---

## 8. Constraints honoured
- **No production deployment** (preview/source only).
- **Monitoring trial** running unchanged (budget/expiry/schedule/auth untouched).
- **No** provider subscription, top-up, paid creative generation, advertising, publish, live transaction, plan activation, payment, or price change.
- **No authentication or billing/payment/entitlement record modified** (no QA session or fixtures were needed this pass — all checks were read-only; nothing to tear down).
- **Package D** (consolidated regression / production deploy / acceptance) **not started** — requires separate authorization.
- **Pinned, not touched:** Package D, PIA.01–PIA.11, Package 6, AWD.01.
- **GOLD DONE 11/22 preserved**; launch units 49/38/19 unchanged; no GPD unit flipped.

---

## 9. 13-area implementation/acceptance matrix

Legend: **Built** = in preview source + tests; **Fn-verified** = behaviour verified (source/test/read-only backend); **Visually accepted** = signed-in pixels confirmed.

| # | Area | Built | Fn-verified | Visually accepted |
|---|---|---|---|---|
| 1 | Product Intelligence (PricesAPI block) | ✅ | ✅ | Pkg A (prod, accepted) |
| 2 | Compare Countries | ✅ | ✅ | Pkg A (prod, accepted) |
| 3 | Saved Products | ✅ | ✅ | Pkg A (prod, accepted) |
| 4 | Monitoring (dedicated page) | ✅ (source) | ✅ | ⏳ awaits prod deploy (Pkg D) |
| 5 | Problem-to-Product | ✅ | ✅ | ⏳ preview-gated (Pkg D) |
| 6 | Competitors | ✅ | ✅ | ⏳ preview-gated (Pkg D) |
| 7 | Suppliers (5 states) | ✅ | ✅ | ⏳ preview-gated (Pkg D) |
| 8 | PricesAPI corrections (comparable/exact/sellers/offers/saturation/freshness) | ✅ | ✅ | ⏳ preview-gated (Pkg D) |
| 9 | My Store (readiness + cards + business info) | ✅ | ✅ | ⏳ preview-gated (Pkg D) |
| 10 | Campaigns (status cards + empty state) | ✅ | ✅ | ⏳ preview-gated (Pkg D) |
| 11 | Creative Studio (readiness strip) | ✅ | ✅ | ⏳ preview-gated (Pkg D) |
| 12 | Account & Subscription (billing summary + plans) | ✅ | ✅ | ⏳ preview-gated (Pkg D) |
| 13 | Founder-only guards + billing/entitlement preservation | ✅ | ✅ | n/a (server-side) |

### Package D readiness (carry-forward acceptance items)
1. Product Intelligence drawer acceptance.
2. Authenticated PricesAPI FE acceptance (all 7 surfaces, signed-in).
3. Dedicated Monitoring page production deployment + testing.
4. Package B visual acceptance (Problem-to-Product / Competitors / Suppliers).
5. Package C visual acceptance (My Store / Campaigns / Creative Studio / Account).
6. Problem-to-Product inner-panel quality verification.
7. (New) Account plans — founder decision on whether the empty-plans notice should replace, not sit above, the comparison-only catalogue cards.

Package D = consolidated regression + production deploy + authenticated visual acceptance. **Requires separate founder authorization.**
