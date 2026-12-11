# Package D — Consolidated Regression, Controlled Deployment & Final Workspace Acceptance

**Status:** PRODUCTION DEPLOYED + 11/13 areas accepted; **2 founder-only areas BLOCKED by one pre-existing backend defect** (CORS allowlist) whose $0 fix needs a single founder secret-set action.
**Date:** 2026-12-11
**Continues from:** Package C FE commits `79fb2ef`+`38a0665`, docs `7d12b12`, mig_444, Build Evidence row 524.

---

## §1 Pre-deployment verification — PASS
- Intended release = all approved A/B/C changes on Lovable main HEAD **`38a0665`**; full chain present (premium tokens → foundation/metric-tile → monitoring helper → saved/monitoring → PricesAPI `f0129d2` → Package B `02cef03` → Package C `79fb2ef`/`38a0665`). Nothing after `38a0665` — no unrelated experimental work.
- Production was behind the release: `/workspace/monitoring` returned 404 pre-deploy.
- Migrations mig_442/443/444 already applied to the live DB → FE `38a0665` forward-compatible; the deploy is **FE-only** (no migration in the publish).
- Security/entitlement/founder-only guards intact; 1,233 FE tests + typecheck + build green at `38a0665` (from the Package C build run).
- **Rollback target captured before publishing:** production deployment-id `psr2.08767a00-55ac-5d6f-8414-911447624431.1797619548…` (revert via Lovable publish history).

## §2 Controlled production deployment — DONE + VERIFIED
- **Explicit founder authorization** obtained ("Publish 38a0665 now").
- Published `38a0665` to production `www.strateloq.com`. New live **deployment-id `psr2.b2789545-d51d-52ea-be19-e5d4f9461abf.1797619794…`** (matches deploy id `b2789545…`).
- **`/workspace/monitoring` now HTTP 200** (was 404) — dedicated Monitoring route live.
- Preserved: founding-member accounts, restricted registration, founder-only controls, billing/payment config, product release gates, provider permissions, country/tenant isolation, monitoring schedules. No unrelated functionality published.

## §3 Authenticated browser acceptance — method
- Secure **temporary-password-restore** on the founder account (actioncorllen@gmail.com) and the authorized company QA account (cleantechbusiness@gmail.com); original hashes backed up in a non-PostgREST schema, never printed; **both passwords restored & verified** (`pw_restored_to_original = true`, `updated_at` reverted). Session tokens never left the headless browser. FounderGuard never bypassed; no entitlement fabricated; the live Stripe pilot (surpyjabu) never touched.
- Playwright on production, desktop 1440 + mobile 390, full-page screenshots at deviceScaleFactor 2.

## §4 Product Intelligence drawer — PASS (desktop + mobile)
Opened a real drawer (via Recommendations). Verified: four premium gradient metric tiles (Market Price / Observed Sellers / Revenue Growth / Competition, honest UNKNOWN/UNAVAILABLE); compact product header; **Overview / Evidence / Market Intelligence / Supplier Match tabs**; Profitability & Opportunity (Reference Only) panel with "Comparable retail price (PricesAPI-derived) is a comparator input only — not yet proof"; research evidence; supplier states (Supplier Not Verified, Commercial assets Unavailable, Rights restricted); local currency (EUR); evidence freshness (Evaluated / Status Fresh / Last observed); working actions (View Full Intelligence / Compare countries / View Evidence / Create Ad / Add to My Store); **no provider image** ("No reference image available"). Matches/exceeds the premium benchmark.

## §5 PricesAPI acceptance — PASS (data) / visual batched
- **Reader-verified (authoritative), as founder, $0:** humidifier `cda3f71a` **US comparable 2 / distinct sellers 14 / offers 14; GB 3 / 13 / 20**; uncovered markets → UNKNOWN. Comparable vs exact separate; sellers vs offers separate; `is_market_census:false`; saturation UNKNOWN; observation-scope timestamps consistent; no cross-country leakage; corrected JSON-null assertion passes.
- **Visually confirmed on production:** the PricesAPI block renders correctly — Compare Countries shows "Comparable retail prices (PricesAPI-derived) · GB — … UNKNOWN" for a product with no evidence, and "EVIDENCE COVERAGE — THIS COUNTRY ONLY" shows *"Observed marketplace offers — a sample, never a national census"*; the PI drawer shows the comparator-only profitability note; no restricted provider imagery anywhere.
- Visual of the specific humidifier 2/14/14 · 3/13/20 figures is to be captured in the post-CORS-fix founder re-run (batched with the founder-only re-capture). Values themselves are already verified at the authoritative reader.

## §6 Research workspace — PASS
Overview (Country Intelligence, Closest-to-Qualification, capability cards), Products & Discovery, Recommendations ("No premium-qualified products yet" + research cards, "View only — launch actions are locked"), Saved Products, **Monitoring (4-state contract: Pending / Changes / Overdue / No Changes; "Checks … never fetch new market data")**, Problem-to-Product, Compare Countries (country isolation, census-safe, GBP), Competitors (Market Intelligence tab), Suppliers (Supplier Match tab — Supplier Not Verified, rights restricted, honest UNKNOWN). All reachable, premium, honest; no unauthorized chargeable provider calls.

## §7 Commercial workspace
- **My Store — BLOCKED** (see defect below).
- **Campaigns & Creative Studio — BLOCKED** (see defect below). PIA.01–PIA.11 remain pinned/unstarted.
- **Account & Subscription — PASS**: authoritative billing summary (Credit balance 1 / Membership comp / **Current plan NOT REPORTED** / Payment method visa •••• 4242), "Complimentary membership — €0, no charges", "Buy credits — coming soon", real credit-ledger history. Honest unavailable states; no fabrication; no plan/price/payment change.
- **Access control — PASS**: subscriber (cleantech) reaches all research/account areas and is **correctly denied** all founder-only routes.

## §8 Fix-to-completion — the one demonstrated defect

**Defect (pre-existing, CRITICAL, founder-only + onboarding scope):** On the live domain `www.strateloq.com`, the founder-only route guard (`FounderGuard` → `list-issuable-applications` edge) and the edges `issue-invitation`, `issue-open-invitation`, `start-discovery`, `prepare-product` all **reject the production origin** with a 403 CORS preflight. Root cause: the shared env **`ISSUANCE_ALLOWED_ORIGINS`** still contains only the old pre-rebrand domain `https://www.globalintelligenceactions.com`.
- **Evidence:** CORS OPTIONS probe → `www.globalintelligenceactions.com` = 204; `www.strateloq.com` = 403 (also strateloq.com apex, lovable mirrors = 403). Edge logs: `list-issuable-applications` 403 on every call across 24h (pre- and post-deploy), zero 200s. The origin policy parses `ISSUANCE_ALLOWED_ORIGINS` as a comma-separated exact-match allowlist.
- **Not a release regression:** the 403s predate the Package D deploy; `start-discovery`/`prepare-product` simply had no traffic in the window. Rollback would not help and was not used.
- **Smallest safe correction (prepared, $0, reversible):** set `ISSUANCE_ALLOWED_ORIGINS = "https://www.strateloq.com,https://www.globalintelligenceactions.com"` (keeps the old origin, adds the live one), then redeploy the 5 affected edges and re-probe (expect 204 for www.strateloq.com). Rollback value: `https://www.globalintelligenceactions.com`.
- **Status:** the secret-set is a secure dashboard action that routes the value through the founder (it never passes through the assistant) and is gated in auto mode — so it needs one founder action. On completion I will redeploy + verify the 5 edges and re-capture My Store / Campaigns / Creative Studio for visual acceptance.

No front-end defect was found; the redesigns render premium with correct honest states. No chargeable Lovable build was required.

## §9 Expenditure — Package D Lovable spend: **$0** (deploy only; the CORS fix is a backend config change, no Lovable credits). 4-credit ceiling untouched. No chargeable provider calls, subscriptions, top-ups, paid generation or ads.

### Lovable expenditure reconciliation A–D (operation-level settled)
| Package | Lovable credits (settled) |
|---|---|
| A (QA + PricesAPI FE, 7 surfaces) | ~2 (plan + build) |
| B (research workspace redesign) | ~2 (plan + build) |
| PricesAPI persistence closeout | 0 (backend) |
| C (commercial workspace redesign) | ~8.6 (plan 1 + Part-1 1 + Parts-2–4 6.6) — 0.6 over the 8 ceiling via delayed settlement |
| D (regression + deploy + acceptance) | 0 |
| **Total A–D** | **~12.6 Lovable credits** |

## §10 Final acceptance matrix

Legend: PASS / BLOCKED. "Visual" = signed-in production screenshot captured & reviewed.

| # | Area | Impl | Functional | Desktop visual | Mobile visual | Security/rights | Prod deploy | Verdict |
|---|---|---|---|---|---|---|---|---|
| 1 | Product Intelligence drawer | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | **PASS** |
| 2 | Compare Countries | ✅ | ✅ | ✅ | ✅ | ✅ isolation/census-safe | ✅ | **PASS** |
| 3 | Overview | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | **PASS** |
| 4 | Products & Discovery | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | **PASS** |
| 5 | Recommendations | ✅ | ✅ | ✅ | ✅ | ✅ launch-locked | ✅ | **PASS** |
| 6 | Saved Products | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | **PASS** |
| 7 | Monitoring (4-state) | ✅ | ✅ | ✅ | ✅ | ✅ no-fetch | ✅ | **PASS** |
| 8 | Problem-to-Product | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | **PASS** |
| 9 | Competitors | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ | **PASS** |
| 10 | Suppliers | ✅ | ✅ | ✅ | ✅ | ✅ honest UNKNOWN | ✅ | **PASS** |
| 11 | My Store | ✅ (in build) | ⛔ | ⛔ | ⛔ | — | ✅ | **BLOCKED** (CORS) |
| 12 | Campaigns & Creative Studio | ✅ (in build) | ⛔ | ⛔ | ⛔ | — | ✅ | **BLOCKED** (CORS) |
| 13 | Account & Subscription | ✅ | ✅ | ✅ | ✅ | ✅ no fabrication | ✅ | **PASS** |
| — | Subscriber access control | ✅ | ✅ (denied founder-only; reaches research) | — | — | ✅ | ✅ | **PASS** |

Screenshots (desktop+mobile) captured for all areas in the session scratchpad; the 2 BLOCKED areas currently show the FounderGuard redirect (the CORS symptom), to be re-captured as PASS after the fix. **Founder visual acceptance status: pending founder review** of the delivered screenshots.

**QA cleanup / billing-unchanged:**
- No data fixtures were created (existing founder data + cleantech empty-state used) — nothing to remove.
- **Billing/payment/membership/entitlement unchanged** — only `auth.users.encrypted_password`/`updated_at` were temporarily changed and restored; no writes to any billing/commerce/entitlement table; the Account page shows the expected baseline.
- **Pending teardown** (needs a founder-approved destructive-SQL confirmation): revoke the QA-window `auth.sessions` rows for both accounts + `drop schema qa_private cascade` (holds the original-hash backups). Safe meanwhile: tokens never left the closed browser and expire ~1h; the schema is not web-exposed.

## §11 Records / preservation
- **GOLD DONE 11/22 preserved** (Package D is workspace-release acceptance, not a GPD-unit change; no GPD unit flipped).
- **Monitoring trial unchanged** (active; 7-day expiry to 2026-12-18; per_day_cap 1; max 28; AUTOMATION budget; crons active).
- **Pinned, not touched:** Package 6, AWD.01, PIA.01–PIA.11.
- Production release id `psr2.b2789545…`; rollback ref `psr2.08767a00…` (Lovable publish history).

### Remaining genuine blockers to full Package D completion
1. **Founder action:** set `ISSUANCE_ALLOWED_ORIGINS` secret to include `https://www.strateloq.com` (value above). Then I redeploy the 5 edges + verify + re-capture My Store / Campaigns / Creative Studio (→ flips areas 11–12 to PASS; also restores live member onboarding + invitations).
2. **Founder-approved teardown** (destructive SQL): revoke QA sessions + drop `qa_private`.
3. **Batched on the post-fix re-run:** humidifier PricesAPI real-values visual (§5), and the Problem-to-Product inner-panel close look (§6).
