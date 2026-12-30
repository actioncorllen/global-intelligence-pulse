# CJ Image Rights — Founder-Owned Storefront Determination

**Date:** 2026-12-30 · **Authority:** founder instruction ("Review CJ's 22 Nov 2026 written permission; distinguish the founder-owned retail storefront from the subscriber-facing SaaS research platform; determine whether a genuine non-branded workspace product has sufficient **documented** rights for a founder-owned commercial demonstration; record permissions only when supported by evidence; no blanket permissions, no duplicate enquiries, no PAL bypass").

**Note on sources:** this determination relied on the **system of record** (`catalogue_source_rights.CJ`, `COPYRIGHT-AND-LICENSED-CONTENT-POLICY.md`, `BE267`, `BE674`). **UPDATE 2026-12-30: the founder has since retrieved the original 22 Nov 2026 CJ email verbatim — see the final "Original CJ email retrieved" section, which supersedes the prior option (B).**

## The two contexts (as the founder framed)
1. **Subscriber-facing SaaS research platform** — showing supplier data/images to Strateloq's paying subscribers as research. 
2. **Founder-owned retail storefront** — Strateloq (founder) selling the corresponding product through its **own** store (the premium-storefront demonstration).

## What the 22 Nov 2026 CJ permission actually covers (documented scope)
- **Granted:** authenticated research **display of derived** supplier **data, SKUs, variants, stock and product-page links** to paying SaaS subscribers. Recorded as `catalogue_source_rights.CJ`: `analyse_cleared=true`, `display_derived_cleared=true`, `provider_display_grant=true`. (`COPYRIGHT-AND-LICENSED-CONTENT-POLICY` §: "Documented permissions recognized (display-cleared): … CJdropshipping (2026-11-22).")
- **NOT granted (explicitly restricted, flags false):** `display_cache_images_cleared`, `redistribute_raw_cleared`, `commercial_redistribution_cleared`, `reuse_creative_cleared`, `shared_pool_display_cleared`, `commercial_display_active`. CJ stated supplier **images are not automatically licensed** for third-party paid SaaS display and that **individual copyright/supplier authorisation may be required** (BE267).
- **Copyright policy §4 (binding internal policy):** image availability "**does not constitute permission to use them in advertising, ecommerce storefronts, promotional materials or other commercial publications**," and subscribers "must obtain appropriate authorization from the relevant supplier or rights holder before using such images commercially." CJ images are recorded as `SUPPLIER_PROVIDED_REFERENCE_ONLY` / "advertising NOT cleared" (BE674).

**Conclusion on scope:** the 22 Nov permission is a **SaaS research/derived-display** grant. It does **not** document image use on an ecommerce storefront, and the stored copyright policy affirmatively **excludes** storefront/commercial image use absent separate supplier/rights-holder authorisation.

## CJ's general own-store (dropship) position vs our documented evidence
CJ's general dropshipping model does commonly permit a merchant to use a product's supplier imagery to sell **that** product on the merchant's **own** store, subject to individual copyright and brand authorisation. That is a true general statement — **but it is not recorded as product-specific documented evidence in our system**, and our own copyright policy currently treats supplier images as not storefront-cleared. Per the founder instruction ("record permissions only when supported by evidence; do not create blanket supplier image permissions"), a general policy statement is **not** a sufficient basis to record a permission against a specific product.

## Per-product determination (products that have a renderable page)
| Product | Market | Branded? | Image rights on record | Qualifies for own-store image display on documented evidence? |
|---|---|---|---|---|
| 3 Channel Dash Cam | US | **No** (generic) | supplier gallery `SUPPLIER_PROVIDED` (no rights-registry record) | **No** — non-branded ✓ but no documented storefront/own-store image authorisation |
| cool mist humidifier | GB | No | `MARKETPLACE_PUBLIC_LISTING` + GENERATED/IN_REVIEW | No |
| digital picture frame | GB | No | `MARKETPLACE_PUBLIC_LISTING` | No |
| kids nightlight projector | US | No | `MARKETPLACE_PUBLIC_LISTING` + `SUPPLIER_PROVIDED` + GENERATED/IN_REVIEW/PRODUCT_CARD pending review | No |
| over door shoe organizer | GB | No | `MARKETPLACE_PUBLIC_LISTING` | No |
| red light therapy led mask | GB | No | `MARKETPLACE_PUBLIC_LISTING` | No |
| silicone kitchen widget | US | No | none on record | No |
| Ninja 3-in-1 Food Processor | GB | **Yes** (brand) | `PROVIDER_DISCOVERY_REFERENCE` | No — branded (brand authorisation required) |
| Shark PowerPro / Shark BlastBoss | US/DE | **Yes** (brand) | `PROVIDER_DISCOVERY_REFERENCE` | No — branded |

`commerce_supplier_image_rights` is **empty for every product**; no `FIRST_PARTY_OWNED` or approved `SUPPLIER_AUTHORIZED` image is tied to any page. The dash cam clears the **non-branded** test but **fails the documented-rights test** for own-store commercial image display.

## Determination
**No existing workspace product has sufficient documented rights for founder-owned commercial image display.** Recording a storefront image permission now would be unsupported by evidence (and would contradict the recorded reference-only / not-storefront-cleared status) — so **nothing was recorded**. No enquiry was sent (the CJ channel + BE267 draft are preserved; no duplication). PAL not bypassed. mig_586/587 and their verified 10/10 tests preserved.

## Smallest paths forward (founder's choice)
**(A) Bounded demonstration with founder-owned product photography — preferred, $0, cleanest.** The founder uploads photos they own of the product. These are recorded `FIRST_PARTY_OWNED` (evidence = founder upload), which the preview contract (`fn_storefront_preview_contract`, mig_586) **already** resolves to `display_authorized=true`. The only remaining code is a small contract addition to surface owned product images alongside the supplier gallery (storage-ref signing) — to be built once this path is chosen, not speculatively.

**(B) Product-specific CJ/supplier own-store authorisation — if supplier images are to be used.** A documented authorisation (e.g. the CJ dropship-terms clause applied to this generic product, or a supplier declaration) that the dash cam's supplier images (CJ pid `1980170173102026754`) may be used on Strateloq's **own** retail store to sell that product. Recorded in `commerce_supplier_image_rights` **scoped to this product** (`permission_scope='OWN_STORE_RETAIL_SELL_PRODUCT'`, `decision='ALLOW'`, `licence_evidence=<reference>`) — **not** a blanket CJ grant. The contract already honours an un-revoked `ALLOW*` record. The founder must **provide or point to** that document (no new enquiry will be sent).

## Controls
Recorded no permission (no supporting evidence); no blanket permission; no duplicate enquiry; PAL intact; mig_586/587 preserved (10/10). No paid generation, no production deployment, nothing published. The SaaS platform's existing image-withholding is unchanged and correct.

---

## Original CJ email retrieved (2026-12-30) — reconciliation + clearance pathway

The founder independently retrieved the original **22 November 2026** CJ email, verbatim:

> "While images on CJ product pages can generally be used for selling the corresponding product on your own store, using them in a third-party paid research/SaaS context does not automatically grant commercial licensing rights. We do not issue written commercial licenses or authorization letters for product images. You must verify copyright and brand authorization for each image individually before displaying them in your platform to avoid infringement risks."

**Reconciliation:**
- **Own-store selling** — CJ images *can generally be used* to sell the corresponding product on your own store → supports the **founder-owned retail storefront** (and the approved **TikTok Shop** merchant channel).
- **SaaS research context** — does not automatically grant commercial licensing → the SaaS platform keeps withholding (consistent with `catalogue_source_rights.CJ` and the copyright policy; no conflict — different context).
- **No licence letters** — CJ issues **none**, so the prior "obtain a CJ authorization document" (option B) is **unobtainable by design**; do not seek one.
- **Per-image verification is the gating obligation** — Strateloq must verify **copyright + brand authorization for each image individually** before display.
- **Neither** the general own-store permission **nor** the SaaS research permission constitutes individual product-image authorization. (Confirmed.)
- **Copyright-policy reconciliation** — §4's phrase "ecommerce storefronts" governs *subscribers'* use of research images and Strateloq's *SaaS* display; it does **not** govern the founder acting as an authorized **merchant** on its own store / TikTok Shop, which operates under CJ's own-store permission + per-image verification. A one-line clarifying footnote distinguishing "subscriber/SaaS display" from "founder-merchant own-store sale" is **proposed for founder approval** (not edited unilaterally — it is a legal policy).

**Product-specific clearance pathway (no duplicate enquiries):**
1. Select a **non-branded** product.
2. Perform the **individual per-image copyright + brand check** on each supplier image (generic product shot; no third-party trademark/brand/copyrighted work).
3. Leverage the **approved TikTok Shop merchant status** — listing the product on TikTok Shop runs TikTok's own IP/brand listing review, a concrete product-specific, platform-verified clearance signal for the own-channel sale.
4. Record the result **per image** via `fn_record_verified_product_image_clearance(page_id, image_refs[], scope, evidence)` (**mig_588**): founder-only; own-merchant scope only (`OWN_STORE_RETAIL_SELL_PRODUCT` / `OWN_CHANNEL_TIKTOK_SHOP`); specific URLs only (no wildcard); only images belonging to the product's own gallery; evidence must assert `copyright_verified`, `brand_verified`, `basis`, `verified_by`, `verified_on`. The existing preview contract (mig_586) then surfaces those images as `display_authorized=true` automatically. **No CJ enquiry is sent.**

Verified this session: non-founder → forbidden; bad/SaaS scope → rejected; blank/wildcard refs → rejected; missing evidence → rejected; non-gallery URL → recorded 0; `commerce_supplier_image_rights` still **0 rows** (nothing recorded without genuine verification); mig_586/mig_587 selftest still **pass (10/10)**.

**Proposed product (for clearance or founder-owned photography):** the **3-Channel Dash Cam** (`page ae458526`, product `66b60d77`, **US**) — the single strongest eligible product: genuinely **non-branded** (generic; no third-party trademark), complete claim-safe page, viable economics, defined market, 8 supplier images. Natural subject for either (a) per-image verification + TikTok-Shop-channel clearance, or (b) founder-owned photography (uploads record as `FIRST_PARTY_OWNED`; a small owned-image surfacing step to be added then).

