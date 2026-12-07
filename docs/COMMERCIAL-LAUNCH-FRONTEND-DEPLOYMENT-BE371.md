# BE371 — Commercial-Launch Frontend Deployment (Founder-Only Restrictions)

**Executed:** 2026-12-07 · Founder-authorized execution of the pinned 7 Dec commercial-launch FE package (resumes after BE388 engineering closeout, commit `b0f8ee7`, Addendum 170). Branch `claude/sharp-archimedes-n0l0tl`.
**Lovable project** `12db6c84-161b-4c23-aac4-e19e8cd24ab1` (workspace "Strateoq Technologies"). **Production commit `3dbb641`, DEPLOYED + LIVE.** ~4.7 Lovable credits consumed.
**No backend / billing / signup / supplier / discovery change.** GPD.16/19 remain **NOT ACCEPTED**; GOLD **11/22** unchanged. BE369/BE389 not started.

---

## 1. Mandatory reconciliation (step 1) — every pinned patch was genuinely OUTSTANDING

Read against the current Lovable source + published app before any edit:

| Pinned patch | Pre-build state (verified in source) | Classification |
|---|---|---|
| BE351 P1 — sidebar My Store/My Campaigns founder-gate | `app-sidebar.tsx:133` had `myCampaignsItem,` unconditional; `myStoreItem` gated only on `withStore` | **OUTSTANDING** |
| BE351 P2 — mobile-nav same gate | `mobile-nav.tsx:130` same unconditional | **OUTSTANDING** |
| BE351 P3 — product-commerce-actions founder self-gate | no `useIsFounder`; no early return | **OUTSTANDING** |
| BE351 P4 — new `founder-guard.tsx` | file absent | **OUTSTANDING** |
| BE351 P5–P7 — creative / my-campaigns / store route guards | wrapped in `<OnboardingGuard>` only | **OUTSTANDING** |
| BE351 P8 — founder-guard test | absent | **OUTSTANDING** |
| BE370 P9 — CreativeStudioPanel founder self-gate | `creative-studio-panel.tsx:68` had `if (!market) return null;` only | **OUTSTANDING** |

None already-implemented, none superseded, all anchors intact. `useIsFounder` + `FOUNDER_STATUS_QUERY_KEY` present in `src/hooks/use-founder-status.ts`. **Patch 10 (BE370 optional UX)** excluded as optional. **`ProductVisualIdentityPanel`** confirmed read-only research (self-documented "never feeds any commerce/creative gate") — correctly **NOT** gated.

## 2. One coordinated build (steps 2–4) — applied, tested, deployed

A single Lovable message applied all 9 patches verbatim + 3 test files. Commit **`3dbb641`**. No fragmented prompts, no duplicate edits.

**Diff reviewed (18 files, all frontend):**
- `app-sidebar.tsx` / `mobile-nav.tsx` (+3/-2 each): `...(isFounder && withStore ? [myStoreItem] : [])`, `...(isFounder ? [myCampaignsItem] : [])`.
- `product-commerce-actions.tsx` (+8): `useIsFounder()` as first hook; `if (!isFounder) return null;` **after** the `void refresh()` effect (all hooks above the early return — stable hook count).
- `creative-studio-panel.tsx` (+6): `useIsFounder()` before the first `useQuery`; `if (!isFounder) return null;` after the existing `if (!market) return null;`.
- `founder-guard.tsx` (new, +53): reuses the server-authoritative `list-issuable-applications` founder check via `FOUNDER_STATUS_QUERY_KEY`; fails closed (`ok` is the sole render signal); redirects non-founder→/workspace, anonymous→/auth.
- `workspace_.creative.tsx` / `.my-campaigns.tsx` / `.store.tsx` (+2/-1 each): `<OnboardingGuard><FounderGuard>…</FounderGuard></OnboardingGuard>`.
- Comments on every gate note the **server-side gates (BE346/BE350/BE368) remain authoritative** — these patches are FE defense-in-depth only.

**No** backend, edge function, migration, billing, subscription, pricing, checkout, signup, supplier, catalogue, My Research, profitability or discovery file was touched. Unified Supplier Architecture, mig_406–410, market-first + supplier-first discovery, Shared Catalogue, Product Asset Lock, country + tenant isolation, provider-rights controls, invitation-only registration and billing restrictions all preserved. No public signup / new pricing / public checkout / new supplier integration activated.

**Tests / typecheck / build (run inside Lovable):**
- New: `founder-guard.test.tsx` 3/3, `creative-studio-panel.test.tsx` 4/4, `founder-nav-access.test.tsx` 6/6 (sidebar + mobile × subscriber / founder-with-store / founder-without-store).
- Existing tests that exercise founder-only surfaces were set to run as a founder (one-line `useIsFounder: () => true` mock in `my-products-nav`, `creative-studio-flow`, `market-isolation`, `product-explorer.creative-studio`, `product-explorer.import-entry`, `product-explorer.research-images`, `product-commerce-actions.import-entry`) — **no assertion removed or loosened**; these journeys now require founder, so the mock restores their precondition.
- Full suite **1,163/1,163** across 130 files; billing suites `billing-credits-view` 23/23, `subscription-plans-view` 25/25 (+3/3 `.today`) — no billing regression. Typecheck clean; production build succeeded.

**Deploy (founder-authorized):** `deploy_project` → production `https://pulse-implementation.lovable.app`. Verified: `is_published=true`, `latest_commit_sha=3dbb641`, `last_edited_at=2026-12-07T11:58`, status `ready`.

## 3. Unit 3.09 — six-role acceptance (source-level DONE; signed-in sighting = founder dependency)

The build added founder-vs-non-founder gating **on top of** the existing `OnboardingGuard` + server-side entitlement. Source-level automated acceptance (vitest, deterministic):

| Role | Founder-only commerce surfaces (new FE gate) | Research/discovery entitlement |
|---|---|---|
| **Founder** | nav My Store (+store) / My Campaigns shown; ProductCommerceActions renders; CreativeStudioPanel heading renders; FounderGuard renders children | full (OnboardingGuard + entitlement) |
| **Approved founding member** (non-founder) | hidden / null (same code path as any non-founder) | full |
| **Active paid subscriber** | hidden / null; FounderGuard → redirect /workspace | full |
| **Expired-unpaid** | hidden / null | gated by OnboardingGuard + server entitlement (unchanged) |
| **Unapproved applicant** | hidden / null | gated by OnboardingGuard + server entitlement (unchanged) |
| **Unauthenticated** | FounderGuard → redirect /auth?next=/workspace | redirected by OnboardingGuard |

- **Source-level (DONE):** the three new suites + the founder-mocked existing suites prove the founder/non-founder/unauthenticated distinction across desktop sidebar, mobile nav, direct routes, the commerce-actions component and the Creative Studio panel.
- **Server-side authoritative (intact):** founder-only creative RPCs/edges (BE346/BE350/BE368) and the entitlement mapping were not changed; `fn_cj_execute_gate_selftest` 6/6 re-confirms `NONFOUNDER_REFUSED`. The expired-unpaid / unapproved-applicant research-entitlement distinctions are enforced server-side exactly as accepted in BE348/BE350.
- **Signed-in browser six-role sighting = founder dependency.** This session cannot authenticate to the published app (no credentials; impersonation forbidden; no unauthorized subscriptions created). Precise founder steps in §5.

## 4. Unified discovery regression (step 6) — BE387–388 not broken (read-only, no CJ calls, $0)

| Selftest | Result |
|---|---|
| `fn_product_supplier_state_selftest` | **5/5** |
| `fn_supplier_first_resolution_selftest` | **2/2** (fail-closed) |
| `fn_cj_execute_gate_selftest` | **6/6** — fresh; `cj_live_calls_disabled`, image search not allowed |
| `fn_adopt_carry_supplier_binding_selftest` | **2/2** (tenant-pure carry) |

Shared Catalogue + My Research backend untouched; mig_406–410 intact; **0 CJ HTTP calls**; CJ URL dependency and GPD.16/19 remain OPEN.

## 5. Founder signed-in verification (desktop + mobile)

> Sign in as **founder**, then as an **active paid subscriber / approved founding member**:
> 1. **Founder, desktop:** sidebar shows **My Store** (if a hosted store exists) and **My Campaigns**; open a product → **Create Ad / Create Free Store / Add to My Store** and the **Creative Studio** appear; `/workspace/creative`, `/workspace/my-campaigns`, `/workspace/store` load.
> 2. **Non-founder subscriber, desktop:** sidebar shows **no** My Store / My Campaigns; product drawer shows **no** commerce actions and **no** Creative Studio; typing `/workspace/creative`, `/workspace/my-campaigns`, `/workspace/store` directly **redirects to /workspace** (not a blank page).
> 3. **Unauthenticated:** those three direct routes **redirect to /auth**.
> 4. Confirm Products / Shared catalogue / My research, Competitors, Suppliers, Recommendations and Problem-to-Product remain available to the subscriber (discovery not over-gated).
> 5. Repeat 1–2 at mobile width (mobile nav mirrors the sidebar gate).

## 6. Credits & records

- **Lovable credits consumed:** ~**4.7** (single coordinated build; deploy not separately charged). Remaining balance is not exposed via the Lovable MCP API — visible to the founder in the Lovable dashboard.
- **Records:** this report + master Addendum 171 + Build Evidence rows (BE371, per-patch) + GOLD unchanged (GPD.16/19 NOT ACCEPTED, 11/22). FE code lives in the Lovable project (commit `3dbb641`); this repo records the report/Addendum/register.

**Status:** BE351 + BE370 + BE371 FE restrictions **implemented, tested, deployed and source-level accepted**; the only open item is the founder's live signed-in six-role sighting (§5). BE369 subscription changes / BE389 not started — awaiting the founder's next pinned instruction.
