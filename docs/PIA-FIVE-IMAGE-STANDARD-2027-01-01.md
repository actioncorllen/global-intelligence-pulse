# PIA — permanent five-image commercial package standard + My Searches generation gate (2027-01-01)

From commit `5b54b75`. Preserves the product-binding architecture. No paid generation this turn; budget untouched
(≈ **$1.73 committed / $1.27 remaining** of $3). PIA.01–PIA.11 + the 7-Jan FE list remain **OPEN**.

## Correction applied
The engine generates **only for products discovered in My Searches**. The reddit-sourced "kids nightlight projector"
(`e453eed4`) is an **inferred entity-resolution catalogue record** (`provenance.product = INFERRED`,
`candidate_method = product_entity_resolution`, no discovery image), **not** a My Searches discovery — it was wrongly
considered as a demo candidate and has been excluded. Genuine My Searches discoveries are `PLATFORM_REPORTED` with a
discovery reference image (e.g. the boxing machine `bfdb199d`).

## §3/§6 Permanent five-image package (reusable, category-independent) — built
`fn_pia_commercial_package_spec(product_id)` returns the minimum five, each individually composed (never cropped/rotated/
duplicated), with per-deliverable creative direction from `fn_pia_image_creative_direction`:
1. Front-facing standalone studio (1:1) · 2. Three-quarter-angle (1:1) · 3. Alternative-angle showing verified construction
(4:5) · 4. High-resolution macro/detail of verified features & materials (1:1) · 5. Product-in-action in a product-appropriate
environment (16:9). Formats: 1:1 / 4:5 / 9:16 / 16:9, each composed individually; native 2K/4K retained.
`fn_pia_package_acceptance_gates()` encodes the eight gates (exact workspace product + variant binding · independent identity
validation · photographic realism · premium benchmark comparison · cross-image consistency · technical quality · rights &
provenance · founder acceptance), threshold 90, critical identity/rights override, auto-reject+correct within retry/budget
limits, and the no-false-conversion-claim rule. `fn_pia_five_image_selftest` → **ok:true**.

## §2 My Searches generation gate — built
`fn_pia_is_my_searches_product(product_id)`: a discovery requires `source_run_id`, `provenance.product <> INFERRED`,
`candidate_method <> product_entity_resolution`, and ≥1 discovery image. `fn_pia_assert_generation_binding` now rejects
`NOT_A_MY_SEARCHES_PRODUCT` first, then `TITLE_MISMATCH`, then `COMMERCIAL_RIGHTS_UNCONFIRMED`. Verified: the nightlight is
rejected; the boxing (My Searches) is accepted as a product but blocked on rights.

## §2/§5 Authorised reference pathway — investigated, honest finding
- `bfdb199d` (the selected boxing machine) has **no** supplier link — only one research-display-only Kalodata discovery image.
- Across **all** My Searches discovered products (kalodata 917, dataforseo_merchant 160, fastmoss 47, …), **zero** carry an
  authorised supplier link or `SUPPLIER_PROVIDED` evidence. The only supplier-linked record in the workspace is the excluded
  non-My-Searches nightlight.
- Authorised supplier evidence is now recognised as commercial-rights CONFIRMED (`fn_pia_commercial_rights_state`:
  `SUPPLIER_PROVIDED` + a confirmed supplier link → CONFIRMED), so a My Searches product **will** become eligible the moment it
  is resolved to an exact supplier match — but none is today.

## §8 Eligibility outcome — no generation (correct)
No My Searches discovered product is currently eligible for commercial generation: all have only restricted discovery imagery
(not a lawful generation input), and none has an authorised supplier/licensed pathway. Per §6/§8 the engine holds generation
**blocked**; no budget was spent. The previously-delivered boxing images were of the wrong product (`3a3e39c8`) and/or derived
from restricted imagery — not commercial clearances.

### Precise unresolved requirement (founder decision)
To produce the five-image package for a My Searches product (e.g. the selected `bfdb199d`), establish authorised evidence —
without routine manual uploads as the standing workflow, but as a one-time per-product rights step:
1. **Confirm an exact supplier match** — provide/confirm the CJ or AliExpress product (supplier PID/VID/SKU) for the My
   Searches product, so authorised `SUPPLIER_PROVIDED` evidence is imported (exact match only; entity-resolution inference is
   not accepted, as it produced the non-My-Searches nightlight); **or**
2. **First-party capture** — founder product photography recorded as `CUSTOMER_OWNED`.
On either, the engine auto-extracts verified specs from the authorised evidence and generates + validates the five-image
package within the remaining budget (~5 × ~$0.07 ≈ $0.35). Restricted Kalodata imagery is never used as a generation input.

## §7 Downstream integration (unchanged, preserved)
The approved package registers `FIRST_PARTY_OWNED` and is consumed by Premium Creative Studio, Product-in-Action Studio,
Premium Store Building AI, Meta/TikTok ad infrastructure and Shopify publishing — all preserving the exact selected-product
identity + PAL. No downstream regeneration or manual transfer.
