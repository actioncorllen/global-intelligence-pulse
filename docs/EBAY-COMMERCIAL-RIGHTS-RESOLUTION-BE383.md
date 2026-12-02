# BE383 — eBay commercial-rights resolution (clause-level self-assessment)

**Executed:** 2026-12-02 · **Continues** BE382 (`4c9edea`, Addendum 154). **Documentary/legal analysis only — no engineering, no acquisition, no provider enquiry, no credits ($0), no rights-flag change.** **GOLD 11/22 unchanged; no gate accepted.**

---

## 1. The eBay response (incident 261202-000014)

**Founder-relayed response (2026-12-02):** eBay Developer Support stated it **cannot approve individual business models, implementation scenarios or retention practices**, and that **developers are responsible for compliance with applicable eBay policies**.

**Verification limitation (honest):** Gmail is de-authorised to this session, so I could **not** independently open the email thread; the response text above is taken from the founder's relay and treated as authoritative. I did not read, and do not claim to have read, the raw message.

**Interpretation (per directive — refusal is neither permission nor prohibition):** eBay has **declined to adjudicate** the specific use. This is **not** a grant and **not** a denial. It transfers the compliance determination to Strateloq as a **self-assessment against the written agreement/policies**, which for a genuinely uncertain commercial use means **a qualified legal opinion is required** — eBay will not supply one. The prior "awaiting eBay" posture is therefore resolved into "**self-assessment / counsel review required**," not into a usable permission.

## 2. Policy review — attempt and limitation

A genuine fetch of the current official sources was attempted this session:
- `developer.ebay.com/join/api-license-agreement`
- `developer.ebay.com/api-docs/static/marketplace-account-deletion.html`
- Browse API data-use / caching docs.

**All four were unreachable** (`developer.ebay.com` is not in this session's network allowlist — permanent in-session block; consistent with the anti-bot/blocked result recorded in BE310/BE311). **No verbatim clause text could be verified this session.** The clause-level classification below therefore relies on (a) the generally-documented structure of the eBay API License Agreement and Browse API data-management rules, and (b) the founder-identified sections **§3.1 (licence scope/permitted use), §4.2 (restrictions), §8.1(d), §8.5, §9** cited in the BE310/BE311 enquiry. **Where the exact wording is determinative, the item is classified AMBIGUOUS — LEGAL REVIEW REQUIRED, and verbatim verification is a flagged dependency** (resolvable by counsel/founder reading the current agreement, or by allowlisting `developer.ebay.com` in a future session).

## 3. State of the retained eBay data (live, read-only — drives the retention assessment)

| Fact | Value |
|---|---|
| Source | `EBAY_BROWSE` (Browse API) |
| Rows retained | **1,992** across **10 markets** |
| Observation span | **2026-09-10 → 2026-11-30** (~81 days; ongoing) |
| Stored **seller identities** | **0** (all `competitor_identity` NULL/empty) |
| Stored **listing URLs** | **0** (`observed_product_url` NULL) |
| Stored **images** | 0 |
| Stored prices | 1,992 (timestamped offer-price observations) |
| `analyse_cleared` | **FALSE** → excluded from every customer-facing count/range/ad/saturation surface (verified by `fn_product_competitor_evidence` rights boundary; eBay SOURCE excluded) |

**Consequences:** the retained data holds **no eBay-user personal data, no named sellers, no verbatim listings, no URLs, no images** — only timestamped price observations. So the **Marketplace Account Deletion / GDPR personal-data** obligation does **not** bite on this stored data (corroborates the prior eBay S-series deletion-compliance finding; not re-done here). The one live question is **retention duration** of price snapshots vs eBay's caching/retention/"no persistent database" rules.

## 4. Clause-level assessment

Legend: **EP** = expressly permitted · **CP** = conditionally permitted · **PR** = prohibited · **AMB** = ambiguous — legal review required. Each row separates **provider term** (eBay agreement), **statutory** (law), and **interpretation**.

| # | Activity | Classification | Basis (provider / statutory / interpretation) |
|---|---|---|---|
| 1 | **Derived country-specific seller & offer counts** shown to subscribers | **AMB** | *Provider:* eBay agreements generally restrict redistributing eBay data to third parties and building competing services (§3.1/§4.2 scope/restrictions — wording unverified). *Interpretation:* whether a purely **derived aggregate count** (no listings/names) escapes "redistribution of eBay data" is unresolved. *Current posture:* excluded (analyse_cleared=false). Not established as permitted. |
| 2 | **Local competitor price ranges** (min–max, derived) shown to subscribers | **AMB** | *Provider:* same redistribution/caching restrictions apply to underlying pricing data. *Interpretation:* a derived min–max range is further from raw data than a verbatim offer, but still derived **from** eBay pricing. Not established. |
| 3 | **Competition / saturation classifications** (bands) shown to subscribers | **AMB** (closest to permissible) | *Interpretation:* most-derived output (computed classifications, no eBay data reproduced) — strongest "independently-derived intelligence, not eBay-data redistribution" argument; still derived from eBay observations. Determinative on the §3.1/§4.2 wording. |
| 4 | **Historical observation retention & monitoring** (~81 days, ongoing) | **AMB — leaning CP-at-most / possibly PR** (the sharpest item) | *Provider:* eBay Browse/API data-management rules impose caching/retention limits and refresh/deletion cadence, and restrict building a **persistent database** of eBay data (§8.1(d)/§8.5 — wording unverified). *Interpretation:* timestamped historical snapshots for **internal** derived analytics differ from caching live data to re-serve, but the "no persistent competing database" restriction may still bite. **This is the prompt compliance item** (see §6). |
| 5 | **Derived intelligence displayed to MULTIPLE authenticated paying subscribers** | **AMB** | *Provider:* eBay data is generally licensed for the **application's own** use, not for redistribution/resale to the application's customers (§3.1 scope). *Interpretation:* multi-tenant distribution of **derived** intelligence to many third parties is the classic restricted use; derived-aggregate form softens but does not clearly escape it. Not established. |
| 6 | **Attribution, caching, deletion, refresh** | **CP (conditions) + statutory N/A-on-this-data** | *Provider:* IF any display were permitted, eBay generally **requires attribution/branding** and **imposes refresh/deletion cadence** — these attach as mandatory **conditions** (CP). *Statutory:* Marketplace Account Deletion / GDPR personal-data deletion — **N/A to the stored data** (0 PII / 0 seller identities / 0 URLs; verified §3). Account-deletion-notification compliance for the integration itself was handled in the prior eBay S-series (not re-done). |

**Explicitly excluded / PR regardless (not ambiguous):** verbatim listing reproduction, named seller identities, listing URLs, and images — **none are stored or displayed** (0 each; verified). These stay excluded under any interpretation.

## 5. Determination (directive §6): can Strateloq lawfully use independently-derived aggregate intelligence without additional written authorization?

**Not established — a qualified legal opinion is required.** eBay's non-adjudication grants no permission, and the agreement's **redistribution, caching/retention, and "no persistent/competing database" provisions plausibly constrain both (a) retaining the observations and (b) redistributing derived intelligence to multiple paying subscribers.** Whether purely-derived aggregates (counts, ranges, saturation; no listings/names/URLs/images) fall **outside** those provisions is a genuine interpretation question whose answer turns on the **exact clause wording that could not be verified this session**. 

Therefore: **Strateloq cannot rely on eBay-sourced data for customer-facing GPD.08/10/11 display on the strength of this response.** The compliant posture is to **keep eBay fully excluded** (no flag change) until a firm legal opinion confirms the derived-aggregate use **and** the retention are permissible. eBay's response does **not** unlock the competitor-evidence publication right; it converts the eBay blocker from "awaiting provider" to "**counsel review required**."

## 6. Prompt retention assessment (directive: assess promptly)

- **Finding:** 1,992 `EBAY_BROWSE` price observations persist ~81 days (2026-09-10 → 2026-11-30), ongoing, with **no automated retention TTL** currently applied. They are **display-excluded** (analyse_cleared=false) and contain **no PII/identities/URLs** (bounded risk), but the eBay **caching/retention clause** (unverified) governs how long such API-sourced price data may be stored.
- **Options (founder/counsel decision — not taken here; no data altered):**
  1. **Retain** — if counsel confirms internal-analytics retention of timestamped derived observations is within the agreement.
  2. **Apply a retention TTL / refresh-delete cadence** — align stored observations to eBay's documented caching window.
  3. **Purge** — delete the observations if counsel finds retention impermissible.
- **No data was deleted or modified** (unilateral deletion would be a founder/counsel decision and could destroy audit evidence; `analyse_cleared=false` already bounds the exposure to retention-only). This is recorded as the **prompt compliance action** for the founder/counsel.

## 7. Unresolved questions added to the legal counsel package (eBay-specific; no duplication)

The existing `docs/GPD01-LEGAL-REVIEW-PACKAGE.md` Part 6 covers only the **Google-upstream / DataForSEO** database-right question. The eBay dimension was **not** previously analysed there. Added to that package (new Part 6-eBay) — **only** the genuinely-unresolved questions, none duplicating the Google-upstream question:
1. **Retention/caching:** does the eBay API License Agreement / Browse API data-management policy permit retaining timestamped price observations for internal derived analytics (and ongoing monitoring), and if so for how long and with what refresh/deletion cadence? Does the "no persistent database of eBay data" restriction apply to a derived-analytics store?
2. **Derived-aggregate display:** does displaying **derived aggregate** statistics (seller counts, price ranges, saturation bands — no listings, names, URLs or images) to **multiple** paying SaaS subscribers constitute prohibited redistribution of eBay data or a prohibited competing use under §§3.1/4.2/8.1(d)/8.5/9?
3. **Attribution:** if any display were permitted, what attribution/branding does eBay require, and is it compatible with the aggregate (verbatim-withheld) presentation?
4. **Verbatim clause verification:** confirm the exact current wording of §§3.1/4.2/8.1(d)/8.5/9 and the Browse API data-management section (unverifiable this session; determinative for items 1–2 and clause rows 1–6 above).

## 8. Records reconciled

- **Rights register / enquiry register** (`docs/GPD01-FINAL-COUNSEL-AND-PROVIDER-DRAFTS.md`): eBay status **SUBMITTED → RESPONDED (2026-12-02): no individual approval; self-assessment / counsel review required**. No flag changed.
- **Legal package** (`docs/GPD01-LEGAL-REVIEW-PACKAGE.md`): new **Part 6-eBay** with the four unresolved questions (§7).
- **Master roadmap:** Addendum 155.
- **LIVE MASTER — GOLD tracker:** units 1.10/1.12/1.13 notes updated (eBay RESPONDED / no approval / AMBIGUOUS — counsel required); **GOLD 11/22 unchanged; no gate accepted.**
- **Build Evidence:** row BE383.

## 9. Exact remaining blockers & recommended compliant path

**Remaining blockers for the eBay competitor-evidence route (GPD.08/10/11 via eBay):**
1. **Counsel opinion** on the eBay §7 questions (retention/caching; derived-aggregate multi-subscriber display; attribution) — eBay will not provide it; a qualified legal interpretation is required. **EXTERNALLY BLOCKED (counsel).**
2. **Verbatim clause verification** of the current eBay agreement (determinative; unverifiable this session).
3. **Retention disposition decision** for the 1,992 observations (retain / TTL / purge) — **founder/counsel.**

**Recommended compliant path forward:**
- **Keep eBay excluded** (analyse_cleared=false, display_cleared=false — unchanged). Do not treat the non-answer as permission.
- **Route the eBay §7 questions to counsel** alongside the existing Google-upstream question (one consolidated package), and **have counsel verify the verbatim clauses**.
- **Resolve retention promptly:** founder/counsel pick retain / TTL / purge; until then the data stays display-excluded (bounded, PII-free).
- **Parallel publication route unchanged:** the **DataForSEO / Google-upstream decision (GPD.01 gate 1)** remains the other, independent path to GPD.06/08/10/11 customer display (its own counsel question, already in the package; reversible release runbook ready). The eBay route is **not** a faster unlock.

**Mandatory safeguards honoured:** eBay integration preserved; customer-display restrictions kept; no rights flag changed; no eBay data acquired or deleted; no duplicate enquiry; no Lovable/credits/provider cost; GPD.01/08/10/11 **not** marked accepted; country/tenant isolation + Product Asset Lock preserved. Next BE id (if needed): BE384.
