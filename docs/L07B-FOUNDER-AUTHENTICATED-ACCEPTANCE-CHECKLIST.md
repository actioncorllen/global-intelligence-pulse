# Final Authenticated Production Acceptance — Founder Checklist (strateloq.com)

**Date:** 2026-12-24 · **Why a checklist:** the authenticated subscriber journey requires signing in with the existing subscriber **test-account credentials**, which are the founder's and were not provided to this session (the platform login is email+password; this session holds only the Supabase anon/publishable keys — not the service role or the account password — so it cannot mint or assume a subscriber session, and will not guess or extract secrets). So the authenticated steps below are for the **founder to run in a browser logged in as the subscriber test account**. No paid calls / Lovable credits / billing activation / new integrations / new accounts were used. GOLD stays 11/22; **technical acceptance is not commercial validation.**

## Browser evidence already captured by this session (unauthenticated, live)
Headless Chromium against production:
- **Landing `/`** → HTTP 200, title "Strateloq — Product Intelligence for Ecommerce Merchants".
- **`/copyright`** → 200, "Copyright & Licensed Content Policy", **"Last updated: December 2026"**, sections 1–5 incl. "4. Product research images" — **L07-B legal revision is live**.
- **`/terms`** → 200, "Terms of Use", **"Last updated: December 2026"**.
- **`/workspace` while signed out** → **302 to `/auth?next=%2Fworkspace`** ("Sign in to Strateloq") — **auth gate enforced** (unauthenticated users cannot reach the workspace).
(Code-level + 1301-test verification was completed separately in the L07-B readiness pass — do not re-run it.)

## Founder checklist — sign in as the subscriber test account, then verify each row
Record pass/fail + a screenshot per row. Expected results reflect the current honest data state (0 products at 13/13; CLI.01 inert; no real commercial outcomes yet).

| # | Directive item / GOLD | Action | Expected result (pass) |
|---|---|---|---|
| 1 | Sign-in / entitlement | Sign in at `/auth` as the subscriber test account | Reaches the workspace; entitlement resolves to READY (no re-accept banner while enforcement OFF) |
| 2 | Product discovery (GPD.08) | Open the discovery/workspace recommendations | Products load from the subscriber's own tenant only; no cross-tenant data; missing fields show "—" (never 0/placeholder) |
| 3 | Detailed intelligence (GPD.08/10) | Open a product's detail / intelligence sections | Demand, competition, supplier and evidence sections render; UNKNOWN shown honestly; sources/provenance labelled |
| 4 | Country comparison (GPD.10) | Compare a product across US/GB/DE/AU/SG | All five approved markets shown; per-market data or an explicit "no coverage"/"evaluated" state; no market silently dropped |
| 5 | Estimated net profitability (GPD.17) | Open the profitability panel for a product | Labelled an **estimate** (not realized net profit); cost breakdown (landed cost, fees, ad reserve, margins, break-even CAC) + base/conservative/adverse scenarios; missing inputs "—"; `PROFITABILITY_UNKNOWN`/reasons + excluded-assumptions shown |
| 6 | Estimate ≠ realized profit (item: distinction) | Read the profitability panel wording | Clear language that figures are estimates/screening only and are **not** realized net profit; no claim of actual profit |
| 7 | Saved products | Save/shortlist a product, reload | Appears in the subscriber's saved list; persists; scoped to this subscriber only |
| 8 | Monitoring | Open monitoring for a saved product | Monitoring state/history renders; change/alert surfaces present; no fabricated movement |
| 9 | Premium 13-gate (GPD + premium) | Open the Commercial Premium recommendations section | Shows **only** products passing all 13 requirements. With today's data: an **honest empty state per market** (US/GB/DE/AU/SG each shows "evaluated — none qualified" vs "no coverage"), NOT a fake/placeholder recommendation |
| 10 | Honest empty-state | Confirm the premium empty-state wording | Distinguishes "evaluated, none met all 13" from "no coverage"; never presents a non-qualified product as premium |
| 11 | Evidence tiers not conflated | Open the legacy explorer tiers | Labelled "Evidence-quality tiers" (evidence strength), visibly distinct from the 13/13 commercial premium |
| 12 | Founder-only restriction (item 4) | As the (non-founder) subscriber, look for founder-only tools (e.g. invitation issuance, founder review, calibration controls) | Not visible / not actionable to the subscriber; attempting the route is blocked |
| 13 | Licensed-content protection (item 4) | View product media/images | Images shown only when rights-cleared; where display rights are unconfirmed the image is **withheld (blank/placeholder-free)**, never shown with a "no rights" label; no restricted image rendered |
| 14 | Terms acceptance journey (item 6) | Review the onboarding Terms checkbox + `/copyright` link; do NOT activate global enforcement | Checkbox links Terms + Privacy + Copyright; confirm stays disabled until ticked; **no re-accept banner appears for anyone** (enforcement stays OFF — do not flip it) |
| 15 | Isolation | Throughout | No other tenant's products, saved items, outcomes or media ever appear |

## GOLD mapping + honest status (item 7)
- GPD.08 discovery (rows 2–3), GPD.10 country comparison (row 4), GPD.11 saturation (within rows 3–4), **GPD.17 profitability (rows 5–6)**, premium 13-gate (rows 9–11), monitoring (row 8). Record the browser evidence per row against the corresponding outstanding GOLD requirement.
- **GOLD stays 11/22** unless the founder, on this evidence, formally accepts specific requirements. Even a full pass here is **technical acceptance** (the UI presents honest, correctly-gated intelligence); it is **not commercial product validation**, which needs real authenticated subscriber usage and real founder commercial outcomes (none exist yet — CLI.01 loop inert; BE674 has 0 products at 13/13 pending CJ ticket `T202612241211272061`).

## If a row fails
Capture the screenshot + the exact step, send it to this session, and I will fix only the demonstrated defect using existing infrastructure and retest the affected functionality (no duplicate builds, no provider spend). Controls preserved: CLI.01, LEAN.08, BE674, country/tenant isolation, Product Asset Lock; terms global enforcement remains OFF (founder-gated).
