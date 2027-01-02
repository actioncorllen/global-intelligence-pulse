# PIA — My Searches Membership Correction (root cause of repeated wrong-product selection)
**Date:** 2027-01-02 · **Budget:** $0.5353 preserved (no image spend). CJ switch OFF.

## The defect
`fn_pia_is_my_searches_product` treated **any** discovery-run-linked PLATFORM_REPORTED product as "My Searches" (1,124
products). That wrongly included products from **FastMoss, Reddit, DataForSEO and other ingestion lanes** — which are NOT the
founder's My Searches. This caused repeated wrong selections the founder had to reject:
- **nightlight `e453eed4`** — `source_store=reddit` (inferred) — rejected by founder.
- **ski-mask `56a6af36`** — `source_store=fastmoss` — rejected by founder ("we don't have this product in my search").

## The authoritative definition
**My Searches = the founder's Kalodata product-discovery results only** (`source_store='kalodata'`). Confirmed by the lane
breakdown and the founder's own confirmations:
- **Boxing `bfdb199d`** — `source_store=kalodata`, `kalodata_product_rank` → **IS** My Searches (founder-confirmed).
- Ski-mask (fastmoss), nightlight (reddit) → **NOT** My Searches (founder-confirmed).

Lane counts (this tenant): **kalodata 917**, dataforseo_merchant 160, fastmoss 47, reddit 10, dataforseo 9, CJ 6,
cjdropshipping 2, industry_blog 1. `saved_products` (7 rows: dog toy, TV, MacBook…) is the separate **Saved/watchlist**
feature, not My Searches.

## The fix
`fn_pia_is_my_searches_product` now **requires `source_store='kalodata'`** (plus the existing discovery-run link +
not-inferred + not-entity-resolution checks). Verified: boxing=true, ski-mask=false, nightlight=false; My Searches count now
**917** (Kalodata only). This gate backs every PIA eligibility path (PVIL, reference spec, acceptance, one-click), so the
correction propagates everywhere.

## Evidence-acquisition note (proven, retained)
The CJ supplier-integration evidence route **works**: a `product.query` returned authorised supplier images (SUPPLIER_PROVIDED)
for a candidate PID. `oss-cf.cjdropshipping.com` (CJ's image CDN) was added to the environment allowlist so authorised supplier
imagery can be fetched + used. This route is how a Kalodata My Searches product gets authorised exact-product evidence — once
an exact CJ supplier match is established for it.

## Status
No My Searches (Kalodata) product currently has authorised exact-product evidence on file. The exact-image test requires one,
via CJ supplier resolution for a chosen Kalodata product. Given the membership was only just corrected, the product selection
for the paid exact-image test should be confirmed before spend. $0.5353 preserved; no fictional/boxing regeneration; PIA.01–11 OPEN.
