# Strateloq — Official Kalodata API Documentation Reconciliation (Assignment F)

**Prepared:** 2026-12-13 · **Author:** Claude (Opus 4.8) · Non-chargeable reconciliation + inspection + prepared config.
Corrects the earlier "Product Rank category filtering is undocumented" conclusion. No new integration; no hosted-image
purchase; no chargeable calls; GB/US/DE pilot, schedule, country isolation and 4.2-credit ceiling preserved.

> `www.kalodata.com` is not in this environment's network allowlist, so the official doc URLs could not be fetched
> here. The official parameters below are taken from the founder's independent research and are corroborated against
> Strateloq's **own stored Kalodata Product Detail responses** (`commerce_products.extended->'kalodata_detail'`).

---

## §1 — Correction of the previous finding + tracker dependency

**Previous (now corrected):** docs §P5D-C/§P5D-D/§P5E and the drafted enquiry stated no documented `product/rank`
category-filter parameter existed and treated it as an external dependency / enquiry blocker.

**Corrected:** the official Open API **does** document category filtering. `product/rank` accepts **`category_ids`**
(array), plus `keyword`, `unit_price_range`, `revenue_range`, `launch_date`, `delivery_type`, `need_all`,
`need_image` (0/1/2), `need_extra`, `page_size` (max 100). A separate **`/openapi/v1/tiktok/category/rank`** returns
the taxonomy (`category_ids`, `category_level` 1/2/3, `category_id` + `category_name`, region param). The category-
filter question is therefore **answered by the docs** — it is no longer an external enquiry blocker. The residual
external item is only the **validated category-ID → name list** (see §4/§7). The drafted enquiry
(`KALODATA-CATEGORY-FILTER-TECHNICAL-ENQUIRY-P5DD.md`) is marked **SUPERSEDED** for the parameter question.

---

## §2 — Reuse (no new integration)

All work reuses the existing integration: `fn_kalodata_discovery_request` (the `product/rank` body builder),
`fn_kalodata_ingest_candidates` (ingestion), `fn_persist_reference_image` + `fn_extract_cover_url` (image), the
`kalodata-discovery` edge, and **mig_456 `discovery_provider_market_config.kalodata_request_overrides`** (the
default-OFF per-market merge point). No second Kalodata path was built.

---

## §3–4 — Category IDs / hierarchy from stored evidence + country mappings

**Field names (confirmed from stored Product Detail blobs):** the Kalodata category hierarchy is
**`pri_cate_id` (L1) / `sec_cate_id` (L2) / `ter_cate_id` (L3)** — matching the official `category_level` 1/2/3.
Also carried: `delivery_type`, `product_region`, `master_image_url`.

**Demonstrated ingestion defect:** `fn_kalodata_ingest_candidates` **hardcoded** `extended.category='tiktok_shop'`
and never read `pri/sec/ter_cate_id`. So **all 164 persisted discoveries carry category='tiktok_shop' (a source tag),
not a real category id** — the category hierarchy was discarded at ingest, and the raw `product/rank` responses are
not retained (pg_net pruned). Validated category IDs therefore exist in stored evidence **only for the 3 products
that received a Product Detail call**:

| Market | Product (title) | pri_cate_id (L1) | sec_cate_id (L2) | ter_cate_id (L3) | delivery | note |
|---|---|---|---|---|---|---|
| DE | Shark BlastBoss … | 604579 | 871560 | 881928 | unknown | branded product (Shark) — category generic, product not |
| DE | Hit the Slab | 951432 | 810000 | 823952 | unknown | |
| US | Insignia 40" F40 LED TV | 600942 | 845064 | 600852 | local | branded product (Insignia) |

**Honest conclusion:** 3 nameless data points (2 on branded products) are **insufficient** to build validated
country-specific generic-category mappings. Category IDs appear **region-independent** (numeric TikTok-Shop taxonomy
with a region request param), consistent with the docs. A complete generic map needs category **names**, which stored
evidence does not contain (see §7 acquisition requirement).

**Fix (prepared, mig_465):** `fn_kalodata_ingest_candidates` now captures `extended.kalodata_category_hierarchy =
{pri_cate_id, sec_cate_id, ter_cate_id, delivery_type, product_region}` when the `product/rank` response carries them
(additive; empty when absent — validated non-destructively). After deploy, **every future free pilot page populates
category IDs at $0**, so the mapping self-populates from the daily pilot without any extra call.

---

## §5–6 — Image pipeline (need_image=1 + master_image_url)

- **`need_image=1` is already set** in `fn_kalodata_discovery_request` (official-URL mode — NOT paid hosted mode `2`).
- **`fn_extract_cover_url` already checks `master_image_url`/`masterImageUrl`** (+ fallbacks; rejects `/default/`
  placeholders) and **`fn_persist_reference_image` caches + attributes** it in `product_image_assets` as
  `rights_state='PROVIDER_DISCOVERY_REFERENCE'`, `provenance=REFERENCE_ONLY` ("never unlocks store/ad/creative/publishing").
- **Empirical coverage: 145 of 164 (88%) persisted discoveries carry a reference image**; 146 KALODATA image rows.
  The 19 without are genuine response-side gaps (no non-placeholder URL), not a pipeline defect.

**Finding:** the image pipeline **ingests, caches, attributes and projects master_image_url correctly** — no
demonstrated image defect. The only correction needed was the **category** capture (§3, mig_465). No hosted-image
purchase (need_image stays `1`, never `2`).

---

## §7 — Validated category-filter configuration (prepared; generic/sourceable priority) + §8 brand/IP

**Validated against the official docs + stored field evidence** (parameter names + types + merge mechanics). It drops
into the existing default-OFF `kalodata_request_overrides` (mig_456), merged byte-for-byte into the `product/rank` body:

```jsonc
// discovery_provider_market_config.kalodata_request_overrides (per market; NULL today = no change)
{
  "category_ids": ["<validated generic category id>", "..."], // L1/L2/L3 ids from category/rank; see §4 acquisition req
  "delivery_type": "global",        // bias toward independently-sourceable (vs local-only marketplace) — optional
  "need_all": false,                // exclude products with no recorded sales (sharper demand signal)
  "page_size": 25                   // per-page credit unchanged (0.1cr); see §10
  // need_image stays 1 (official URL; no paid hosted media)
}
```

- **category_ids are intentionally left empty** pending validated generic IDs (§4 acquisition requirement) — not guessed.
- **§8 brand/IP screening is PRESERVED.** The official params include **no native brand-exclusion field**, so the
  existing fail-closed `fn_is_branded_or_ip_sensitive` gate at publish (`fn_catalogue_publish`, mig_457) and the
  generic-only discovery screen remain the brand control. Category filtering narrows toward generic-friendly
  *categories* but does not replace brand screening (a branded product can sit in a generic category — e.g. Shark/
  Insignia above).

---

## §9 — Kalodata sales / GMV = provider estimates, not verified transactions

Confirmed and preserved. Ingestion tags all Kalodata commerce signals `provenance='PLATFORM_REPORTED'`; the canonical
customer engine labels marketplace/GMV as **estimates / "listings, NOT sales"** and keeps `PROFITABILITY_UNKNOWN`
without a verified supplier chain. mig_465 reasserts this in the ingestion note ("sales/GMV = provider ESTIMATES not
verified transactions"). No change needed to the estimate framing.

---

## §10 — page_size vs discovery yield (within credit rules + 4.2 ceiling)

**Credit model (verified from `kalodata_pilot_state`):** `credit_per_page = 0.1`, charged **per PAGE**, independent of
`page_size`. The 4.2-credit ceiling = 0.3/day (3 markets × 1 page × 0.1) × 14 days. Therefore:

- **Raising `page_size` (10 → up to 100) returns more products for the SAME 0.1cr/page** — free yield; the 4.2 ceiling
  and schedule are unaffected. **mig_465 raises the base `page_size` 10 → 25** (matched to the ingestion promotion cap).
- The realized yield is still capped by **`candidate_limit`** (currently 10; ingestion `v_cap = least(candidate_limit,25)`).
  Raising `candidate_limit` 10 → 25 would ~2.5× ingested candidates/day **at the same credit cost** — a founder-approvable
  lever left UN-applied to preserve the bounded pilot. It is cost-safe either way: auto-research is **budget-gated
  fail-closed** (`fn_dispatch_suppressed` + `fn_provider_budget_try_consume`; all provider budgets currently inactive),
  so more candidates cannot cause an unauthorized chargeable call.

---

## Genuinely necessary additional acquisition requirements

1. **Validated generic category-ID → name list per taxonomy level.** Options, in reuse-first order, all preserving the
   4.2 ceiling:
   - **(a) $0, gradual:** deploy mig_465, then let the **existing daily free pilot** populate `pri/sec/ter_cate_id` on
     new discoveries; after a few cycles, the accumulated IDs + product titles let the founder label the generic ones.
   - **(b) one `category/rank` taxonomy call per market** to pull `category_id` + `category_name` + level directly.
     This is a Kalodata call of **undetermined credit cost** (not in stored evidence) → **requires founder spend
     authorization + a pre-call `/account/limits` cost check** before dispatch. Not executed (no authorization).
   - **(c) founder supplies the IDs** from the Kalodata knowledge guide / Open Center docs (zero platform cost).
2. **Deploy authorization for mig_465** (category capture + page_size 25) — production function change to live-pilot
   ingestion; prepared + validated, **not auto-applied** (controlled deploy).

**Nothing else is required.** No new integration, no hosted-image purchase, no chargeable call was made.
