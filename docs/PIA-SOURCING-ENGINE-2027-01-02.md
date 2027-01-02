# Strateloq — autonomous supplier sourcing + PIA completion (consolidated) 2027-01-02

From commit `1ec7b28`. Reused existing infrastructure; no duplicate integrations; bounded; **no image generation** (image
budget ~$1.27 preserved); **no chargeable CJ calls this turn** (preparation is non-chargeable). PIA.01–PIA.11 OPEN.

## 1. Existing infrastructure reused (§2)
`cj-execute` (CJ API executor: setting.get/product.list/product.query/sourcing.create/sourcing.query_list/freight/logistics),
`fn_cj_execute_dispatch` (founder-gated nonce), `fn_cj_execute_gate` (master switch + provider budget + emergency-stop + dedup
+ audit), `commerce_supplier_products`, `commerce_concrete_supplier_resolution`, `cj_sourcing_requests`, `supplier_product_assets`,
`commerce_supplier_image_rights`, `discovery_runs`, PAL + the four-gate eligibility model, the five-image engine, the identity
architecture. No new integration built.

## 2. New sourcing capability implemented (§4–§6) — `mig pia_sourcing_orchestration`
- `pia_sourcing_orchestration` table + `fn_pia_prepare_sourcing_request(product, market, ceiling)`: founder-only; My Searches
  gate; **idempotent** `request_key`; **dedup** vs `cj_sourcing_requests`; **evidence/rights gate** (authorised public source
  URL required; restricted discovery imagery is NEVER uploaded; recovers the public TikTok PDP URL from the discovery product
  id); **`acceptSimilar=0`** (exact product only) + an explicit "do NOT substitute" remark + economic ceiling; 30-day expiry.
- `fn_pia_sourcing_status(product)` reconciles orchestration + legacy requests. `fn_pia_sourcing_apply_result(...)` is the CJ
  **SOURCINGCREATE webhook** target for async completion (no auto-purchase; identity/rights/profitability stay separate gates).
- `fn_pia_sourcing_selftest` → **ok**. Live submission remains a separate budget-gated `cj-execute sourcing.create` call.

## 3. Exact supplier-matching improvements (§3)
Keyword `product.list` proved too fuzzy for specific variants (prior turns). The sourcing route replaces fuzzy keyword matching
with **CJ's official human-mediated sourcing** from the exact public product URL (`acceptSimilar=0`) — the reliable exact-match
path. **CJ image search** stays excluded from the `cj-execute` allowlist **by design** (security + it is a restricted CJ
account-tier feature); not bypassed, and restricted discovery images are never sent to CJ. `/aiData/nlSql` is for
account-owned business data (not the global catalogue), so it is **not** used as a product-search solution.

## 4. Rights + budget safeguards (§14)
Founder-only; tenant isolation; separate signing/webhook credentials; provider master switch (restored OFF); provider budget;
emergency-stop; audit; PAL. Restricted Kalodata imagery never uploaded; no signed-private-URL circumvention. CJ quota: 8 of
1000 used to date (negligible); image budget $1.27 untouched. No new subscriptions, purchases, orders, or video spend.

## 5. Sourcing request tracking (§6) + priority candidates (§7)
| Product | request_key | state |
|---|---|---|
| Music Boxing Machine `bfdb199d` | PIA-bfdb199d-GB | **PREPARED** (acceptSimilar=0, url `shop.tiktok.com/gb/pdp/1730017373109787254`, ≤£10) |
| Pig Plush Pillow `7090afad` | PIA-7090afad-GB | **PREPARED** (acceptSimilar=0, url `…/pdp/1732902090299249060`, ≤$12) |
| Old Man Face Ski Mask `56a6af36` | — | **AWAITING CJ** — prior enquiry submitted 2026-12-24 (candidate CJ `2609290358281623700`); reconciled, **not duplicated**; needs exact-variant verification on reply |
| (Nitro Cold Brew Maker) | CJSPU958989970 | pre-existing PENDING (unrelated; left as-is) |

## 6. Live-pilot readiness / authorised execution (§6/§14)
The live CJ pathway is proven (prior pilot). Boxing + pig are PREPARED and ready to **submit** (one `sourcing.create` each,
≈1 quota point, **non-binding**, CJ sourcing service free). **This requires the single consolidated spending authorisation
per §14** (re-enable the master switch + open a small bounded budget + submit). No submission was auto-executed.

## 7–9. Sourcing results / five-image package / comparisons
None yet — no My Searches product has a **completed** exact supplier resolution with authorised visual evidence, so no product
passes all four gates and **no five-image generation ran** (budget preserved). On a confirmed exact match + rights, the
existing five-image engine + validator run automatically within budget. Sourcing is async (CJ human sourcing takes time).

## 10. PIA.01–PIA.11 reconciliation
Engine (identity architecture, creative director, five-image package, four gates, evaluator, budget controls, benchmarks) is
**built + verified**. The open gap is **exact supplier resolution + authorised visual evidence** for a My Searches product —
now addressed by the sourcing orchestration (boxing/pig PREPARED; ski-mask awaiting CJ). PIA.01–11 remain **OPEN** pending a
resolved product + founder visual acceptance.

## 11. Outstanding frontend (§15)
`FE-EXECUTION-LIST-2027-01-07` Addendum 2027-01-02 items **I–L** (sourcing status / submission / progress+evidence / four-gate
+ eligible-generation), complementing the PIA items E–H; nothing duplicated.

## 12. Genuine remaining external blockers (§13)
- **AliExpress**: `EXTERNAL_APPROVAL_REQUIRED` — AliExpress Open Platform API access + multi-tenant SaaS rights + any paid tier
  must be approved **by AliExpress** (external; not a Strateloq build or duplicate enquiry). Pursued separately; does not block CJ.
- **CJ sourcing is async** — results return over hours/days after submission.
- **The single consolidated spending authorisation** (§14) to submit the PREPARED boxing + pig sourcing requests live.

### One consolidated authorisation requested (§14)
Submit the two PREPARED, exact-product (`acceptSimilar=0`), non-binding CJ sourcing requests (boxing + pig) — ≈2 CJ quota
points, CJ sourcing free, no purchase/order. On your go-ahead I enable the master switch, open a 4-call bounded budget, submit
both, and monitor `sourcing.query_list` asynchronously; on a returned exact match I verify identity/rights and generate the
five-image package within the $1.27 budget.
