# L07-B — December Legal-Revision Frontend — Execution-Ready Lovable Prompt
_Strateloq Technologies · prepared 2026-12-15 · ONE consolidated build · estimate ≈ 6–10 Lovable credits · DO NOT run until founder authorizes spend._

> Backend is already prepared and live (mig_492 + mig_493, zero-Lovable). This is the **only** outstanding legal frontend. Reuse existing UI architecture (`LegalLayout`, onboarding components, workspace-access contract). **No cosmetic redesign, no unrelated features, no billing changes.** The four complimentary founding members and their access must be preserved; enforcement stays OFF until after this FE is deployed and verified (activation is a separate one-statement backend step, below).

## Backend already in place (do NOT rebuild)
- `public.terms_policy_version` singleton now has: `current_version='2026-07'`, `current_policy_set='terms+privacy'` (the deployed July Terms), and **staged** `pending_version='2026-12'`, `pending_policy_set='terms+privacy+copyright'`, `enforcement_active=false`.
- `public.fn_record_terms_acceptance(p_version text)` — records `(user_id, terms_version, policy_set, accepted_at)`; rejects `stale_version` (p_version ≠ current_version) and `unauthenticated`; idempotent. Callable by `authenticated`.
- `public.fn_terms_acceptance_current()` → boolean (user accepted the current version).
- `public.fn_terms_reacceptance_required()` → boolean (= `enforcement_active AND NOT fn_terms_acceptance_current()`); INERT while the flag is off. Callable by `authenticated`.
- `public.confirm_membership()` already records the presented version on new confirmations (idempotent backstop).
- `public.fn_member_onboarding_state()` (via `fn_workspace_access()`) now returns a new `access_state` value **`TERMS_REACCEPTANCE_REQUIRED`** when (and only when) `fn_terms_reacceptance_required()` is true, plus fields `terms_reacceptance_required` (bool), `current_terms_version` (text), `current_terms_policy_set` (text). While `enforcement_active=false` the state is never returned.

## Required frontend changes (exact files)

### 1. New route — Copyright & Licensed Content policy at `/copyright`
Create `src/routes/copyright.tsx` modelled exactly on `src/routes/terms.tsx` (reuse `LegalLayout`, `LegalH2`, `LegalDivider` from `@/components/marketing/legal-layout`). `createFileRoute("/copyright")`; head title "Copyright & Licensed Content — Strateloq"; canonical `https://www.strateloq.com/copyright`; `LegalLayout` eyebrow "Legal · Copyright & Licensed Content", title "Copyright & Licensed Content Policy", `lastUpdated="December 2026"`. Body = the **approved policy text** verbatim (do not reword):

1. **Purpose of the platform** — Strateloq provides ecommerce product discovery, market research and independently analysed commercial intelligence to authorized subscribers. Access does not transfer ownership of third-party intellectual property or grant unrestricted rights to reproduce, distribute or commercially exploit third-party content.
2. **Permitted use** — Subscribers may use the research intelligence within Strateloq to support their own product research, business planning, sourcing decisions and commercial assessments, subject to the applicable subscription terms.
3. **Prohibited use** — Unless expressly authorized, subscribers must not: resell, redistribute or commercially sublicense licensed provider data; copy, scrape or systematically extract protected platform content; download or reproduce restricted third-party images or videos; remove copyright notices or source attribution; circumvent platform access controls or content protection measures; share subscription credentials with unauthorized individuals; use third-party content in a manner that infringes intellectual property rights. Nothing in this policy limits rights that cannot lawfully be restricted.
4. **Product research images** — Third-party product images displayed within Strateloq are provided for research and product identification purposes unless expressly identified otherwise. Their availability does not constitute permission to use them in advertising, ecommerce storefronts, promotional materials or other commercial publications. Subscribers must obtain appropriate authorization from the relevant supplier or rights holder before using such images commercially. Where display permission has not been established, Strateloq withholds (suppresses) the content rather than showing it with a label.
5. **Third-party intellectual property** — Third-party trademarks, product images, brand names and other protected materials remain the property of their respective rights holders. Strateloq does not claim ownership of third-party licensed content.
6. **Copyright infringement reporting** — Rights holders who believe content within Strateloq infringes their rights may contact support@strateloq.com. Strateloq will review and take appropriate action, including restricting or removing content where warranted.
7. **Enforcement** — Strateloq reserves the right to restrict, suspend or terminate access in accordance with its Terms of Service where subscribers misuse licensed content, infringe intellectual property rights or circumvent platform protections.

Footer line: "© 2026 Strateloq Technologies. All rights reserved in its own proprietary content, subject to applicable third-party rights." Contact: support@strateloq.com.

### 2. Update `src/routes/terms.tsx` — §9A–9D, version + date
- Change `lastUpdated="July 2026"` → **`lastUpdated="December 2026"`** and (if a version string is shown anywhere) use `2026-12`.
- Replace the single §9 "Intellectual Property" with **§9 Intellectual Property and Licensed Content**, split into sub-clauses (reproduce the approved Copyright policy provisions above — do not invent new terms):
  - **§9A Platform intellectual property** — the two existing §9 paragraphs (platform content/design/trademarks/technology owned by or licensed to Strateloq; no reproduce/distribute/derivative without written permission; user-submitted content remains the user's with a limited operating licence).
  - **§9B Third-party licensed content and provider data** — third-party trademarks, images, brand names and protected materials remain their owners'; Strateloq claims no ownership of licensed content; subscribers must not resell, redistribute or commercially sublicense licensed provider data (Copyright policy §3, §5).
  - **§9C Product research images** — displayed third-party images are for research and product identification only, not a grant for commercial use; obtain rights-holder authorization before commercial use; where display rights are unconfirmed the platform withholds rather than labels (Copyright policy §4).
  - **§9D Prohibited use and copyright reporting** — no scraping/systematic extraction, credential sharing or circumvention of protections; copyright infringement reports to support@strateloq.com (Copyright policy §3, §6).
- Update **§10 Privacy** and **§14 Entire Agreement** to incorporate the Copyright & Licensed Content Policy (at strateloq.com/copyright) by reference, alongside the Privacy Policy.

> The §9A–9D wording above reproduces the **already-approved** Copyright & Licensed Content Policy; the founder confirms the final clause wording before this build runs.

### 3. Copyright links in footers + acceptance interface
- `src/components/marketing/site-footer.tsx` and `src/components/layout/auth-layout.tsx` — add a "Copyright" link to `/copyright` beside the existing Terms / Privacy links (reuse the existing `footerLinkClass`).
- `src/routes/security.tsx` legal-links list — add `{ label: "Copyright & Licensed Content", to: "/copyright" }`.
- `src/routes/sitemap[.]xml.ts` — add `{ path: "/copyright", priority: "0.4" }`.
- `src/components/onboarding/membership-steps.tsx` `MembershipConfirmStep` — in the `ob-terms` checkbox label, add a third link "Copyright & Licensed Content Policy" → `/copyright`, so the sentence reads "I agree to the Strateloq Terms of Service, Privacy Policy and Copyright & Licensed Content Policy for my membership."

### 4. Explicit versioned acceptance wiring
- `src/lib/onboarding/onboarding-api.ts` — add `export async function recordTermsAcceptance(version: string)` calling `supabase.rpc("fn_record_terms_acceptance", { p_version: version })` (reuse the existing `call()` helper; return `{ ok: boolean }`).
- `src/components/onboarding/membership-steps.tsx` `confirm()` — before `confirmMembership()`, call `recordTermsAcceptance(presentedVersion)` where **`presentedVersion` is the exact version string displayed on `/terms`** (source it from the workspace-access `current_terms_version` field, so the submitted version always equals the presented one). Do not infer consent from membership confirmation alone — the explicit checkbox + this explicit versioned submission is the consent act. (The server-side record in `confirm_membership` remains only as an idempotent backstop.)

### 5. Re-acceptance banner (reuse existing patterns)
- `src/lib/access/workspace-access-contract.ts` — add `"TERMS_REACCEPTANCE_REQUIRED"` to the `state` union; decode `terms_reacceptance_required`, `current_terms_version`, `current_terms_policy_set` into `details`.
- `src/lib/onboarding/onboarding-routing.ts` — `onboardingStepFor` returns `null` for `TERMS_REACCEPTANCE_REQUIRED` (it is a workspace-level blocking banner, not an onboarding-flow step); add the value to the type only.
- New `src/components/onboarding/terms-reacceptance-gate.tsx` — a blocking panel (reuse `OnboardingSection`/`StepActions`/`PremiumErrorState` and the `RecheckButton` pattern from `membership-steps.tsx`): shows that the Terms have been updated, links `/terms` + `/copyright`, an acceptance checkbox, and an "Accept updated Terms" button → `recordTermsAcceptance(details.current_terms_version)` → on `ok` re-read workspace access; on failure show the existing error copy.
- `src/components/onboarding/onboarding-guard.tsx` — when `outcome.state === "TERMS_REACCEPTANCE_REQUIRED"`, render `<TermsReacceptanceGate/>` (blocking) instead of the workspace children; render children once access resolves to `READY`.

## Acceptance criteria (verify in preview, then production)
1. `/copyright` renders the approved policy via `LegalLayout`; linked from both footers, the security page, the onboarding checkbox, and the sitemap.
2. `/terms` shows §9A–9D and `lastUpdated="December 2026"`; §10/§14 reference the Copyright policy.
3. Onboarding acceptance checkbox links Terms + Privacy + Copyright; "Confirm membership" stays disabled until it is ticked.
4. Confirming membership writes a `user_terms_acceptance` row whose `terms_version` equals the version shown on `/terms` (explicit submission), with `policy_set` and `accepted_at`.
5. While `enforcement_active=false`: no re-accept banner appears for anyone; all four complimentary founding members keep full workspace access (states unchanged).
6. No change to billing, plans, pricing, navigation or any non-legal surface.

## Publication → verification → activation → rollback sequence
1. **Build + deploy to Lovable preview**; run acceptance criteria 1–6 in preview.
2. **Deploy to production**; re-run acceptance criteria 1–6 in production (enforcement still OFF; nobody is prompted to re-accept).
3. **Activate (ONE backend statement, only after 1–2 verified)** — flips the presented version to December and turns on enforcement together:
   ```sql
   UPDATE public.terms_policy_version
   SET current_version = pending_version,
       current_policy_set = pending_policy_set,
       effective_at = now(),
       enforcement_active = true
   WHERE id;
   ```
4. **Post-activation verification** — a signed-in member who has not accepted `2026-12` is routed to the re-accept banner and blocked from the workspace; accepting records a `2026-12` row and clears the banner; the four complimentary founding members regain full access after re-accepting (expected; coordinated).
5. **Rollback (instant, reversible)** — `UPDATE public.terms_policy_version SET enforcement_active=false WHERE id;` removes the gate immediately (optionally also set `current_version='2026-07', current_policy_set='terms+privacy'`). The FE can be reverted independently in Lovable if required.

## Guardrails
Reuse approved legal text + existing UI architecture; no redesign; no new/unrelated features; no billing, pricing or plan changes; no live billing activation; no fabricated or auto-inferred consent (the explicit checkbox + versioned submission is the consent act); do not touch BE586, mig_491, mig_492, mig_493, Stripe configuration, or any completed GOLD requirement. Preserve tenant/country isolation and founder-only restrictions. Do not activate enforcement before this FE is deployed and verified.
