# BE671 — Option C: Premium Public Landing-Page Redesign — Implementation Plan (for founder authorization)

**Status:** DELIVERED + DEPLOYED (2026-12-21) — built in **8.3 credits** (ceiling 10), Lovable commit `9c09cb4`, published; 1,295 tests + build pass. Awaiting founder visual sign-off. See §8.
**Date:** 2026-12-21 · **Project:** Pulse Implementation (`12db6c84-161b-4c23-aac4-e19e8cd24ab1`), workspace Strateoq Technologies.
**Budget:** Target **≤10 Lovable credits** (consolidated single assignment). Remaining H.02 workspace balance ~30.6 of 50.
**Scope boundary:** PUBLIC landing page only. **Do NOT** redesign the authenticated workspace, auth, application workflow, legal pages or backend.

---

## 1. Objective
Replace the current public landing with a premium, product-led page that reflects **Strateloq Technologies' current focus: dropshipping & ecommerce product intelligence** — removing the outdated multi-merchant positioning. The page must drive **founding-member application** conversions and match leading international SaaS design quality.

## 2. Reuse-first (no duplicate work)
- The live landing is `src/.../design3-homepage.tsx` (light `.marketing-design-3` theme), with FAQ/Trust inline and Strateloq branding already live (header logo, favicon). The standalone legacy `faq.tsx` / `trust-transparency.tsx` ("Pulse") are unused and must stay untouched.
- **Preserve:** official Strateloq branding/logo, the existing authentication, the application/onboarding workflow, all legal pages, and the entire backend. Reuse existing marketing primitives, fonts and the `.marketing-design-3` token layer where possible; only extend tokens for the new palette.
- The current landing was extracted in full earlier (desktop + mobile screenshots, copy, design system, nav) — reuse that as the "before" reference; no re-extraction needed.

## 3. Design requirements (founder-specified)
- **Visual identity:** premium **ivory** base, **deep indigo** and **violet** accents. Elegant, high-contrast, generous whitespace; subtle depth (not flat, not noisy).
- **Headline:** **"Discover the right product in the right market."**
- **Product-led hero** featuring Strateloq's **actual** intelligence capabilities (not generic stock); a credible product/intelligence visual.
- **Capability showcase sections:** product discovery · demand · competition · profitability · supplier risk · international expansion · monitoring. Each a concise, benefit-led block with an authentic intelligence snapshot.
- **Evidence integrity:** use **genuine authorized product evidence** (e.g. market/category context the platform truly produces) **or clearly labelled demonstrations** ("Illustrative"). Never imply unverified metrics; no exact-product claims the backend can't support; respect commercial-display rights (no withheld marketplace images, no unauthorized logos).
- **Conversion journey:** a strong **founding-member application** path (invitation-only framing) — primary CTA "Apply for early access" / "Apply to join", with a focused application entry. **No open self-serve registration, no live subscription/billing activation, no advertising of unfinished services.**
- **Responsive:** polished desktop, tablet and mobile; no horizontal overflow; mobile-first CTAs.
- **Performance / a11y / SEO:** fast LCP (optimized hero asset, no layout shift), semantic landmarks, labelled controls, sufficient contrast on ivory, meta title/description + Open Graph, single H1 (the headline).

## 4. Consolidated Lovable assignment (ONE pass) — draft prompt
> Redesign ONLY the public landing page (`design3-homepage.tsx` and its sections) as a premium product-led page for **Strateloq Technologies — dropshipping & ecommerce product intelligence**. Do NOT touch the authenticated workspace, auth, onboarding workflow, legal pages or backend. Preserve the official Strateloq branding/logo.
> **Palette:** ivory base with deep-indigo + violet accents (extend the `.marketing-design-3` tokens; keep contrast AA+). **H1:** "Discover the right product in the right market." **Hero:** product-led, featuring real Strateloq intelligence (a credible product-discovery/market snapshot), primary CTA "Apply for early access" (founding-member application; invitation-only framing — NO open registration, NO subscription/billing, NO ads for unfinished features).
> **Sections** (benefit-led, each with an authentic or clearly-labelled "Illustrative" intelligence snapshot): product discovery · demand · competition · profitability · supplier risk · international expansion · monitoring. Keep copy tight and premium.
> **Quality:** leading-SaaS polish; responsive desktop/tablet/mobile (no overflow); strong LCP (optimized hero, no CLS); semantic HTML, labelled controls, AA contrast on ivory; SEO meta title/description + Open Graph, single H1.
> **Evidence integrity:** genuine authorized evidence or clearly labelled demos only; no unverified metrics, no exact-product claims, no withheld/unauthorized images or logos. Run build + tests green.

## 5. Credit estimate & expenditure
| Line | Credits |
|---|---|
| Consolidated initial build (single landing redesign, reuse tokens/branding) | ~6–8 |
| One consolidated refinement (polish, responsive, perf/a11y/SEO fixes) | ~2–3 |
| **Target total** | **~8–10 (ceiling 10)** |
Discipline (same as H.02): one build message + at most one consolidated refinement; non-chargeable acceptance checks (get_diff / build / tests); checkpoint credit usage; **stop-and-report at 10**. If premium custom illustration/animation genuinely pushes past 10, I stop and report the exact additional need before spending — no silent overrun.

## 6. Acceptance
Build + typecheck + test suite green; get_diff review confirms landing-only scope (no workspace/auth/legal/backend change); responsive + perf/a11y/SEO verified in the diff; founder visual sign-off in production (authenticated session not required — it's the public page).

## 7. After Option C
Continue the approved roadmap: **FINISH → EXTEND → CONNECT → COMMERCIALLY VALIDATE**, reusing the existing AI website builder, Creative Studio and campaign infrastructure. No duplicate development, no unauthorized purchases, no live billing activation.

**Awaiting founder authorization to dispatch.**

---

## 8. Delivery record (2026-12-21)
- **Dispatched + deployed** one comprehensive assignment. **Cost 8.3 Lovable credits** (ceiling 10; 1.7 headroom). Lovable commit `9c09cb4`; `is_published: true`, status ready. H.02 workspace cumulative now ~27.7 of 50.
- **Files (landing-only):** `design3-homepage.tsx` (restructured), new `landing-snapshots.tsx` + test, `site-header.tsx` (nav/CTA), `routes/index.tsx`, `styles.css` (+310 ivory/indigo/violet tokens). No workspace/auth/legal/backend change.
- **Delivered:** premium ivory + deep-indigo + violet, serif display; exact H1 "Discover the right product in the right market."; product-led hero with an ILLUSTRATIVE "Market fit snapshot"; 7 benefit-led capability sections (profitability is a live 3-slider what-if); evidence-labelling section (observed/estimated/hypothetical/unknown); founding-member panel; rewritten FAQ; SEO title/description/OG; single H1; responsive desktop/tablet/mobile (agent-verified, no overflow). Logo preserved. Removed the outdated agency/creator/coach/local-business positioning, the launch-date messaging and the demo modal (files kept, unused).
- **Compliance:** every snapshot is clearly tagged "Illustrative — not real product data"; no product images, logos, testimonials, customer numbers or verified-profit claims. The illustrative honesty language mirrors the real platform (e.g. "Exact product: None / insufficient coverage", "Hypothetical… never realised profit"). The existing founding-member application flow and `/auth` are preserved and opened by the CTAs (not submitted).
- **Notes for founder review:** (1) all snapshot figures are invented/labelled demos — genuine authorized evidence can be swapped into any snapshot on request (subject to a rights check: display-cleared sources only, no merchant identities, no exact-product claims); (2) the section copy + FAQ are drafted — please sanity-check claims against current capabilities; (3) the shared header's new nav (Product / How access works / Evidence / FAQ) also renders on legal pages, linking back to the landing anchors via the absolute base path (not broken). Loading speed not independently measured (hero has no image).
- **Acceptance:** founder visual sign-off in production (public page — no auth needed). After acceptance → Finish → Extend → Connect → Commercially Validate (reuse AI website builder, premium product imagery, Creative Studio).
