# BE380 — Competitor-evidence quality & acceptance alignment

**Executed:** 2026-12-02 · **Continues** BE379 (`bd78a8b`, Addendum 151) · **Migration** `mig_402` (prod version `20261202190000`). **Existing evidence only — no new acquisition, no provider call, no paid credit ($0), no Lovable, no rights-flag change.** **GOLD 11/22 unchanged; no GPD gate closed.**

---

## A. Corrected acceptance scope (fixes BE379's over-broad framing)

The founder accepts the Bright Data **technical integration and the live acquisition** as completed. The authoritative acceptance model, read back from the LIVE MASTER — GOLD tracker, has **four distinct axes** — BE379 conflated the last two:

| Axis | What it means | Authoritative status |
|---|---|---|
| **1. 18-market support** | The platform *supports* all 18 markets (selector + isolated routing) | **ACCEPTED** — unit 1.01 / GPD.04 ("18 independently routed selectors… ACCEPTED under GPD.04") |
| **2. Technical functionality verified** | The shared research/evidence engine *works*, proven on **representative** markets | **ACCEPTED** — unit 1.06 / GPD.04 ("Representative multi-market live research proof (5 new markets; all 18 supported)… REPRESENTATIVE SHARED ENGINE ACCEPTED… no extra paid calls required for testing other 12 markets"). Bright Data's live GB/DE/IE adds a **third** representative provider, consistent with and additional to this already-accepted milestone. |
| **3. Genuine product evidence quality** | For a researched product/market, the exact-product floor / price / saturation is correctly observed and honestly bounded (UNKNOWN-not-zero) | **the real open work** on GPD.08/10/11 — improved by §B/§C below |
| **4. Commercial publication clearance** | A cleared right to *show* competitor evidence to subscribers | **NOT granted** (`display_cleared=false`) — the launch-critical dependency |

**Correction.** BE379 wrote that GPD.08/10/11 "need **18-market exact-product seller coverage**." That overstated the bar: it implied a *new mandatory 18-market live-acquisition requirement*. No unchanged acceptance criterion requires that. The gates are scoped "ALL 18" in the sense that the **mechanism must work, country-isolated, for any of the 18** (already proven representatively under GPD.04), and the original unchanged "WHAT BLOCKS DONE" is the **signed-in UI render under a cleared publication right** — not an exhaustive pre-acquisition of all 18 markets. Per-market live data is **UNKNOWN-until-researched by design** ("independent country-specific product data must remain UNKNOWN if not actually acquired").

**Also not a false pass.** GPD.08/10/11 remain **OPEN**, because axes 3 and 4 are not met: the genuine evidence is still thin (see §C) and no competitor source is display-cleared (§D). This BE neither invents an 18-market mandate nor closes any gate.

## B. Matching root cause (why only ~1 exact-product match in 125 records) — diagnosed and fixed

Diagnosed from the **existing** persisted evidence (the raw titles survive in each comparable row's `match_evidence->>'title'`). The pilot used identity tokens `[shoe, organizer, door]`:

| Market | Finding | Classification |
|---|---|---|
| **DE** (40) | **All 40 titles are German** ("Schuhschrank", "Schuhregal", "Türen"…). English tokens cannot match German titles. | **Genuine cross-language mismatch** — DE 0-exact is correct, not a defect. |
| **GB** (40) | **No GB title contains the token "door" at all** — every discovered item is a multi-tier free-standing shoe *rack/cabinet*, not an over-door organizer. | **Genuine mismatch** — GB 0-exact is correct; the discovery surfaced the wrong product class. |
| **IE** (40) | 3 comparable rows are **genuine over-the-door hanging shoe organisers** ("AUAUY Over the Door Shoe Storage **Organiser**…", "Over the Door **Organiser** for Shoes…", "Cruise Cabin Over Door **Organiser** for Shoes…") rejected **only** because they use British **"organiser"** while the token was American **"organizer"**. | **Wrongly-rejected exact matches** — a demonstrated normalization defect. |

**Root cause:** the matcher required every identity token as a raw lowercase substring of the title, with **no British↔American spelling normalization**. "organizer" (US) ≠ "organiser" (GB) → genuine IE exact matches silently dropped to comparable.

**Fix (`mig_402`, `fn_brightdata_ecommerce_ingest`):** canonicalize `-ise/-isation` ↔ `-ize/-ization`, applied **symmetrically** to both the title and each identity token, before the substring test. This does **not** weaken the identity control — every identity token must still be present; it only makes token presence locale-robust. **It does not inflate matches:** GB still 0 (no "door" token present), DE still 0 (German).

**Verified** (dry-run on the real observed titles, tokens `[shoe, organizer, door]`): `total_records=5 → exact_product_records=3` (the three IE British-spelling over-door organisers) `+ comparable_records=2` (the GB rack, which lacks "door", and the German title) — correctly **not** matched. On the persisted IE data the corrected engine would classify **1 → 4** exact. Persisted rows are **not** rewritten (no re-acquisition, no reconstructed/truncated data); the corrected engine governs future ingests and is what a genuine re-acquisition would yield.

## C. Seller-identity integrity (generic placeholder excluded from verified seller counts) — fixed

The generic `listing` placeholder (assigned when a record has **neither** brand **nor** title) genuinely exists on **IE 34 / GB 15 / DE 9** CLOSE_COMPARABLE rows. Because it is `NOT NULL`, the subscriber-facing reader's `count(DISTINCT competitor_identity)` counted it as **one distinct "seller"**, inflating the verified seller context by an unidentifiable listing.

**Fix (`mig_402`, `fn_product_competitor_evidence`):** a **verified** seller identity now excludes generic placeholders (`'listing'`, `'unnamed offer'`, empty/NULL). Distinct-seller counts count **only verified identities**; unidentified listings are reported separately as `unidentified_listings` (context, **never** sellers). An unknown seller is never a verified distinct seller; comparable listings sit in their own `match_class` group and never inflate the exact-product group's seller count.

**Verified** (authenticated IE evidence read, `invariants.placeholder_sellers_excluded=true`):
- **EXACT_PRODUCT group:** `observed_offers=1`, `verified_distinct_sellers=1`, `unidentified_listings=0`.
- **CLOSE_COMPARABLE group:** `observed_offers=39`, `verified_distinct_sellers=5` (named), `unidentified_listings=34` (the `listing` placeholder — previously counted as a 6th "distinct seller", now excluded and surfaced separately).

## Verified exact-product evidence & distinct-seller counts (honest, after fixes)

- **Exact-product observed evidence (persisted today):** IE **1** exact offer, **1** verified distinct seller, priced **€10.07 (EUR)**. That single verified seller identity is the marketplace channel **"eBay"** — a named competing *channel*, **not** an individual merchant; reported honestly as such, not as an individual-seller census. GB/DE **0 exact → UNKNOWN** (not zero; genuine mismatch per §B).
- **With the §B fix, the same IE data yields 4 exact** (1 persisted + 3 recovered British-spelling over-door organisers) — available on a future genuine re-acquisition; not retro-persisted.
- **Comparable context (IE):** 5 verified distinct seller identities + 34 unidentified listings (now never counted as sellers).
- **No placeholder or comparable inflates the exact-product seller floor** (separate groups; placeholder excluded).

## D. Rights reconciliation (no change; no duplicate enquiry)

- **#764233 preserved.** BRIGHTDATA rights unchanged: `analyse_cleared=true`, `display_derived_cleared=true`, `display_cleared=false`, raw/redistribution FALSE.
- **Source-specific publication restrictions kept separate from technical acceptance.** No `display_cleared` flag changed anywhere in BE380.
- **DataForSEO Merchant is NOT assumed Google-cleared** — reaffirmed: `display_derived_cleared=false`, `display_cleared=false`, note "rights NOT confirmed — reference-only until legal sign-off."
- **eBay — existing evidence can contribute only conditionally.** EBAY/EBAY_MARKETPLACE are `analyse_cleared=false` (fully excluded today). A **narrowly-scoped written display-authorization request already exists** (BE310/BE311, Addendum 82): to eBay Developer Technical Support, for **derived country-specific aggregate statistics only** (distinct seller counts, offer counts, local price ranges, saturation classifications — **no verbatim listing reproduction**) plus retention of the ~1,992 prior observations; cites §3.1/§4.2/§8.1(d)/§8.5/§9; **NOT sent** (no authenticated send channel this session). **I deliberately did not create a duplicate.** *If* eBay grants it, the 1,992 authorized-Browse observations could be flipped for the narrow aggregate use and contribute to GPD.08/10/11; until then eBay stays excluded. Known limitation: the draft cites sections by number only (the agreement page was anti-bot-blocked) — to be verbatim-verified when the founder sends via their own eBay login. The general SaaS permission enquiry is **not** reopened.

## E. Verification & regression (prod)

- `fn_brightdata_integration_selftest` **10/10** (0 provider calls; residue clean).
- `fn_product_competitor_evidence_selftest` **6/6**.
- `fn_gpd01_aggregate_display_selftest` **5/5** (its 5 named-seller fixture is unaffected by the placeholder exclusion).
- `mig_402` recorded in `supabase_migrations.schema_migrations` (version `20261202190000`).

## Six required reporting items

1. **Corrected acceptance scope:** 18-market *support* (GPD.04) ACCEPTED; representative technical verification (GPD.04, 5–6 markets) ACCEPTED; **genuine evidence quality** and **publication clearance** are the two open axes for GPD.08/10/11 — **no new 18-market live mandate**, and no false pass.
2. **Matching root cause:** missing British↔American spelling normalization dropped genuine IE "organiser" over-door matches; DE (German) and GB (no "door") are genuine mismatches. Fixed with symmetric `-ise/-ize` normalization that does not weaken identity (GB stays 0, DE stays 0).
3. **Verified exact-product evidence:** IE 1 persisted exact offer @ €10.07 (channel "eBay"); the corrected engine yields 4 exact on the same IE data (recovery verified by dry-run); GB/DE honest UNKNOWN.
4. **Distinct seller counts:** exact IE = 1 verified; comparable IE = 5 verified + 34 unidentified listings (placeholder now excluded, never a seller); no inflation across groups.
5. **Remaining rights dependencies:** no competitor source is display-cleared. Narrow routes: a documented Google-Shopping-specific determination for Bright Data (#764233), **or** the already-drafted narrow eBay written display authorization on the authorized Browse data. DataForSEO Merchant not Google-cleared.
6. **Next necessary action:** secure **one** cleared customer-publication route for competitor/price/saturation evidence (the launch-critical external dependency) — send the existing narrow eBay request via the founder's eBay login, and/or obtain the Google-Shopping-specific Bright Data determination. This gates GPD.08/10/11 regardless of evidence breadth; the evidence mechanism itself is now materially more correct (§B/§C).

**GOLD 11/22 — unchanged.** 18 Dec 2026 conditional commercial launch target preserved. Records: this report + master-doc Addendum 152 + `mig_402` + Build Evidence row BE380, committed on `claude/sharp-archimedes-n0l0tl`. Next BE id: BE381.
