# BE381 — Final competitor-identity integrity & publication-rights resolution

**Executed:** 2026-12-02 · **Continues** BE380 (`7778540`, mig_402, Addendum 152) · **Migration** `mig_403` (prod version `20261202200000`). **Existing evidence only — no new acquisition, no provider call, no paid credit ($0), no Lovable, no rights-flag change.** **GOLD 11/22 unchanged; no GPD gate closed.**

---

## A. International product-identity integrity

### A.1–A.3 Marketplace channel vs individual merchant vs unidentified listing
BE380 still counted the one IE "exact seller" — competitor_identity **`eBay`** — as a verified distinct seller. eBay is a **marketplace channel**, not an individual merchant. Fixed via a shared, auditable classifier (`fn_competitor_identity_class(identity, kind)`, reused by both readers):

- **VERIFIED_MERCHANT** — `competitor_kind='MARKETPLACE_SELLER'` AND the identity is neither a marketplace platform nor a placeholder (e.g. "SONGMICS Official Store").
- **MARKETPLACE_CHANNEL** — a known marketplace platform name (ebay, amazon, aliexpress, etsy, walmart, otto, kaufland, allegro, cdiscount, bol, fnac, shopee, lazada, rakuten, mercadolibre, idealo, kelkoo, google shopping, …). Preserved **separately** as `marketplace_channels` + `marketplace_channel_count`; **never** counted as a distinct merchant.
- **UNIDENTIFIED** — placeholders (`listing`, `unnamed offer`, empty/NULL) **and** any keyword-discovered listing without a resolved seller (`competitor_kind<>'MARKETPLACE_SELLER'`). Reported as `unidentified_listings`; never a seller.

Applied in **both** `fn_product_competitor_evidence` (names preserved internally) and the customer-facing `fn_pmc_monday_block` (counts only, no channel names, to keep verbatim identities withheld). Classifier unit-checked: `eBay`→CHANNEL, `Amazon.de`→CHANNEL, `listing`→UNIDENTIFIED, title-derived CATEGORY_LISTING→UNIDENTIFIED, "SONGMICS Official Store"→MERCHANT, "Googly Eyes Ltd"→MERCHANT (no false `google` match).

### A.4–A.5 German observations re-examined with German terminology
All 40 DE observations re-read with German product terms (Tür, Schuh, häng-/Hängeorganizer, Tasche, Organizer). **Every non-empty DE title is a Schuhschrank (shoe cabinet) or Schuhregal (shoe rack)**; the five with "Türen"/"Klapptüren" denote the **cabinet's own hinged doors**, not over-door mounting; **none** is an over-door hanging organizer. So DE 0-exact is a **genuine product-class mismatch, proven in German** — NOT a foreign-language token artefact. Because **no** German over-door organizer was missed, cross-language token-synonym normalization is **not a demonstrated-missing capability** and was deliberately **not** added (A.6 — implement only demonstrated normalization). (Observation for a future acquisition: the German keyword surfaced furniture "Schuhschrank/Schuhregal" rather than "Türhängeorganizer" — a discovery-relevance point, not a matching defect.)

### A.6–A.8 Irish exact-product reclassification
The three IE over-door organiser observations (recovered by BE380's spelling normalization) carried sufficient **product identity** (titles: "AUAUY Over the Door Shoe Storage Organiser…", "Over the Door Organiser for Shoes…", "Cruise Cabin Over Door Organiser for Shoes…") and intact **provenance** (source BRIGHTDATA_ECOMMERCE, country IE, `observed_at` 2026-12-02 05:08Z). They were safely reclassified `CLOSE_COMPARABLE → EXACT_PRODUCT`, **preserving `observed_at`, source, country, competitor_identity and `competitor_kind`=CATEGORY_LISTING** (seller NOT resolved). They count as **exact-product observations, not verified merchants**. (They carry no `competitor_ref`, no `observed_product_url`, no price — so they add no local-price evidence and no merchant.)

### Verified honest picture (IE, after BE381)
| Group | observed_offers | verified_distinct_merchants | marketplace_channels | unidentified_listings |
|---|---|---|---|---|
| EXACT_PRODUCT (priced, EUR) | 1 | **0** | **["eBay"]** | 0 |
| EXACT_PRODUCT (reclassified, unpriced) | 3 | **0** | [] | 3 |
| CLOSE_COMPARABLE | 36 | **0** | [] | 36 |

**IE exact-product observations = 4; verified distinct merchants = 0; marketplace channels = 1 (eBay); exact local price = €10.07 (attributed to the eBay channel).** GB 0-exact / DE 0-exact remain genuine mismatches (racks / cabinets). This is stricter and more honest than BE380's "IE exact seller floor = 1."

## B. Publication-rights resolution (no duplicate; nothing sent)

The existing eBay **written-display-authorization** enquiry (BE310/BE311, Addendum 82) is retrieved, verified, and **reused** — no duplicate created.

- **Status: UNSENT.** Recorded status "Actually sent: NONE" (no authenticated send channel). Gmail is de-authorised to this session, so I cannot re-confirm against the mailbox; the eBay channel is a **support portal, not email**, so the founder's own eBay developer login is the submission path regardless. **Not represented as sent or answered.**
- **Verified submission channel:** eBay **Developer Technical Support** (the developer support portal at developer.ebay.com — a support ticket, not a direct email), submitted via the founder's own eBay developer account.
- **Cited provisions:** §3.1 (licence scope / permitted use), §4.2 (restrictions), §8.1(d), §8.5, §9. **Caveat:** cited **by number only** — the agreement page was anti-bot-blocked when captured, so verbatim clause text was never verified; the founder should confirm exact wording against the current agreement at submission.
- **#764233 preserved** (Bright Data derived-use permission untouched); the **general commercial-licensing enquiry is NOT reopened**.

**Exact existing message to submit (verbatim, BE310/BE311):**
> **To:** eBay Developer Technical Support (API licensing) · **Subject:** Written clarification — derived aggregate marketplace statistics for an authenticated paid-SaaS research tool
> Strateloq operates an authenticated, paid B2B product-research SaaS and uses the eBay Browse API under the API License Agreement. Beyond the ordinary in-application item/offer display the Agreement already permits, we seek written confirmation of the following **derived/aggregate** uses, with reference to **§3.1 (licence scope/permitted use), §4.2 (restrictions), §8.1(d), §8.5 and §9**:
> 1. Displaying to our authenticated paying customers **derived, country-specific aggregate statistics** — distinct observed **seller counts**, **offer counts**, and **local price ranges** — with **no verbatim listing reproduction**.
> 2. Displaying **derived competition / saturation classifications** computed from those observations.
> 3. **Retention** of historically-observed data (we hold ~1,992 prior observations) and future authorised API observations for this research purpose, and any **freshness / re-query** obligation on displayed listing data.
> 4. Any **attribution** required.
> Please confirm which of the above require your prior written permission under §§3.1/4.2/8.1(d)/8.5/9 and on what terms. We do not resell raw data or reproduce verbatim listings.

### Specific unresolved upstream publication conditions (the only blockers)
1. **eBay** written confirmation under §§3.1/4.2/8.1(d)/8.5/9 that displaying **derived aggregate statistics** (distinct seller counts, offer counts, local price ranges) + derived saturation classifications to authenticated subscribers, **with no verbatim listing reproduction**, is permitted — and on what terms / any attribution; plus confirmation on **retention** of the ~1,992 observations + any freshness/re-query obligation. Until granted, EBAY/EBAY_MARKETPLACE stay `analyse_cleared=false` (fully excluded). Verbatim clause verification still outstanding (anti-bot-blocked).
2. **Bright Data / Google Shopping** (parallel, already recorded — not reopened): a **Google-Shopping-specific display determination**. #764233 is provider-level derived-use permission, **not** a Google-upstream customer-display clearance.
3. **DataForSEO Merchant**: not Google-cleared (reaffirmed; `display_derived_cleared=false`).

No competitor source is display-cleared today; this is the launch-critical external dependency, unchanged by BE381.

## C. Verification & regression (prod)

| Area | Result |
|---|---|
| Marketplace vs merchant | IE `eBay` → MARKETPLACE_CHANNEL; `verified_distinct_sellers=0`; `marketplace_channels=["eBay"]` ✓ |
| Unknown-seller exclusion | `listing` + title-derived CATEGORY_LISTING → UNIDENTIFIED, never counted ✓ |
| International matching | DE genuine mismatch (German cabinets/racks, no missed over-door); IE British-spelling recovery (BE380) ✓ |
| Historical reclassification | 3 IE rows → EXACT_PRODUCT, provenance preserved ✓ |
| Country isolation | Only IE changed; GB 40/0, DE 40/0 untouched ✓ |
| Evidence freshness | `observed_at` unchanged (original 05:08Z acquisition times) ✓ |
| Rights enforcement | analyse-cleared-only; eBay SOURCE excluded (selftest UNCLEARED_SOURCE_EXCLUDED); `display_cleared` unchanged ✓ |

Selftests: `fn_brightdata_integration_selftest` **10/10**; `fn_product_competitor_evidence_selftest` **6/6**; `fn_gpd01_aggregate_display_selftest` **5/5** (T2 monday-block no-identity-leak and T5 withholding both pass — monday-block exposes channel **counts** only). `mig_403` recorded in `supabase_migrations.schema_migrations` (version `20261202200000`).

## Precise remaining external dependencies (BE381 conclusion)
1. **eBay written display authorization** (existing enquiry; founder to submit via eBay Developer support portal) — the narrow path for the ~1,992 eBay observations to contribute to GPD.08/10/11.
2. **Bright Data / Google-Shopping-specific display determination** (distinct from #764233).
3. (DataForSEO Merchant remains not Google-cleared — not a path.)

**GOLD 11/22 — unchanged. No unresolved rights requirement is marked accepted.** GPD.08/10/11 remain OPEN on a cleared customer-publication right (the evidence mechanism is now materially more correct and honest: marketplace channels and unidentified listings are never counted as verified merchants). 18 Dec 2026 conditional launch target preserved. Records: this report + master-doc Addendum 153 + `mig_403` + Build Evidence row BE381, committed on `claude/sharp-archimedes-n0l0tl`. **BE381 concluded — no further build initiated.** Next BE id (if needed): BE382.
