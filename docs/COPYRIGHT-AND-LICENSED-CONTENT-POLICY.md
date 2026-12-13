# Copyright and Licensed Content Policy

**Strateloq Technologies**

_Approved governance policy — version controlled under L02 (Copyright, Licensed Content and Commercial Compliance). This file is the authoritative source text; the public-facing presentation of this policy is tracked as a genuine gap in the appendix below and is deferred to the L07 legal/onboarding workstream._

---

## 1. Purpose of the platform

Strateloq provides ecommerce product discovery, market research and independently analysed commercial intelligence to authorized subscribers.

Access to the platform does not transfer ownership of third-party intellectual property or grant unrestricted rights to reproduce, distribute or commercially exploit third-party content.

## 2. Permitted use

Subscribers may use the research intelligence available within Strateloq to support their own product research, business planning, sourcing decisions and commercial assessments, subject to the applicable subscription terms.

## 3. Prohibited use

Unless expressly authorized, subscribers must not:

* Resell, redistribute or commercially sublicense licensed provider data.
* Copy, scrape or systematically extract protected platform content.
* Download or reproduce restricted third-party images or videos.
* Remove copyright notices or source attribution.
* Circumvent platform access controls or content protection measures.
* Share subscription credentials with unauthorized individuals.
* Use third-party content in a manner that infringes intellectual property rights.

Nothing in this policy limits rights that cannot lawfully be restricted.

## 4. Product research images

Third-party product images displayed within Strateloq are provided for research and product identification purposes unless expressly identified otherwise.

Their availability does not constitute permission to use them in advertising, ecommerce storefronts, promotional materials or other commercial publications.

Subscribers must obtain appropriate authorization from the relevant supplier or rights holder before using such images commercially.

**Clarification — the platform withholds, it does not merely label.** Where display permission for an image, video or derived result has not been established, Strateloq does not display that content to subscribers at all — it is withheld (suppressed) rather than shown with a research-only label. Content is surfaced to subscribers only where the applicable source is cleared for display; where a source is cleared for internal analysis only (not display), or is not cleared at all, its content and any derived results are withheld from every customer-facing view. "Research and product identification" therefore describes the permitted use of the images that are displayed; it is not a basis for displaying content whose display rights are unconfirmed.

## 5. Third-party intellectual property

Third-party trademarks, product images, brand names and other protected materials remain the property of their respective rights holders.

Strateloq does not claim ownership of third-party licensed content.

## 6. Copyright infringement reporting

Rights holders who believe that content displayed within Strateloq infringes their intellectual property rights may contact:

support@strateloq.com

Strateloq will review reported concerns and take appropriate action, including restricting or removing content where warranted.

## 7. Enforcement

Strateloq reserves the right to restrict, suspend or terminate access in accordance with its Terms of Service where subscribers misuse licensed content, infringe intellectual property rights or circumvent platform protections.

© 2026 Strateloq Technologies. All rights reserved in its own proprietary content, subject to applicable third-party rights.

---

## Appendix A — Implementation status & genuine gaps (L02 inspection, 2026-12-13)

Inspection of production legal pages, repository source and subscriber onboarding against this policy. Only **genuine gaps** are listed; existing mechanisms are recorded so they are not duplicated. This appendix is the single consolidated correction package; nothing in it has been executed (no external publication, no production deployment, no Lovable credits, no provider calls).

### A.1 Already implemented — do NOT duplicate

- **Public legal pages** exist and are routed/sitemapped: `/terms` (Terms of Use, "July 2026"), `/privacy`, `/cookies`, `/security`, `/data-deletion` (frontend `src/routes/*`).
- **Platform IP ownership** clause: Terms §9 (content/design/trademarks/technology owned by or licensed to Strateloq; no reproduce/distribute/derivative without written permission).
- **Anti-copy / resell / unauthorized-access** clause: Terms §6 Acceptable Use ("Reverse-engineer, copy or resell any part of the platform"; "access systems or data you are not authorised to access").
- **Infringement/support contact** `support@strateloq.com` present across footer, Terms §16, Privacy, Security, onboarding.
- **Click-through terms acceptance gate** at membership confirmation (`src/components/onboarding/membership-steps.tsx` — "I agree to the Strateloq Terms of Service and Privacy Policy"; gates "Confirm membership" → `confirmMembership()`).
- **Invitation-only access** enforced (Founding Member programme; onboarding gates `require_business_profile`/`require_billing_profile`/`require_membership_confirmation` in `onboarding_policy`).
- **Privacy/marketing consent** recorded per user (`user_consent`: behavioral_tracking, marketing_emails, in_app_messages, consent_updated_at).
- **Backend rights enforcement** (the substantive protections of §3/§4 are technically enforced, not merely stated): customer-facing readers gate by `catalogue_source_rights` — sources without `analyse_cleared` → `NOT_AUTHORISED`; sources cleared to analyse but not display (`display_derived_cleared=false`) → `DISPLAY_PENDING_RIGHTS` (withheld). Verified in the Assignment W regression (competitor-evidence selftest `UNCLEARED_SOURCE_EXCLUDED`; core reader `NOT_AUTHORISED`/`DISPLAY_PENDING_RIGHTS`).

### A.2 Genuine gaps (actionable; prepared, not executed)

1. **No public-facing Copyright & Licensed Content policy.** Terms §9 is platform-IP-focused; it does not explicitly cover third-party **licensed provider data** (resale/redistribution/sublicense), **research-only product images + source attribution**, **scraping/systematic extraction**, **account-credential sharing**, or a dedicated **copyright infringement reporting** clause. Smallest fix (deferred to L07 legal/onboarding; no Lovable spend now): publish this policy as a `/copyright` (or `/licensed-content`) legal route reusing the existing `LegalLayout`, and/or incorporate it into Terms by reference; add it to the sitemap and footer.
2. **Terms acceptance is not persisted with version + timestamp.** The acceptance checkbox is a client-side gate only; `confirmMembership()` does not record which policy version was accepted or when, and no table holds a per-subscriber terms-acceptance ledger (`user_consent` is privacy/marketing only; `onboarding_policy` is singleton config). Smallest fix (prepared; backend + small FE change, founder-authorized, no spend now): persist `terms_version` + `accepted_at` (+ policy set accepted) at membership confirmation — e.g. a `user_terms_acceptance` record or columns — so acceptance is auditable per the policy version in force.
3. **Acceptance scope wording.** The onboarding acceptance line references Terms + Privacy only. Once the Copyright & Licensed Content policy is published (gap 1), the acceptance line and Terms "Entire Agreement" (§14) should incorporate it so subscribers accept it explicitly.

### A.3 Commercial permission reconciliation (L02.3)

- **Documented permissions recognized (display-cleared):** Kalodata (2026-11-11), CJdropshipping (2026-11-22), PricesAPI (2026-12-11) — `catalogue_source_rights.display_derived_cleared = true`.
- **Dataset-specific restrictions preserved:** DataForSEO / DataForSEO_Merchant `analyse_cleared=true, display_derived_cleared=false` → retained and analysed internally, **withheld** from every customer-facing view (`DISPLAY_PENDING_RIGHTS`). Bright Data restriction preserved operationally: `brightdata_live_calls_enabled=false` (no new acquisition); only derived aggregates (not raw records) are permitted, consistent with the BE375–377 determination. Fully-excluded sources (`analyse_cleared=false`): AliExpress, eBay (×2), FastMoss, Meta Ad Library, Reddit, TikTok → `NOT_AUTHORISED` in readers.
- **Restricted content cannot reach subscribers:** enforced in the canonical customer-facing readers (`fn_ecommerce_product_intelligence_core`, `fn_product_competitor_evidence`, `fn_pricesapi_research_read`, `fn_product_ad_evidence`) via the `catalogue_source_rights` gates above; proven in the Assignment W regression (not re-run here).
- **GPD.01 (rights-safe aggregate competitor display):** can be accepted for the **authorized commercial launch scope without enabling any restricted dataset** — the aggregate competitor/seller/price display is served by display-cleared sources (PricesAPI, CJ, Kalodata, Bright Data derived aggregates), while the DataForSEO/Google display leg remains withheld and is **not a launch dependency**. Remaining genuine blockers for GPD.01 acceptance are the same as for GPD.08/10/11: sufficient cleared-source evidence **breadth** and an explicit founder commercial-acceptance decision. Original acceptance criteria preserved; **no GOLD flip** performed here.

_Governance evidence for L02 recorded in the LIVE MASTER — GOLD tracker (row 36). GOLD remains 11/22; no criterion flipped. No provider calls, Lovable credits, external publication or production deployment were performed._
