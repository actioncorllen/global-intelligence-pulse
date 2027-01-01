# PIA — autonomous supplier resolution reconciliation + four-gate eligibility (2027-01-01)

From commit `59f0dcf`. Reused existing supplier infrastructure; no new integrations, no chargeable supplier calls, no image
generation. Budget untouched (≈ **$1.73 committed / $1.27 remaining** of $3; supplier credits untouched). PIA.01–PIA.11 OPEN.

## §1 Existing supplier infrastructure — reconciled (not duplicated)
Authoritative tables in use: `commerce_supplier_products` (catalogue), `commerce_concrete_supplier_resolution`
(opportunity_product → supplier product), `supplier_product_assets` (supplier images), `commerce_supplier_image_rights`
(per-image rights), `catalogue_source_rights`, `cj_sourcing_requests` / `cj_execution_audit` (CJ call audit),
`commerce_supplier_provider_config`, `discovery_runs` (authoritative discovery membership). Providers present: CJ / cjdropshipping.
State: **20** resolutions (3 bound). All 3 bound are cjdropshipping-sourced catalogue products (a phone camera clip + two
sofa-patch rows), **not** My Searches discoveries (`has_run=false`) and with **zero supplier image assets**.

## §2 Resolve `bfdb199d` (priority) — exact match NOT established from existing records
- The existing catalogue contains one boxing machine: CJ `1784482406418886656` (SKU `CJYD2023018`, "Music Boxing Machine
  Smart Home Fitness…", $17.54). **Image-verified against `bfdb199d`: it is a DIFFERENT variant** — round black housing with
  six RED shield-shaped pads, central spoke hub, side "888" display — vs `bfdb199d`'s gunmetal segmented housing, six grey
  three-section pads, central "500" LCD, multicolour radial LEDs. Per "exact match only / not title-based", **rejected**.
- No supplier resolution exists for `bfdb199d`. Establishing an exact match requires a **new chargeable CJ/AliExpress API
  search** (the existing catalogue does not contain this variant) — deferred per §6 pending authorisation.
- Other My Searches discoveries with resolutions (EcoFlow, Shark vacuum, ski-mask, humidifier, star projectors, …) all have
  no catalogue image and no supplier assets (`cat_has_img=false`, `sup_assets=0`) — none currently image-backed.

## §3 Supplier matching vs commercial rights — kept separate
The CJ catalogue boxing row has **no recorded image-rights decision** (`commerce_supplier_image_rights` = 0 rows) and no
imported assets. Supplier integration does not by itself grant unrestricted imagery rights; PAL preserved. Where supplier
photographs are restricted, the compliant path is independently-authored representations from verified specifications — but
only once an exact supplier match establishes those verified specs (not yet established for `bfdb199d`).

## §4 My Searches membership gate — corrected (authoritative relationship, not a single label or image)
`fn_pia_is_my_searches_product` now requires: linked to an authoritative **discovery run** (`source_run_id ∈ discovery_runs`)
**and** platform-reported (`provenance.product <> INFERRED`, `candidate_method <> product_entity_resolution`). It no longer
requires a discovery image, so legitimate discoveries with incomplete imagery still qualify. Verified: `bfdb199d` →
`is_my_searches=true` (even though membership no longer depends on its image); the reddit nightlight → `false` (inferred
entity-resolution), **despite** also being in a discovery run — proving membership isn't decided by run-presence or a label alone.

**Four gates are now separate** (`fn_pia_four_gate_report`):
1. Discovery membership · 2. Supplier resolution · 3. Visual-evidence sufficiency (+ usable-as-input) · 4. Commercial rights.
`bfdb199d`: gate 1 **PASS**, gate 2 FAIL (no exact match), gate 3 FAIL (restricted discovery only — not a lawful input),
gate 4 UNCONFIRMED → generation correctly **blocked** (`COMMERCIAL_RIGHTS_UNCONFIRMED`).

## §5 Five-image package — ready, gated
The permanent five-image engine (`fn_pia_commercial_package_spec`, 8 acceptance gates, formats, native 2K/4K) is in place and
runs the moment a My Searches product passes all four gates. No product passes today, so no generation ran.

## §6 Budget & completion
Exhausted existing catalogue + non-chargeable operations. **No chargeable supplier calls**, **no image generation**; image
budget (~$1.27) and supplier credits preserved.

### Genuine blocker (escalation) — founder decision
No My Searches discovery currently has an exact, rights-cleared, image-backed supplier resolution in the existing catalogue.
To make `bfdb199d` eligible for the five-image package, one of:
1. **Authorise a chargeable CJ/AliExpress exact-match search** for `bfdb199d`'s variant (spend supplier credits) — the existing
   catalogue's boxing row is a different model; or
2. **Confirm the exact CJ/AliExpress product (PID/VID/SKU)** for `bfdb199d`'s variant so authorised evidence is imported
   non-chargeably; or
3. **First-party capture** (`CUSTOMER_OWNED`) — optional, not a routine requirement.
On any of these, the engine auto-verifies the exact match, establishes verified specs + commercial rights, and generates +
validates the five-image package within the remaining budget. PIA.01–PIA.11 remain OPEN.
