# Post-BE661 — Licensing & Commercial Acceptance Action Plan
**Date:** 2026-12-19 · **Author:** engineering · **Status:** for founder review (no correspondence sent; no spend; no restricted activation)
**Preserves:** commit d0b1d01, migrations 510–514, Build Evidence row 662, all verified regression results. No engineering reopened; no BE662 initiated.

This is a zero-cost research + reconciliation + correspondence-preparation deliverable. Every email below is a **DRAFT for founder review** — nothing is sent. No internal budget is disclosed in any draft. All drafts request *affordable startup pricing* and *written commercial permissions*.

> **Access limitation (honest):** the Gmail connector required re-authentication this session, so a live-inbox scan could not be run. The "existing enquiry" status below is reconciled from the authoritative in-repo record (catalogue_source_rights register + logged BE history: BE231–236 DataForSEO/CJ/Kalodata; BE372/373 Bright Data; BE310/311/383 eBay; PA.02 PricesAPI). The four NEW providers (Klarna, Kelkoo, Affiliate.com, GS1) have no register entry and no prior BE — they are genuinely new, no duplicate risk. Before SENDING, do a final inbox dedup once Gmail reconnects.

---

## A. Catalogue discrepancy reconciliation (§3) — RESOLVED
`platform_catalogue`: **326 total / 324 active / 2 withdrawn.** The 325→324 change (BE658→BE661) is explained: **two branded "BASED Complete … Hair + Skincare" US Kalodata entries were withdrawn on 2026-12-17** (brand/IP screening — "BASED" is a brand; generic-only eligibility correctly excludes branded products). Both carry `DISPLAY_DERIVED_CLEARED` but were withdrawn for brand reasons, not a rights failure. **Correct behaviour — not republished** (per instruction: do not restore the count by republishing withdrawn/rights-restricted products). Withdrawn ids: `848a2217-3bb4-4faa-99e4-5179c73d6ec4` (Straight/Wavy, 21:33Z), `9d84d202-7e91-4112-9338-78dcdbfa6de7` (Curly/Coily, 15:40Z).

---

## B. Current provider permission state (register snapshot) + existing-enquiry status
| Provider | analyse | display (derived) | candidate | Existing enquiry? | Net for launch |
|---|---|---|---|---|---|
| KALODATA | ✓ | ✓ (research-display, email 2026-11-11) | — | DONE (BE233) — do not repeat | Powers the 321/324 published catalogue; raw resale prohibited |
| PRICESAPI | ✓ | ✓ (PA.02 APPROVED commercial SaaS) | — | DONE (PA.02) | Independent retail price/seller; activation pinned 7 Jan ($49/mo) |
| BRIGHTDATA | ✓ | ✓ (BE372/373) | — | DONE | Additional MI provider; conditional dataset restrictions |
| CJ | ✓ | ✓ (authenticated research-display) | ✓ | DONE (BE234/235) | Supplier/variant/price; supplier pathway |
| DATAFORSEO_CLICKSTREAM | ✓ | ✗ (display unconfirmed) | — | **Clickstream display-rights NOT yet specifically confirmed** | **Independent (non-Google) demand — key GPD.06 filler** |
| DATAFORSEO_MERCHANT / _AMAZON_* / _TRENDS | ✓ | ✗ | — | DONE general enquiry (BE234/235) | Google-derived routes stay withheld pending GPD.01 |
| ALIEXPRESS | ✗ | ✗ | ✓ | DONE (BE366) | Supplier candidate, fail-closed |
| eBay / Meta / TikTok / Reddit / FastMoss | ✗ | ✗ | — | eBay DONE (BE310/311/383) | Not cleared; optional/excluded |
| **Klarna APP** | — | — | — | **NONE — new** | Cross-market identity + price + demand (12 mkts) |
| **Kelkoo** | — | — | — | **NONE — new** | EU price-comparison merchant feeds (GTIN/EAN) |
| **Affiliate.com** | — | — | — | **NONE — new** | Merchant product feeds (GTIN/price/merchant) |
| **GS1** | — | — | — | **NONE — new** | Authoritative GTIN/EAN/UPC verification |

---

## C. §1 Independent demand / consumer-intelligence alternatives (do NOT assume Google-derived DataForSEO is the only path)
Prioritised by leverage (how many GOLD gaps one relationship closes) and rights-cleanliness:

1. **DataForSEO Clickstream (independent)** — *highest-leverage, lowest-friction.* The pure `keywords_data/clickstream_data/bulk_search_volume` + `global_search_volume` endpoints are DataForSEO's **proprietary clickstream panel** data, explicitly positioned as "an alternative to search volume from Google Ads" (public navigation/clickstream data, not Google IP). Already `analyse_cleared=true` in the register and wired via the governed `dataforseo-execute` chokepoint. **It does NOT inherit the Google-derived rights blocker.** Outstanding item is narrow: written confirmation that *derived* clickstream search-volume may be **displayed** (derived form) to paying SaaS subscribers. Fills **GPD.06** (independent search demand) and supports GPD.08/11 directionally. *Must use the pure clickstream endpoint, NOT the blended `dataforseo_search_volume` which mixes Bing/Google.*
2. **Klarna Agentic Product Protocol** — *highest multi-requirement leverage.* Open standard + restricted hosted API (contact `agenticproductprotocol@klarna.com`); ~100M products / ~400M price points across 12 markets; exposes product IDs + merchant offers + free-text product search. Resolves **cross-market product identity (§2)** + independent price/offer intelligence (GPD.10) + demand signal in ONE relationship. Licensing terms undocumented → confirm directly.
3. **PricesAPI (already APPROVED)** — independent retail price + seller observations; activation pinned 7 Jan. Fills GPD.10 (OBSERVED local price) on activation; no new enquiry needed.
4. **Bright Data (already cleared, conditional)** — additional independent MI; use within recorded dataset restrictions.
5. **Kelkoo / Affiliate.com merchant feeds** — EU/global price-comparison & affiliate product feeds carry GTIN/EAN/brand/MPN + merchant offers; secondary price/identity breadth and a supplementary independent competition signal.

**Determination:** independent demand (GPD.06) is reachable *now* via DataForSEO **Clickstream** pending only a display-rights confirmation + spend authorization — materially cleaner than the Google-derived route. Klarna APP is the single best multi-GOLD lever (identity + price + demand + cross-market).

---

## D. §2 Most economical authoritative-identity source (GTIN/EAN/UPC, MPN, model, country-specific merchant listing identity)
Goal: resolve verified cross-market product identity so EXACT_PRODUCT (not CLOSE_COMPARABLE) is possible — reusing the EXISTING identity engine (`fn_resolve_supplier_identity`); **no new identity engine**.

| Source | Supplies | Multi-GOLD reach | Economy | Recommendation |
|---|---|---|---|---|
| **Klarna APP** | Cross-merchant product IDs + offers across 12 markets | Identity (§2/GPD.16/17) + price (GPD.10) + demand | Single relationship, open standard | **PRIMARY — pursue first** |
| **GS1 (Verified by GS1 / Registry)** | Authoritative GTIN/EAN/UPC → brand/product | Identity authority (the registrar of record) | Federated by country MO; verification API | **AUTHORITATIVE BACKSTOP** where absolute GTIN authority is required |
| **DataForSEO Merchant/Amazon** | GTIN/ASIN/MPN on matched listings | Identity + merchant listings + price | Already partly integrated | Use for Amazon/non-Google identity; Google-Shopping side stays rights-gated |
| **Kelkoo / Affiliate.com feeds** | GTIN/EAN/brand/MPN in merchant product feeds | Identity + price + merchant listing | Often free to publishers | EU-market fallback / breadth |

**Determination:** one relationship — **Klarna APP** — most economically resolves multiple outstanding requirements (cross-market identity + price + demand); **GS1** is the authoritative GTIN verification backstop. Pursue Klarna first; hold GS1 for where authority is strictly required.

---

## E. New correspondence — DRAFTS for founder review (NOT sent; no budget disclosed)

### E1 — Klarna Agentic Product Protocol → agenticproductprotocol@klarna.com
> Subject: Agentic Product Protocol — commercial API access & licensing for an early-stage product-intelligence SaaS
>
> Hello Klarna APP team,
> We operate an invitation-only product-discovery SaaS and are evaluating the Agentic Product Protocol as a source of cross-market product identity and merchant-offer intelligence for our subscribers. Could you share: (1) how to obtain hosted-API access for commercial use; (2) written confirmation of the commercial permissions — specifically whether derived product/offer/price intelligence may be displayed to our paying subscribers, and any attribution requirements; (3) market and category coverage; and (4) startup-friendly pricing options for an early-stage company. We are happy to complete any partner onboarding. Thank you.

### E2 — DataForSEO (Clickstream display-rights clarification) → support@dataforseo.com
> Subject: Clickstream Search Volume — written confirmation of display rights for derived data (existing account)
>
> Hello DataForSEO team,
> On our existing account we use the Keywords Data → Clickstream Data endpoints (bulk_search_volume, global_search_volume). Please confirm in writing whether we may display *derived* clickstream-based search-volume intelligence (aggregated/derived form, not raw redistribution) to our paying SaaS subscribers, and any attribution or caching conditions. We want to be certain this clickstream-sourced data is treated distinctly from Google-Ads-sourced volume. Could you also confirm any startup-friendly pricing for sustained use? Thank you.
> *(Founder note: this is a NARROW clarification on Clickstream display rights — distinct from the earlier general DataForSEO/Merchant enquiry. Send as a new thread or append to the existing DataForSEO thread at your discretion.)*

### E3 — Kelkoo → commercial/partnerships contact (confirm address on send)
> Subject: Commercial access to Kelkoo price-comparison / merchant product data for a product-intelligence SaaS
>
> Hello Kelkoo team,
> We are an early-stage product-discovery SaaS evaluating Kelkoo as a source of independent price-comparison and merchant product data (including product identifiers such as GTIN/EAN and brand/MPN). Could you share available commercial API/feed products, the written permissions for displaying derived price/merchant intelligence to our paying subscribers, market coverage, and startup-friendly pricing? Thank you.

### E4 — Affiliate.com → publisher/partnerships contact (confirm address on send)
> Subject: Publisher access to merchant product feeds (product identifiers + pricing) for a product-intelligence SaaS
>
> Hello,
> We operate an early-stage product-discovery SaaS and would like to evaluate your merchant product feeds as a source of product identifiers (GTIN/EAN/MPN/model), pricing and merchant-offer data. Please advise how to open a publisher/commercial account, the permitted commercial use (including displaying derived intelligence to our paying subscribers), coverage, and any startup-friendly terms. Thank you.

### E5 — GS1 → membership/data-licensing contact (your national GS1 MO, e.g. GS1 UK)
> Subject: Verified by GS1 / GS1 Registry — product-identity verification access & startup licensing
>
> Hello GS1 team,
> We are an early-stage product-discovery SaaS and would like to use authoritative GTIN/EAN/UPC verification (e.g. Verified by GS1 / the GS1 Registry Platform) to confirm product identity across markets. Could you share how to obtain API/data-licensing access for this verification use, the written terms for displaying the resulting verified identity to our paying subscribers, coverage, and startup-friendly pricing? Thank you.

*(All five are drafts; none sent. Founder to confirm recipient addresses for Kelkoo/Affiliate.com/GS1 MO before sending, and to do a final Gmail dedup once the connector is re-authenticated.)*

---

## F. §4 GOLD outstanding-criteria → external-dependency → provider → permission → founder action (11 open units; 11/22 ACCEPTED preserved, no flips)
| GPD | Engineering done | Remaining evidence | External dependency | Provider that resolves it | Commercial permission needed | Founder action |
|---|---|---|---|---|---|---|
| **01** Provider/rights matrix | Register + per-source gating live | Deployed-scope rights acceptance | Written provider permissions | Per-source (see B) | Scoped display permissions | Approve scope; authorise E1–E5 sends |
| **06** Search demand | Engine + governed executor + storage | Independent demand at breadth, displayable | Clickstream display rights + spend auth | **DataForSEO Clickstream** (independent) | Derived-display confirmation | Approve E2 + a bounded spend when ready |
| **07** Social (optional) | Kalodata social observations + preview | Original search/social breadth | Optional scope decision | Kalodata (cleared) | — (cleared) | Decide launch scope (optional) |
| **08** Competition/saturation | Mechanism complete (BE568); scoring integrity hardened (mig_513) | Commercial breadth across catalogue | Independent competition evidence | DataForSEO Clickstream/Merchant, Kelkoo | Derived-display confirmation | Approve providers/spend |
| **09** Advertiser presence (optional) | Mechanism proven on genuine observations | Optional scope | Optional | Meta Ad Library / cleared source | Display rights (optional) | Decide launch scope (optional) |
| **10** Independent local price | Mechanism complete (BE568) | OBSERVED price breadth | Activation + display | **PricesAPI (APPROVED)**; Klarna APP | Already approved (PricesAPI) | Authorise PricesAPI activation (7 Jan) |
| **11** Comparison coverage/confidence | Mechanism complete (BE568) | Coverage/confidence breadth | Depends on 06/08/10 inputs | Same as 06/08/10 | Same | Flows from 06/08/10 |
| **16** Exact-SKU supplier identity | Supplier engine + identity engine live | Verified authoritative cross-market identity | GTIN/MPN/cross-market id source | **Klarna APP** / GS1 / CJ | Identity-data licensing | Authorise E1/E5 |
| **17** ESTIMATED net profitability | Profitability engine live | Verified landed economics at breadth | Supplier economics breadth | CJ / AliExpress (cleared/candidate) | — (cleared) | Reuse; no new permission |
| **19** Research journey | Revised journey accepted (6/6, 24 Nov); backend live | Original supplier-positive journey breadth | Depends on 16 identity | Klarna APP / GS1 / CJ | Identity-data licensing | Flows from 16 |
| **22** 2×5 benchmark | Revised benchmark accepted | Original 10×6 breadth | Depends on 06/08/10/11 breadth | Same as 06/08/10/11 | Same | Flows from demand/competition breadth |

**Reading:** every open unit is gated by **external licensing/rights/activation or an optional-scope decision**, not by missing engineering. Technical completion is recorded (Build Evidence) and is NOT treated as commercial acceptance. GOLD remains **11/22**; no flag flipped, no completed unit reopened.

---

## G. Consolidated action plan (founder decisions required)
1. **Authorise the five correspondence sends (E1–E5)** after a final Gmail dedup — Klarna APP (primary), DataForSEO Clickstream display-rights, Kelkoo, Affiliate.com, GS1. No budget disclosed; each requests startup pricing + written permissions.
2. **GPD.06 fast path:** the independent search-demand gap is reachable via DataForSEO **Clickstream** (independent of Google) — needs only (a) a written display-rights confirmation (E2) and (b) a bounded spend authorization when you choose. This is the single highest-value, lowest-friction unblock and does NOT require resolving the Google-derived (GPD.01) question.
3. **Identity (§2/GPD.16/19):** pursue **Klarna APP** first (one relationship → cross-market identity + price + demand); hold **GS1** as the authoritative GTIN backstop. Do not force CLOSE_COMPARABLE → EXACT; bind only when the existing identity engine accepts a shared authoritative identifier.
4. **PricesAPI (GPD.10):** already commercially approved; activate on 7 Jan under separate authorization.
5. **Preserve:** 7-Jan Lovable FE package + founder browser acceptance; deferred Commercial Validation & Growth Intelligence Engine, AI website builder, Vella/Onxen/Kimi K3/Nightlight benchmarks, founder-controlled sourcing/storefronts/Creative Studio/campaigns/profitability intelligence, EXT.01–EXT.08 — all PINNED / NOT STARTED.
6. **Controls:** invitation-only registration, consent enforcement, paid subscriptions disabled, founder-only commercial creation — all enforced. No expenditure, no restricted-data activation, no premature launch. **$0 spent on this assignment.**

---

## CORRECTION (post-founder reconciliation, 2026-12-19) — prior enquiries DO exist; E1–E5 NOT sent

**This supersedes section B's "NONE — new" determinations and the E1–E5 "no prior enquiry" framing.** The founder has confirmed that absence from the rights register does NOT establish absence of correspondence, and that enquiries to these providers were already submitted. The earlier conclusion was wrong. **E1–E5 are NOT sent and must not be — they would be duplicates.**

### Access limitation (precise dependency — not an assumption of "no correspondence")
To read the actual enquiries/replies I need mailbox access, and **both authorized paths are currently blocked in this session**:
- **Gmail connector** (holds the DataForSEO enquiry, Gmail msg id `1a280c9f0ef98c43`, and any other Gmail-account threads): returns "needs you to sign in again" — OAuth re-authentication required; I cannot initiate OAuth. Affects BOTH connected Gmail accounts.
- **Strateloq Hostinger business mailbox `support@strateloq.com`** (holds Klarna + Affiliate.com sends, and likely the Kelkoo form confirmation + GS1 threads): the Hostinger connector is provisioning-only (cannot read messages); reading requires the Hostinger Mail API at **`api.mail.hostinger.com`**, which is **NOT on this session's network allowlist** (verified: proxy `CONNECT tunnel failed, 403`). Reading it would also require a Mail API token (`mail_api-tokens_create`).

I therefore report the register below from the founder's authoritative statements + the in-repo rights register + logged BE history, with **reply content / confirmed-permission fields marked PENDING MAILBOX READ** where I cannot yet read the provider's reply. I have **not** assumed any permission is absent.

### §6 Provider correspondence register
| Provider | Original enquiry date | Recipient | Existing reference | Latest response | Confirmed commercial permissions | Outstanding permissions | GOLD supported | Required next action |
|---|---|---|---|---|---|---|---|---|
| **DataForSEO Clickstream** (priority 1) | 2026-12-16 | legal@dataforseo.com (cc info@dataforseo.com) | Gmail msg id `1a280c9f0ef98c43` | **PENDING READ** (Gmail re-auth) | PENDING READ — register shows analyse_cleared=true; display-derived NOT yet confirmed | Derived-display to paying subscribers; historical retention; AI-assisted inference; per-country research; permitted identifiers/merchant obs; upstream provenance confirmation (independent clickstream, non-Google) | GPD.06 (+08/11 directional) | Read reply once Gmail re-auth'd; classify the 7 permission types; do NOT resend |
| **Klarna APP** (priority 2) | 2026-12-16 | agenticproductprotocol@klarna.com (from `support@strateloq.com`) | Strateloq business mailbox | **PENDING READ** (Hostinger Mail API blocked) | PENDING READ — not in register | API access; commercial analysis + derived display; product-ID/offer/price use; per-country; retention; AI inference | §2 identity, GPD.10, GPD.16/19 | Read reply via Hostinger mailbox once reachable; do NOT resend |
| **Affiliate.com** | (date PENDING READ) | support@affiliate.com (from `support@strateloq.com`) | Strateloq business mailbox | **PENDING READ** (Hostinger Mail API blocked) | PENDING READ — not in register | Publisher/commercial account; product-feed display; identifiers (GTIN/EAN/MPN); retention | §2 identity, GPD.10 (complementary) | Read reply once mailbox reachable; do NOT resend |
| **Kelkoo** | (date PENDING READ) | official contact form (confirmation received) | Form submission confirmation | **PENDING READ** (Hostinger Mail API blocked) | PENDING READ — not in register | API/feed access; derived price/merchant display; identifiers; per-market; retention | GPD.10/08/11 (complementary) | Read confirmation + any reply; do NOT resubmit |
| **GS1 (IE + UK)** | (date PENDING READ) | GS1 Ireland + GS1 UK | prior correspondence initiated | **PENDING READ** (mailbox blocked) | PENDING READ — not in register | Verified-by-GS1 / Registry access; GTIN/EAN/UPC verification licensing; display terms; coverage | §2 identity authority (backstop) | Reconcile existing IE+UK threads BEFORE any further outreach; do NOT duplicate |
| Kalodata | 2026-11-11 (reply recovered) | Andrew Lin / Kalodata | Register + BE233 (Gmail link in matrix doc) | RECEIVED (documented) | analyse ✓; derived + raw research-display ✓; Product-Rank main images in authenticated research ✓; caching/proxy ✓ | raw resale PROHIBITED; creative/storefront/ad reuse NOT covered | GPD.02 (ACCEPTED); powers 321/324 catalogue | None — do not re-enquire |
| PricesAPI | (PA.02) | PricesAPI | Register (PA.02 APPROVED) | RECEIVED | Commercial SaaS integration ✓; analyse ✓; display-derived ✓ | Activation pinned 7 Jan (separate authorization) | GPD.10 | Activate 7 Jan; no new enquiry |
| CJ | BE234/235 | CJ | Register + BE234/235 | RECEIVED | analyse ✓; authenticated research-display of derived supplier/variant/price ✓; candidate ✓ | raw redistribution / image display not cleared | GPD.16/17/19 supplier side | Reuse; no new enquiry |
| Bright Data | BE372/373 | Bright Data | Register + BE372/373 | RECEIVED (conditional) | analyse ✓; display-derived ✓ (within dataset restrictions) | restricted datasets excluded | GPD.08/10/11 | Reuse within restrictions; no new enquiry |
| DataForSEO (Google routes: Merchant/Trends/Amazon) | BE234/235 | DataForSEO | Register + BE234/235 | RECEIVED | analyse ✓ | customer-facing display of Google-derived data WITHHELD pending GPD.01 | GPD.01/06/08/10/11 (Google-derived portion) | Hold pending GPD.01 rights decision; do not display Google-derived customer-facing |
| eBay | BE310/311/383 | eBay | BE310/311/383 | RECEIVED | — (not cleared) | display/redistribution not cleared | optional marketplace | Reuse record; no new enquiry |

### §3/§4 catalogue net-change — corrected & complete
`platform_catalogue` published timeline: 2026-12-06 ×1, 12-13 ×4, 12-16 ×97, 12-17 ×224 = **326 total** (constant). Both branded "BASED Complete … Hair + Skincare" US Kalodata entries were published 12-16 and withdrawn 12-17 — **15:40Z** (Curly/Coily, `9d84d202`) and **21:33Z** (Straight/Wavy, `848a2217`). The reported **325→324 net −1** is the SECOND withdrawal (21:33Z): BE658's 325 snapshot sat after the first BASED withdrawal (15:40Z) and before the second; the second took active 325→324. **Total 326 unchanged; no product added to mask the change; nothing unexplained.** Not republished (brand/IP exclusion correct).

### Correct capability notes (per founder §3)
- DataForSEO **independent Clickstream** may support GPD.06 without Google Ads volumes — **subject to verified provenance + commercial display permission** (to be confirmed from the 16 Dec reply, not assumed).
- Klarna merchant offers / product IDs / prices / availability may support **product identity + competition intelligence** — but **merchant offers / catalogue popularity are NOT independent search-demand volume** and will not be classified as such unless Klarna explicitly supplies search-demand evidence.
- GS1 does **not** provide exact product matching without the necessary product identifiers + catalogue coverage — treated as an identity-verification authority, not a matcher.

### Follow-up correspondence — prepared only where genuinely necessary
No follow-ups are justified yet: every provider has an open enquiry whose reply has not been read this session. The only genuinely-necessary next step is to **read the existing replies** once a mailbox is reachable, then classify granted vs outstanding permissions and prepare targeted follow-ups ONLY for specific unanswered downstream rights. No duplicate enquiries prepared or sent.
