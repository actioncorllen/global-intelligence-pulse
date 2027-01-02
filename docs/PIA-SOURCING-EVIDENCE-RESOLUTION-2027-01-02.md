# Strateloq — sourcing evidence resolution (image-transfer rights + contract completion) 2027-01-02

From commit `7e4a0b3`. No chargeable calls; no image generation; image budget ~$1.27 preserved. PIA.01–PIA.11 OPEN.

## §1 Authorised image-acquisition pathway — DEFINITIVE: none permits CJ transfer
Reviewed `catalogue_source_rights` (the provider rights matrix). **No source permission expressly allows transferring
product-reference images to CJ for sourcing.** Every row has `reuse_creative_cleared = FALSE` and
`commercial_redistribution_cleared = FALSE`. Specifically:
- **KALODATA** — `display_cache_images_cleared=TRUE` but only for *authenticated SaaS research display WITH attribution*; the
  provider email (Andrew Lin, 2026-11-11) explicitly "does NOT cover creative/storefront/advertising reuse"; `reuse_creative`
  + `commercial_redistribution` FALSE. Transferring to CJ is reuse/redistribution → **not permitted**.
- **DATAFORSEO_MERCHANT** (Google Shopping merchant images) — reference-only; no image rights; `display_derived=FALSE`.
- **PRICESAPI** — permissions explicitly **EXCLUDE retailer images**.
- **ALIEXPRESS** — `product_image_rights` fail-closed (no provider confirmation).
- **CJ** — research-display of derived catalogue only; `display_cache_images`/`reuse_creative`/`redistribute_raw` FALSE.
- **TIKTOK / META / EBAY / REDDIT / BRIGHTDATA** — all image/redistribution dimensions FALSE.
Confirmed: **public accessibility is not permission** (e.g. eBay "PUBLIC_DATA_ONLY" still needs written approval). There is
no authorised image to transfer to CJ for boxing/pig (or any My Searches product).

## §2 Alternative CJ pathway — one consolidated enquiry prepared (reconciled, not duplicated)
The documented API (`product/sourcing/create`) mandates `productImage`. Existing CJ correspondence (relayed 2026-12-08) left
**one open question**: the official product-page URL format (no API field returns it). To avoid a duplicate enquiry, bundle
into **one** message to CJ developer support (founder to send — in-session email access is unavailable):
1. Can CJ source an exact product from a **public product URL + written specifications only**, when the requester has no
   rights to transfer a product image (i.e. can CJ fetch the reference image from the public URL itself)?
2. If `productImage` is strictly mandatory, is there an authorised URL-based `productImage` option (CJ fetches from a supplied
   public link) that does not require the requester to hold redistribution rights in that image?
3. [Existing open item] Confirm the official product-page URL format CJ expects for sourcing/matching.
**Do not** use the manual portal to bypass the image-transfer restriction.

## §3 Executor contract completed + tested (non-chargeable) — DONE
`fn_pia_sourcing_cj_request_body(...)` builds the **complete documented** CJ `sourcing/create` body — `thirdProductId`,
`thirdVariantId`, `thirdProductSku`, **`productName`** (mandatory), **`productImage`** (mandatory), `productUrl`, `price`,
**`acceptSimilar=0`** — with **image-rights validation** (rejects missing/blank, restricted `pulse-research-reference`,
signed-private `…/object/sign…?token=` URLs, and non-http). `fn_pia_sourcing_contract_test()` → **ok** (valid request passes;
missing name, missing image, and a signed-private URL are all rejected). This is the exact body the `cj-execute`
`sourcing.create` branch must send (it currently sends only `{productUrl, remark}` — incomplete); wiring it is a deploy-time
change, safely unneeded until an authorised image exists, and cannot be live-tested without one.

## §4 Priority products + existing requests
- `bfdb199d` (boxing), `7090afad` (pig): **IMAGE_BLOCKED** — no authorised transferable image (per §1). Supplier-resolution
  pending; public source URL recovered + ready.
- Ski-mask `56a6af36`: prior enquiry **AWAITING CJ** (2026-12-24); Nitro Cold Brew **PENDING** — both reconciled, **not
  duplicated**.

## §5 Visual engine + discipline
All engine components (identity architecture, five-image package + four gates, evaluator, creative director, benchmarks,
sourcing orchestration + contract) remain **built + verified**. No My Searches product is yet exactly resolved with authorised
evidence, so **no five-image generation** — budget preserved. No routine manual uploads/searches introduced. Security,
budget, tenant isolation, PAL and commercial-rights controls preserved; 7-Jan FE list preserved.

### Genuine external blocker (after exhausting authorised capabilities)
Autonomous CJ sourcing for boxing/pig is blocked by a single **permission** gap: **no authorised image to transfer to CJ**,
and CJ's API mandates one. Resolution is external: either (a) CJ confirms a URL/spec-only sourcing pathway (the prepared
enquiry), or (b) an image-transfer permission is established (provider licence or founder first-party image). Until then the
orchestration correctly holds the requests IMAGE_BLOCKED and submits nothing.
