# PIA — autonomous supplier-resolution finding + AliExpress reconciliation (2027-01-02)

From commit `0fddc64`. Reused the existing CJ executor + engine; no new integration; bounded; image budget untouched
(~$1.27 of $3). PIA.01–PIA.11 OPEN. Boxing machine `bfdb199d` retained **supplier-resolution PENDING** (not unavailable).

## §1 Autonomous product selection
Independently evaluated My Searches discoveries (PLATFORM_REPORTED, discovery-run linked, non-branded). Ranked by
distinctiveness + fetchable discovery evidence. Selected **"Cute Ugly Realistic Pig Plush Pillow"** (`7090afad`, GBP) — a
highly distinctive, generic, realistic lying-pig plush (viewed via its research-reference discovery image). Excellent
candidate for all five shot types; exact-match verification reliable.

## §2 Efficient supplier resolution — live CJ (existing engine)
Reconciled the prior pilot (boxing used 5 CJ points). Re-enabled the master switch, opened a fresh bounded budget (6 calls),
ran **3** `product.list` searches, then restored the switch OFF. Today's CJ usage: **8 points of 1000 quota** (negligible).
| query | result |
|---|---|
| "realistic pig plush pillow" | many plush/pillow products (alpaca, goose, octopus…), **no pig** |
| "simulation pig plush toy" | many plush animals (cat, fox, platypus, turtle…), **no pig** |
| "pig pillow" | no pig / piggy / hog |

## Systemic finding (3 attempts: boxing ×2, pig) — the real limitation
CJ's `product.list` (listV2) is **broad keyword matching**: it returns category-related products, not the specific item, so it
**cannot reliably surface a specific cosmetic variant or novelty product** (the boxing "500 / three-section" variant, the
realistic pig plush). CJ **image search is disabled by policy** in `cj-execute` ("image search is NOT allowed"), and exact
VISUAL matching is precisely what distinguishes cosmetic variants (3-section vs 5-spoke pads; realistic-pig vs other plush).
Therefore **autonomous exact supplier resolution via CJ keyword search is not reliable for specific/novelty My Searches
products.** (Products that did resolve cleanly — e.g. the non-My-Searches nightlight — came via prior entity-resolution with
supplier-provided images, not live keyword search.) This is a matching-method limitation, not an engine fault; the live CJ
pathway itself is proven working (setting.get / product.list / product.query all functional).

## §4 Validation / §3 generation
Not reached — no exact supplier match established, so no product passed all four gates. No five-image generation; budget
preserved. The five-image engine + four gates remain ready and run automatically once a product is exactly resolved + rights-
verified.

## §5 AliExpress reconciliation — precise outstanding approval
`commerce_supplier_provider_config.ALIEXPRESS`: `enabled=false`, `access_state = EXTERNAL_APPROVAL_REQUIRED`. Precise blocker:
**AliExpress Open Platform API access + multi-tenant SaaS (redistribution) rights + any paid tier must be approved by
AliExpress.** This is an external platform approval (AliExpress Open Platform application review), **not a Strateloq build or a
duplicate enquiry**. Enabling the provider row is an authorised-phase action only; no integration code is pending. No diversion
into a new integration programme.

## §6 Budget & discipline
Bounded (3 of 6 authorised calls this turn; 8 CJ points of 1000 quota total); switch restored OFF; provider budget
deactivated; **no image generation** (~$1.27 preserved); did not repeatedly search one unsuccessful product (pivoted boxing →
pig). No duplicate integration; no fabricated match.

### Strategic decision needed (the autonomous keyword path is fundamentally limited for cosmetic variants)
To reliably produce the five-image package for specific/novelty My Searches products, one of:
1. **Extend the existing CJ executor with CJ's `/aiData/nlSql` endpoint** (present in this account's quota) for precise
   attribute-based catalogue matching beyond fuzzy keywords — an extension of the existing engine (bounded pilot), not a new
   integration. (Still attribute-based, not visual; helps but may not fully resolve cosmetic-variant cases.)
2. **Activate AliExpress** once its Open Platform approval clears (external) — a second catalogue to search.
3. **Founder-confirmed exact supplier PID/VID** for a target product (one-time, then fully autonomous thereafter).
4. **A My Searches product already cross-linked to a CJ catalogue product with authorised images** — I can complete the full
   pipeline non-chargeably on such a product if one is confirmed to exist with verifiable evidence.
On any, the proven engine resolves + verifies rights + generates + validates the five-image package within the remaining
budget. The objective (a reusable autonomous engine) stands; the gap is the exact cosmetic-variant matching signal.
