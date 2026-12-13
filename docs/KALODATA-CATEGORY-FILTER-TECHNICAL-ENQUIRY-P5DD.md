# Kalodata — Product Rank category-filter technical enquiry (draft for founder to send)

> **SUPERSEDED (2026-12-13, Assignment F):** the official Kalodata Open API docs (found by the founder) confirm the
> `product/rank` category filter is **documented** — `category_ids` (array), plus a `category/rank` taxonomy endpoint
> returning `category_id`/`category_name`/`category_level`. **Question 1 (category-filter field) and Question 3's
> mechanism are answered by the docs; the field is `category_ids`.** The only residual external item is the validated
> **category-ID → name list per market** (Question 2) if the founder prefers it over deriving IDs from the now-fixed
> free daily pilot (see `docs/KALODATA-OFFICIAL-DOCS-RECONCILIATION-P5F.md`). Keep this draft only if sending the
> category-ID-list request to the verified recipient below; otherwise it is informational.

**Prepared:** 2026-12-13 (Assignment D §6; recipient verified Assignment E §6). **Status:** READY FOR FOUNDER TO SEND — complete text + verified recipient below. **No duplicate:** no prior Kalodata *category-filter* technical enquiry exists in `docs/` or correspondence (existing Kalodata docs cover auth/X-API-Key, rights/permissions, and discovery execution — not the Product Rank category parameter).

**Verified recipient:** **Andrew Lin — `andrew.lin@kalodata.com`** (Kalodata provider contact of record). Verified from the founder's recovered Kalodata provider email of **2026-11-11** (the same correspondence that supplied the API-authentication and display-rights terms), reconciled into the provider register in BE231/BE233 and the Active-Source Rights Matrix (`docs/legal/STRATELOQ-ACTIVE-SOURCE-RIGHTS-MATRIX-BE231.md`) and audit-correction record (`docs/STRATELOQ-AUDIT-CORRECTION-2-COMMERCIAL-RIGHTS.md`). Reply to that existing thread if still open, otherwise a fresh email to the same address.

**Suggested subject:** `Strateloq — Open API product/rank: category filter + category IDs (GB/US/DE) + brand-exclusion`

---

**Why:** Strateloq's daily Kalodata discovery calls `POST https://www.kalodata.com/openapi/v1/tiktok/product/rank` with region/language/currency/date_range/sort/page only. The product-discovery model is **generic-only** (branded/IP products are founder-only, excluded from the subscriber catalogue), so we want to bias the Open API product leaderboard toward generic-friendly categories and, ideally, exclude branded results at source. Public docs and the Open Center example body do not document a category-filter field for `product/rank`; a separate `/tiktok/category/rank` endpoint exists but its parameters are not documented, and third-party category IDs come only from the session-cookie web app (region-specific, unofficial, unstable). We will not guess parameters.

**Please confirm, for the official Open API (`/openapi/v1/...`), the following:**
1. **Category filter on `product/rank`:** Is there a supported request-body field to restrict the product leaderboard to one or more categories (e.g. `category_id`, `categoryId`, `cate_ids`)? If so, please give the exact field name, type, and whether it accepts multiple values.
2. **Valid category identifiers per market:** The authoritative list of category IDs (and names) valid for each of our active markets — **GB, US, DE** (and, for later, IE, IT, FR, ES, SG, MY, PH). Or the endpoint that returns the category taxonomy per region (e.g. does `/tiktok/category/rank` or a category-list endpoint expose the IDs, and what is its request contract?).
3. **Brand exclusion:** Any supported option to exclude branded/trademarked products from `product/rank` results (e.g. a `exclude_branded` / seller-type / product-type filter), or guidance on how to identify branded results from the response fields.

**Our use:** one `product/rank` page per market per day (early/emerging bias: `sort=revenue_growth_rate DESC`, `launch_date<30`), well within plan limits. A validated category field + IDs would let us raise the generic/sourceable share without extra spend, markets, or schedule change.

**Config note (internal):** once Kalodata confirms the exact field + validated IDs, they drop into the existing default-OFF per-market `discovery_provider_market_config.kalodata_request_overrides` (migration 456), which merges into the request body (NULL today = byte-for-byte unchanged). No code change is needed to adopt a validated parameter; it stays disabled until validated.
