# PIA — workspace product-identity binding correction (2027-01-01)

From commit `9d8b7fe`. Preserves all prior PIA infrastructure + quality-upgrade work. No paid generation this turn; budget
untouched (≈ **$1.73 committed / $1.27 remaining** of $3). PIA.01–PIA.11 + the 7-Jan FE list remain **OPEN**.

## §1 Root cause — INCORRECT WORKSPACE PRODUCT ID (established from data lineage, not assumed)
My Searches contains four boxing-related products. The founder's **selected** product is:
- **`bfdb199d-3d28-4eff-95e1-7e7d5356dcdc`** — "Music Boxing Machine, Bluetooth Smart Boxing Trainer with LED Lights &
  Gloves, Wall-Mounted Punching Pad, 3 Speeds, Gift for Kids & Adults" — **£8.54 GBP, GB, Kalodata**. Its discovery image
  (`5e534db7…`) shows a **segmented circular gunmetal housing, six grey pads each split into three pie-slice sections, a
  central rectangular LCD ("500") with buttons, multicolour radial LED spokes** — matching the founder's screenshot.

All prior PIA work (v5, the v6 "correction") was bound to a **different** product:
- **`3a3e39c8-9cbf-417a-b00e-3bb3827937a9`** — "Music Boxing Machine **for Kids**… 9 Modes… Age 6+" — **£14.22 GBP, GB**. Its
  discovery image (`2c9b5a13…`) shows the keyhole-pad / petal-body design.

**Diagnosis:** not a rendering defect and not an identity-merge in the data — the two products are distinct rows with distinct
evidence. The engine was **bound to the wrong workspace product ID** (a similar-titled neighbour) in the pilot work. Ruled
out from the lineage: image↔product association is correct per row; no shared evidence asset (regression confirms); country
(GB) consistent; supplier (Kalodata) consistent; the discriminator is **title similarity + price** (£8.54 vs £14.22).

## §2 Permanent product-bound generation (mig `pia_product_binding_and_rights_discipline`)
- `fn_pia_product_binding(product_id)` returns the full chain — workspace_product_id · title · category · price/currency ·
  source · own evidence assets · identity tier · commercial-rights state — and asserts **evidence integrity** (every evidence
  row belongs to this exact product).
- `fn_pia_assert_generation_binding(product_id, expected_title?)` — the pre-paid-generation gate: rejects on
  `PRODUCT_NOT_FOUND`, `TITLE_MISMATCH_POSSIBLE_WRONG_PRODUCT`, or `COMMERCIAL_RIGHTS_UNCONFIRMED`. Never substitutes a product
  by similar title/function.

## §3 Product Asset Lock / quarantine
Identity resolution now **separates identity fidelity from commercial rights**. Because commercial clearance requires
CONFIRMED rights (real captured/licensed evidence), every asset derived only from research-display-only discovery imagery —
including the earlier 3a3e39c8 generated assets — is automatically **excluded from commercial selection** (commercial use =
false). Each asset stays bound to its own `product_id`; the binding gate blocks cross-product use before any paid run.

## §4 Automated evidence pipeline (rights-gated)
`fn_pia_evidence_acquisition_status(product_id)`: autonomous verified-spec extraction is `PERMITTED` only on rights-cleared
evidence; on research-display-only imagery it returns **`BLOCKED_RIGHTS`** with the compliant acquisition pathways (founder
first-party capture / explicit licence / confirmed supplier permission). Claude hand-authoring specs is a diagnostic stopgap,
explicitly **not** the production workflow; for `bfdb199d` no production facts were authored — it stays blocked pending a
rights-cleared pathway.

## §5 Commercial-rights discipline (tightened)
`fn_pia_identity_resolution_status` now returns `commercial_rights_state` and `exact_product_commercial_use_allowed=false`
for `DISCOVERY_IMAGE_OBSERVED` (new tier `identity_understood_rights_unconfirmed`). Research-display-only imagery is **never**
treated as an authorised generation input, and supplier/identity/commercial rights are **not** marked verified. This also
corrects the prior over-permissive stance (last turn's observed-evidence outputs were identity-fidelity demonstrations, not
commercial clearances).

## §6 Expenditure discipline — honoured
No paid boxing generation was initiated. The binding is established and the incorrect-product regression passes first; the
selected product's commercial rights are UNCONFIRMED, so it is **not eligible** for paid generation. Budget untouched.

## §7 Corrected-infrastructure demonstration (no generation — correctly blocked)
`fn_pia_product_binding_selftest('bfdb199d…','3a3e39c8…')` → **ok:true**:
- Selected product binds to its own evidence (integrity ok); tier `category_level`; `commercial_rights_state UNCONFIRMED`.
- The two similar boxing products remain **distinct** (no shared evidence asset → no merge/substitution).
- `generation_gate.allow=false` (`COMMERCIAL_RIGHTS_UNCONFIRMED`).
- `bfdb199d` acquisition → `BLOCKED_RIGHTS` + compliant pathways.
Reusable, category-independent: the same functions resolve + correctly block the wallet (different category) and every
workspace product; no product currently has CONFIRMED commercial rights, so all are correctly blocked pending rights. Nothing
hardcoded for the boxing machine. The actual selected-product evidence image was delivered privately to the founder for
verification (research-display-only; not committed, not a generation input).

## §8 Completion discipline
PIA.01–PIA.11 + the 7-Jan FE list preserved and **OPEN**. No completed builds repeated; no security weakened; benchmarks not
lowered. Commercial acceptance stays open until Strateloq generates imagery of the **actual selected** product — which now
requires a confirmed-rights evidence pathway for `bfdb199d`, not another paid run on unconfirmed rights.

### Founder decision needed
To produce commercial imagery of the selected `bfdb199d`, confirm a rights pathway: (a) upload founder first-party photography,
(b) provide an explicit licence for the discovery image, or (c) confirm supplier permission for commercial representation.
Until then the engine correctly holds commercial generation blocked.
