# L07-A — Consolidated Commercial Launch Preparation

**Prepared:** 2026-12-13 · **Author:** Claude (Opus 4.8) · Zero-credit preparation. No provider calls, no Lovable credits, no purchases, no live subscription activation, no production deployment, no new provider enquiries. L02 governance (commit `91e4e9e`) preserved; original GOLD 11/22 unchanged; Assignment W / BE569 not reopened; scheduled 14 Dec 04:00 UTC evaluation and both reserved CJ calls preserved. This document prepares exact changes and tests; it executes none of them.

---

## 1. Legal & onboarding correction package (reuse existing components; prepared, not executed)

Reuses the existing `src/routes/terms.tsx` (LegalLayout) and `src/components/onboarding/membership-steps.tsx`. **No new legal pages or onboarding mechanisms** — the Terms page is extended and the existing acceptance checkbox is strengthened. All five items below are the smallest necessary change.

### 1.1 Terms of Service — insert licensed-content / copyright provisions (extend existing §9)
Insert into `src/routes/terms.tsx` after the current §9 "Intellectual Property" block (new subsections; renumber following sections or append as §9A–§9D to avoid renumber churn), reusing `<LegalH2>`/`<p>`/`<ul>`:

```tsx
<LegalDivider />
<LegalH2>9A. Licensed Content and Third-Party Data</LegalH2>
<p>
  Strateloq surfaces research intelligence derived from licensed third-party data providers.
  Subscribers may use it for their own product research, business planning, sourcing decisions and
  commercial assessments. Subscribers must not resell, redistribute or commercially sublicense
  licensed provider data; copy, scrape or systematically extract protected platform content; or
  circumvent platform access controls or content-protection measures. Third-party trademarks,
  product images, brand names and other protected materials remain the property of their respective
  rights holders; Strateloq does not claim ownership of third-party licensed content.
</p>
<LegalDivider />
<LegalH2>9B. Product Research Images</LegalH2>
<p>
  Third-party product images shown in Strateloq are provided for research and product identification
  only. Where display permission has not been established, such content is withheld rather than shown.
  Availability is not permission to use images in advertising, storefronts, promotional materials or
  other commercial publications; obtain authorization from the relevant supplier or rights holder
  before any commercial use. Do not remove copyright notices or source attribution.
</p>
<LegalDivider />
<LegalH2>9C. Account Security</LegalH2>
<p>
  Access is granted per subscriber. You must not share subscription credentials with unauthorized
  individuals or allow others to use your account.
</p>
<LegalDivider />
<LegalH2>9D. Copyright Infringement Reporting</LegalH2>
<p>
  Rights holders who believe content shown in Strateloq infringes their intellectual property may
  contact <a href="mailto:support@strateloq.com">support@strateloq.com</a>. Strateloq will review and
  take appropriate action, including restricting or removing content where warranted.
</p>
```
Also bump the page's `lastUpdated` from `"July 2026"` to the release month and set a machine version (see 1.3). These mirror the approved `docs/COPYRIGHT-AND-LICENSED-CONTENT-POLICY.md`; no separate `/copyright` route is required (incorporation into Terms is the smaller change). The §4 "withhold not label" clarification is reflected in 9B.

### 1.2 Onboarding acceptance line — include the licensed-content provisions
In `src/components/onboarding/membership-steps.tsx` (the `MembershipConfirmStep` checkbox, ~line 213) the label already links Terms of Service + Privacy Policy. Because the copyright/licensed-content provisions now live inside the Terms (1.1), **no new link is required** — the existing "I agree to the Strateloq Terms of Service and Privacy Policy" covers them once 1.1 ships. (If the founder prefers a standalone `/copyright` page instead, add a third link here; otherwise no change.)

### 1.3 Server-enforced, versioned, timestamped acceptance (the one genuine mechanism gap)
Today the checkbox is a client-side gate; `confirmMembership()` records no version/timestamp, and no table holds a per-subscriber acceptance ledger (`user_consent` = privacy/marketing only). Smallest fix — **exact prepared SQL (NOT applied; no deployment under L07-A):**

```sql
-- PREPARED for founder-authorized deploy (not applied under L07-A)
create table if not exists public.user_terms_acceptance (
  user_id uuid not null references auth.users(id) on delete cascade,
  terms_version text not null,
  policy_set text not null default 'terms+privacy+copyright',
  accepted_at timestamptz not null default now(),
  source text not null default 'membership_confirm',
  primary key (user_id, terms_version)
);
alter table public.user_terms_acceptance enable row level security;
create policy user_terms_self_read on public.user_terms_acceptance
  for select using (user_id = auth.uid());
-- writes only via SECURITY DEFINER RPC (no direct client insert)

-- current in-force version (single source of truth read by the FE + the gate)
create table if not exists public.terms_policy_version (
  id boolean primary key default true check (id),
  current_version text not null,
  effective_at timestamptz not null default now(),
  updated_by text
);
insert into public.terms_policy_version(id,current_version,updated_by)
  values (true,'2026-12', 'L07A_prepared') on conflict (id) do nothing;

-- recorder: called inside confirm_membership() BEFORE activation; fail-closed
create or replace function public.fn_record_terms_acceptance(p_version text)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare v_uid uuid := auth.uid(); v_cur text;
begin
  if v_uid is null then return jsonb_build_object('ok',false,'reason','unauthenticated'); end if;
  select current_version into v_cur from public.terms_policy_version where id;
  if p_version is distinct from v_cur then
    return jsonb_build_object('ok',false,'reason','stale_version','expected',v_cur); end if;
  insert into public.user_terms_acceptance(user_id,terms_version)
    values (v_uid,p_version) on conflict do nothing;
  return jsonb_build_object('ok',true,'version',p_version,'accepted_at',now());
end $$;

-- gate helper: has the caller accepted the in-force version?
create or replace function public.fn_terms_acceptance_current()
returns boolean language sql stable security definer set search_path to '' as $$
  select exists (select 1 from public.user_terms_acceptance a
    join public.terms_policy_version v on v.id and v.current_version = a.terms_version
    where a.user_id = auth.uid());
$$;
```
Wire-in (exact): `confirm_membership()` (the RPC behind `confirmMembership()` in `src/lib/onboarding/onboarding-api`) calls `fn_record_terms_acceptance(<version from FE>)` and returns `blocked` if `ok=false`; the FE passes the version it displayed (read from `terms_policy_version.current_version`). This makes acceptance server-enforced (not just a disabled button), versioned and timestamped.

### 1.4 Re-acceptance by existing founding members
Because the four current entitlements are COMP and pre-date this policy, on first authenticated load after deploy, gate a lightweight re-acceptance banner (reuse the existing `membership-banners.tsx` pattern) when `fn_terms_acceptance_current() = false`, calling the same `fn_record_terms_acceptance`. No account/billing change; research/compare/save/monitor remain available; only the one-time acknowledgement is requested. New members accept inline at membership confirm (1.2/1.3).

### 1.5 Regression tests (prepared spec — reuse the `fn_*_selftest` pattern)
`fn_terms_acceptance_selftest()` (transaction-local fixtures, cleaned up), asserting: (a) `fn_record_terms_acceptance(current)` → `ok=true`, row persisted with `accepted_at`; (b) `fn_record_terms_acceptance('2020-01')` → `ok=false/stale_version` (no row); (c) `fn_terms_acceptance_current()` false before / true after; (d) unauthenticated → `unauthenticated`; (e) idempotent (second accept no duplicate). Plus an onboarding integration check that `confirm_membership()` is `blocked` until acceptance is recorded. These run with zero credits once the prepared SQL is applied under a founder-authorized deploy.

**L07-A executes none of 1.1–1.5.** They are the exact, smallest implementation + test spec for the L08/founder-authorized deploy.

---

## 2. GPD.01 acceptance preparation (rights criterion; no GOLD change)

**Original criterion (docs/GPD01-LEGAL-REVIEW-PACKAGE.md):** display, to authenticated paying customers, genuinely-observed **rights-safe aggregate** competitor intelligence. The four distinctions: A (DataForSEO provider permission — GRANTED), C (verbatim seller list withheld; aggregate count + range + exact-match flag only — ENGINEERED, selftest `fn_gpd01_aggregate_display_selftest` 5/5), D (analyse vs display flags separately gated — ENGINEERED), and **B (the sole residual): the non-contractual Google-upstream / EU-UK database-right question — and B attaches ONLY to DataForSEO/Google-Shopping-derived display.**

**Assessment against the authorized launch scope (cleared sources only; restricted datasets withheld):**
- The displayed competitor/aggregate intelligence at launch is served by **display-cleared** providers — **PricesAPI** (observed competitor offers + local price range + observed-seller count; `display_derived_cleared=true`; independently licensed, **no Google-upstream dependency**), plus CJ and Kalodata where applicable, and Bright Data derived aggregates.
- **DataForSEO / DataForSEO_Merchant display stays withheld** (`display_derived_cleared=false` → `DISPLAY_PENDING_RIGHTS`). Because no DataForSEO/Google-derived competitor data is shown, **residual B does not arise within the launch scope.**
- Market-evidence **breadth is not a GPD.01 rights requirement** — breadth belongs to GPD.08/10/11 (the market-intelligence criteria). GPD.01 is satisfied on rights grounds when the displayed aggregate derives only from display-cleared sources and the verbatim-list/image/link elements remain withheld (all engineered).

**Founder acceptance recommendation (no GOLD checkbox changed here):** GPD.01 is **ACCEPTABLE for the authorized commercial launch scope** on rights grounds — the rights-safe aggregate presentation is engineered and tested, the display sources are cleared, and the one open legal question (Google upstream, distinction B) is *avoided* by keeping DataForSEO/Google display withheld. The founder may accept GPD.01 for launch by confirming: (i) launch competitor display is restricted to display-cleared providers; (ii) DataForSEO/Google-derived display remains OFF (`display_derived_cleared=false`) until counsel answers B; (iii) the aggregate-only presentation (no verbatim seller list, no images, no merchant links) is retained. GPD.01 is independent of GPD.08/10/11 evidence breadth. Original acceptance criteria preserved; **no flip performed by Claude.**

---

## 3. Commercial operating costs & subscription economics

Reuses `docs/E-OPERATING-COST-SCENARIOS-P5E.md` (confirmed-vs-estimate discipline; `‹NEEDS INVOICE›` flags). **No expenditure invented.**

### 3.1 Confirmed, in-system
- **Plans (billing_plan, EUR/month):** Starter **€29.00**, Growth **€59.00**, Pro **€119.00** (+ legacy `ecommerce_monthly` €0). All `active=false, pilot_only=true`. Stripe price IDs: **Growth has test + live**; **Starter and Pro have none**.
- **Per-plan monthly allowances (plan_feature_allowance):** research_actions 30 / 100 / 250 (Starter/Growth/Pro); product_images 30 / 100 / 250; problem_journeys 0 / 5 / 20; tracked_products 20 / 75 / 200 (concurrent); video_metadata 10 / 40 / 120.
- **Shared discovery credit price:** 1 credit / market refresh (GB/US/IT/SG active; DE inactive). Discovery is **shared/founder-run**, not per-subscriber-allocated (no `discovery_credit_allowance` rows) — subscribers read the shared catalogue; they do not trigger their own discovery.
- **Provider cash/credit state:** CJ **$0** (27/50,000 free points); DataForSEO **experiment-only** ($0.54 standing, pilot disabled — not a committed line); PricesAPI monitoring trial free to 2026-12-18 then **~$49/mo** (PA.12); Kalodata **pilot** (prepaid credits). Lovable workspace = **business plan** (dev cost, not per-subscriber runtime).
- **Entitlements today:** 4 **COMP** accounts; **0 paid Stripe subscriptions**.

### 3.2 Per-subscriber variable cost (the only subscriber-scaling provider cost)
Kalodata product-detail credits, **cache-shared** across tenants. Max utilisation ceiling = research_actions × ≤0.1 cr (Kalodata detail, worst case no cache): **Starter ≤3 cr, Growth ≤10 cr, Pro ≤25 cr** per subscriber-month; with realistic cache reuse on a stable shared catalogue the marginal figure is far lower (P5E band 0.05–0.8 cr/sub). Cash value = credits × Kalodata $/credit `‹NEEDS INVOICE›`. **Net:** per-subscriber variable cash cost ≈ **€0** at launch scale (prepaid, cache-bounded); unit economics are dominated by fixed infrastructure.

### 3.3 Gross margin per subscriber (variable ≈ €0 → margin ≈ price − Stripe fee)
Stripe fee is revenue-linked (standard schedule, not a fixed line): EEA ≈1.5%+€0.25; intl ≈2.9%+€0.30 (band, not invented).

| Plan | Price | Net after Stripe (EEA → intl) | Gross margin on variable cost |
|---|---|---|---|
| Starter | €29 | €28.32 → €27.86 | ≈96% |
| Growth | €59 | €57.87 → €56.99 | ≈97% |
| Pro | €119 | €116.97 → €115.25 | ≈97% |

Gross margins are high because the cost base is fixed-infra-dominated, not per-subscriber variable. **This gross margin excludes the fixed monthly infra** (§3.4).

### 3.4 Break-even (expressed as a formula — fixed cash is `‹NEEDS INVOICE›`, not invented)
`Break-even subscribers ≈ Fixed monthly cash F ÷ net price per subscriber` (variable ≈ €0). F = Supabase + Lovable + domain/email + PricesAPI (~€45/mo once trial ends) + Kalodata plan + founder AI (founder-only) — of which only PricesAPI is quantified; the rest are `‹NEEDS INVOICE›`. Illustrative sensitivity (EEA net; **estimate pending invoices, not a commitment**):

| Fixed cash F/mo | BE if all Starter (€28.32) | all Growth (€57.87) | all Pro (€116.97) |
|---|---|---|---|
| €100 | ~4 | ~2 | ~1 |
| €200 | ~8 | ~4 | ~2 |
| €300 | ~11 | ~6 | ~3 |
| €500 | ~18 | ~9 | ~5 |

**To finalise F (and therefore break-even):** obtain the flagged invoices — Supabase plan $/mo, Lovable plan $/mo, domain + transactional-email $/mo, confirmed PricesAPI plan $/mo + credit allotment, Kalodata plan $/mo + credits/cycle. These are the only numbers not derivable in-system.

### 3.5 Verdict on the proposed €29 / €59 / €119
The existing three plans are **economically sustainable**: with variable cost ≈ €0/sub and ≈96–97% gross margin, break-even is single-digit-to-low-double-digit subscribers for any realistic fixed-cost base. No new/duplicate plans needed. Starter at €29 is the thin tier (30 research actions, 20 tracked, no problem-journeys) and is the one to watch if fixed costs land at the high end, but all three clear break-even at modest subscriber counts.

---

## 4. Commercial activation readiness (remaining actions; reuse completed billing/security/metering/entitlement work)

Completed & reused (not duplicated): billing_plan/plan_feature_allowance/account_entitlement/billing_event schema; Stripe provider wiring for Growth; founding-member onboarding (business + billing profile + membership confirm gates in `onboarding_policy`); feature metering (`feature_usage_counter`/`feature_allowance_period`/reservations); provider budget/ledger governance; server-side founder-only gating (mig_383/BE350/BE351); privacy/marketing consent (`user_consent`).

**Remaining before paid subscription activation (no action taken under L07-A):**
1. **Stripe prices for Starter & Pro** — create Stripe price objects and record `provider_price_id` (test) + `provider_price_id_live`; Growth already has both. (Founder/Stripe; outside this zero-credit scope.)
2. **Activate plans** — flip `billing_plan.active=true` and resolve `pilot_only` for the tiers that go public (currently all `active=false, pilot_only=true`). Founder decision at L08.
3. **Legal acceptance** — ship §1 (Terms licensed-content provisions + server-enforced versioned/timestamped acceptance + re-acceptance for the 4 existing COMP members).
4. **Payment validation** — confirm `onboarding_policy.card_enforcement_active` / `require_live_card` for paid self-serve (founding members are COMP/trial today); verify the Stripe webhook → `account_entitlement` grant/revoke path end-to-end on a test price before go-live.
5. **Subscriber access** — on paid activation, confirm entitlement status transitions (TRIALING/ACTIVE/COMP) drive `fn_workspace_access()` and the plan_feature_allowance limits as expected (reuse BE319/BE348/BE350 regression; no new mechanism).
6. **Pricing display** — surface the €29/€59/€119 tiers in the FE plans view (currently "Plans coming soon"); reuse `subscription-plans-view.tsx`.

**Blocking vs non-blocking:** items 1–4 are genuinely blocking for paid activation; 5–6 are reuse/verification. None is a market-evidence or provider-permission blocker. Launch can proceed on the Discovery-only scope with the cleared providers; GPD.01 per §2.

---

## 5. Boundaries honored
Zero provider calls (incl. no Stripe API calls — billing read from the database), zero Lovable credits, no purchases, no live subscription activation, no production deployment, no migration applied (§1.3 SQL is prepared only), no new provider enquiries. Assignment W / BE569 not reopened. Scheduled **14 Dec 04:00 UTC** evaluation and both reserved CJ calls preserved. Package 6 / PIA.01–11 / service extensions remain pinned. **Original GOLD 11/22 unchanged — no checkbox flipped.**

---

## 6. L07-B — Frontend execution package (BE575 §C; CONSOLIDATED, **NOT sent to Lovable — authorization required before any build**)

The L07-B **backend** is applied + verified under BE575 §C (`supabase/migrations/mig_487_l07b_terms_acceptance.sql`): `user_terms_acceptance` (RLS self-read, writes only via RPC), `terms_policy_version` (in-force = `2026-12`), `fn_record_terms_acceptance(version)` (fail-closed: unauthenticated / stale_version / idempotent), `fn_terms_acceptance_current()`, plus `fn_terms_acceptance_selftest()` → **7/7 pass, net-zero**. EXECUTE granted to `authenticated`. This is the only genuine mechanism gap closed server-side; everything below is frontend wiring to surface it, and is **deferred to a single founder-authorized Lovable build** (no credits spent under BE575).

**One consolidated Lovable assignment (do not split):**
1. **Terms copy (§1.1)** — add the licensed-content / research-only-images / account-security / infringement provisions (Terms §9A–9D, text already drafted in §1 above) to the Terms of Service page component. No new route; existing `/terms` content block. The onboarding checkbox label (§1.2) already links Terms + Privacy and needs **no change**.
2. **Server-enforced acceptance at membership confirm (§1.3 wire-in)** — in `src/lib/onboarding/onboarding-api` → `confirmMembership()`: read `terms_policy_version.current_version`, display it, and on confirm call `fn_record_terms_acceptance(<that version>)`; if `ok=false` show `blocked` and do **not** activate. Version + timestamp now recorded server-side (not just a disabled button).
3. **Founding-member re-acceptance banner (§1.4)** — on first authenticated load, when `fn_terms_acceptance_current() = false`, show a lightweight one-time acknowledgement banner (reuse `membership-banners.tsx`) that calls the same `fn_record_terms_acceptance`. No account/billing change; research/compare/save/monitor stay available meanwhile. Covers the 4 existing COMP members whose entitlements pre-date the policy.
4. **Estimated-net-profit disclaimer surfacing (BE575 §B)** — the customer profitability panel contract is now `pulse_product_profitability_panel_v2_estimated_net` and additionally returns `estimated_net_profit`, `estimated_net_margin`, `estimated_net_cogs_landed`, `estimated_net_profit_state` (`ESTIMATE_EVIDENCE_BACKED` / `ESTIMATE_PARTIAL_INPUTS` / `PROFITABILITY_UNKNOWN`), `estimated_net_missing_inputs`, `net_profit_input_provenance`, `estimated_net_note`, `disclaimer`. The panel UI must render the estimated-net figure **only** when `estimated_net_profit_state` is an `ESTIMATE_*` value (never when `PROFITABILITY_UNKNOWN`), always alongside the `disclaimer` and a "not a guaranteed/realized result" label, and show `estimated_net_missing_inputs` when partial. It stays visually distinct from, and never overrides, the existing after-ad contribution-margin screen row.

**Not included (unchanged):** registration, auth, entitlements, founder-only gating, pricing-tier display (that is §4 item 6, a separate activation task), Save/Compare/Monitor. No duplicate legal page or acceptance system is created — all four items consume the existing backend + existing components.

**Exact authorization required:** one consolidated Lovable build covering items 1–4 (estimated size **≈8–12 Lovable credits**, in line with prior consolidated FE builds such as BE565 ≤8 cr / the K1 ≤10 cr pattern). **No credits are spent until the founder explicitly authorizes this build.** Acceptance after the build: re-run `fn_terms_acceptance_selftest()` (already green) and a signed-in walkthrough confirming (a) new-member confirm is blocked until acceptance is recorded, (b) the re-acceptance banner clears after one acknowledgement, (c) the profitability panel shows the estimated-net figure + disclaimer for an evidence-backed product and withholds it (UNKNOWN) for an unbound one.
