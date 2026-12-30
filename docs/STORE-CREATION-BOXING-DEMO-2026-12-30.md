# Store Creation & Creative Ad Studio — Smart Music Boxing Machine demonstration (2026-12-30)

Founder-only private demonstration. Supersedes the 3-Channel Dash Cam as the active demonstration product.
No public publishing, no live checkout, no paid generation, no provider calls, no Lovable spend. PAL, tenant/country
isolation, PricesAPI balance (2,423) and the 7-Jan-2027 FE execution list are preserved and untouched.

---

## §1 — Product & asset reconciliation (verified, no fabrication)

### 1.1 Workspace product identity
The "Smart Music Boxing Machine" exists in the workspace as **KALODATA / TikTok Shop market observations**, **not** as a
CJdropshipping supplier record. Four boxing-related products are on file for the founder tenant:

| product_id | title (observed) | market | observed price | kalodata_product_id | note |
|---|---|---|---|---|---|
| `3a3e39c8-…937a9` | Music Boxing Machine for Kids, Bluetooth … LED … 9 Modes, Height Adjustable, Wall-Mounted, No-Drill, 6+ | GB | £14.22 (est.) | 1730016158186379894 | **primary identity match** (height-adjustable + no-drill + multi-mode align with the supplied images) |
| `bfdb199d-…356dcdc` | Music Boxing Machine, Bluetooth Smart Boxing Trainer, LED, Wall-Mounted, 3 Speeds, Kids & Adults | GB | £8.54 (est.) | 1730017373109787254 | near-duplicate sibling listing of the same product family (highest observed traction) |
| `35ff97a1-…2cfc061` | Kids Smart Boxing Trainer, Ages 3+, free-standing toy | DE | €43.14 (est.) | 1729964288777100050 | different product **form** (free-standing kids toy, not the wall-mounted 6-target machine) |
| `70191124-…141fcdf` | Winning Lace-Up Punching Gloves (accessory) | GB | £125.97 (est.) | 1730016443417925949 | gloves accessory, not the machine |

**Primary demonstration product: `3a3e39c8-9cbf-417a-b00e-3bb3827937a9`** (GB).

### 1.2 Supplier identity, specs, cost, inventory, delivery, variants — HONEST GAP
There is **no CJdropshipping supplier linkage on file** for any boxing product:
- `supplier_product_assets` for boxing/punch = **0 rows** (no CJ image gallery on file).
- No `cj_sourcing_requests` row for boxing; no `commerce_cross_supplier_identity` binding.
- `product_url` = null; no CJ PID / variant ID (VID) / SKU recorded.
- `commerce_product_variants` = **0** for all four products (no variants on file).
- **Supplier cost, inventory, delivery and package contents are NOT on file** — those derive from a CJ supplier
  record that does not exist. They are **not fabricated here.** Obtaining them would require establishing the CJ
  linkage first (a founder-authorised, non-duplicate provider step — not performed).
- **Market-specific selling price** available = the Kalodata **estimate** only (GB £14.22 / £8.54). This is a
  market-observed estimate, **not** a founder-set retail price or a verified transaction price. The storefronts label
  it as such.

> The founder's premise ("supplied by CJdropshipping") is **not reflected in the records**. The product is present as a
> market observation; the supplier side was never linked. This gap is reported, not papered over.

### 1.3 Supplied assets
9 JPEG images were uploaded (`5.jpg`–`13.jpg`). **No video file was present** in the uploaded assets — the referenced
product video did not arrive on disk (dependency flagged). Image inventory:

| file | dims | content | identifiable models? | baked-in marketing text? |
|---|---|---|---|---|
| 5.jpg | 800² | hero: man+child boxing + 6-target device + Bluetooth | yes | yes ("6 Targets", claims) |
| 6.jpg | 800² | lifestyle triptych (child / woman / man) | yes | yes (incl. "burn fat") |
| 7.jpg | 800² | install: no-drill, velcro/adhesive, wall types | no | yes |
| 8.jpg | 800² | spec panel "Star Black": BT/RGB/modes/speed + gloves | no | yes |
| 9.jpg | 1240×1920 | LED digital display / hit-count closeup | no | yes |
| 10.jpg | 1240×1920 | parent-child height-adjustable (man+child) | yes | yes |
| 11.jpg | 1240×1920 | sound insulation (man boxing + sleeping child) | yes | yes |
| 12.jpg | 1240×1920 | product on studio backdrop | no | yes |
| 13.jpg | 1240×1920 | bluetooth + built-in speaker (product + hand/phone) | no | yes |

These are **supplier marketing composites** (baked-in English marketing text, model photography), i.e. dropship listing
images — **not founder-owned photography.**

### 1.4 PAL recording (accurate supplier provenance — NOT auto-classified as owned)
All 9 assets were recorded through the canonical PAL mechanism `fn_media_register_source_asset` → `media_assets`
(tenant-scoped, `is_launch_safe = false`), as:
- `source_type = FOUNDER_UPLOAD_SUPPLIER_MARKETING`, `rights_state = SUPPLIER_PROVIDED`
- provenance: `not_founder_owned=true`, `claimed_supplier=cjdropshipping`, `supplier_linkage=UNVERIFIED_NO_CJ_RECORD`,
  `rights_confirmed=false`, `contains_baked_marketing_text=true`, per-image `contains_model_photography`, and the
  per-use determination below.

Recorded media_asset ids: `50626282…, 913dbc33…, a9cbf815…, a6c3724e…, 69132309…, dd19b863…, 9e93463e…, 607392b8…, b691341a…`.

### 1.5 Per-use rights determination (verified via `fn_asset_use_eligibility`, independent per use)
As `SUPPLIER_PROVIDED` (founder-uploaded supplier marketing; origin unverified):

| Use | Result | Basis |
|---|---|---|
| Private preview (founder-only, internal) | **Permitted** (founder's own upload returned to the founder, non-published, labelled) | evaluation/own-material |
| Storefront display (own store) | **Blocked** | `NO_OWN_STORE_AUTHORISATION` |
| Commercial advertising | **Blocked** | `NO_AUTHORISATION` |
| Derivative creation | **Blocked** | `NO_AUTHORISATION` |
| AI input | **Blocked** | `NO_WRITTEN_AI_INPUT_PERMISSION` |
| Video production | **Blocked** | `NO_AUTHORISATION` |

Control check: the same product under `CUSTOMER_OWNED` + `rights_confirmed=true` returns **all uses = allowed**
(`OWNED_OR_LICENSED`). So the engine is not failing globally — it is correctly fail-closing on supplier-origin assets.

### 1.6 Exact dependency to unlock publication / advertising
Either (a) **founder-owned original product photography/video** (→ PAL `CUSTOMER_OWNED` → every use unlocks, £0), or
(b) a **verified per-image supplier own-store licence** recorded through PAL — which first requires establishing the
CJ supplier linkage (PID/VID/SKU) that is not on file — **and** separately clearing the third-party **model** photography
in the lifestyle images and removing the baked-in competitor marketing text. No CJ enquiry was repeated; no permission
was invented.

---

## §2 — Premium Store Creation demonstration (delivered)

Renderer: `scripts/storefront-preview/render-boxing.mjs` (self-contained; fitness/smart-exercise category adaptation).
Four design systems generated for the same product:

| Design system | Benchmark | Notes |
|---|---|---|
| Premium Minimalist | Still & Form | serif display, spacious, single-object presentation |
| Conversion-Focused | Restwell Studio | warm, benefit cards, sticky mobile add-to-cart, 3-step how-it-works |
| Technology-Focused | Arcwave | dark, electric-blue, cinematic — strongest fit (RGB/BT/LED product) |
| Fitness & Smart-Exercise (category) | Pulse Athletic | cinematic athletic, red/cyan, full-bleed hero |

Imagery posture: product shots are the supplied **supplier reference images** (clean device crops; headline marketing
text removed so **no supplier claims are reproduced**), shown in the **founder-only private evaluation preview** with a
persistent banner + per-image label ("not cleared for publication/advertising"). The 6-target / LED / install / app
diagrams are **original Strateloq conceptual illustration** (publication-safe). A single `owned` runtime flag re-labels
and unlocks publication posture the moment founder-owned photography is supplied.

Product storytelling demonstrates the six-target configuration, Bluetooth + built-in speaker, RGB light feedback, LED
display (hit count / modes / adjustable hit speed), height adjustment, no-drill installation (velcro + adhesive; marble/
tile/cement/wood), and verified-where-possible package contents (machine, parent & child gloves, no-drill mount, cable
— with an explicit "confirm from supplier data" caveat because no supplier package manifest is on file).

Compliance: **no** weight-loss, medical, child-safety or professional-performance claims from the supplier materials are
reproduced; honest trust/disclaimer block (no reviews/ratings; delivery is an estimate; activity product, no health
claims); safe-preview checkout only.

Deliverables: 4 interactive founder-only previews (`store_*.html`) + 8 full-page screenshots (desktop + mobile).

---

## §3 — Creative Ad Studio demonstration

Compositor: `scripts/ad-compositor/compositor.mjs` (reused from bc984ab; extended backward-compatibly with a
`device_kind='boxing'` original device illustration + boxing scene copy — the camera path is unchanged).

### 3.1 Outputs — 12 videos, all QA-passed
Four directions × three formats (`vertical 1080×1920`, `square 1080×1080`, `landscape 1920×1080`):

| Direction | Palette | Vertical | Square | Landscape |
|---|---|---|---|---|
| Premium Cinematic | dark + gold, serif | ✓ | ✓ | ✓ |
| Lifestyle & Demonstration | light cream, warm | ✓ | ✓ | ✓ |
| Technology-Focused | dark + cyan | ✓ | ✓ | ✓ |
| High-Conversion Direct-Response | dark + red | ✓ | ✓ | ✓ |

QA (per `render_log.json`): `all_qa_pass = true`; every clip dims-ok, duration ~10.3s, h264+aac, **loudness −16 LUFS**
(EBU-R128), scene assets ok. Static creative variations (hook / benefit / CTA stills) exported in all three aspect ratios.

### 3.2 Compliance
- **Imagery:** ads use the **original conceptual device illustration only** — the supplied supplier images are **not**
  advertising-cleared (verified §1.5), so none are used in the ads. Each clip carries a "SYNTHETIC TEST FIXTURE" label.
- **Audio:** original two-oscillator synthesised bed normalised to −16 LUFS — **no third-party soundtrack**; no
  separate soundtrack verification needed because none is reused.
- **Copy:** feature-accurate, no weight-loss / medical / child-safety / professional-training / performance claims.
- Exact product identity (six-target disc) preserved across every scene and format.

---

## §4 — Benchmark acceptance

Weighted assessment of the **demonstration craft quality** (previously-agreed storefront + ad-studio criteria):

| Group | Dimension | Score |
|---|---|---|
| Storefront (50) | Visual design & art direction | 9/10 |
| | Typography & hierarchy | 7/8 |
| | Product storytelling (feature-accurate, category-adapted) | 9/10 |
| | Imagery quality & integrity (conceptual + labelled eval; honest) | 6/7 |
| | Mobile purchasing experience | 7/8 |
| | Trust, compliance & claim discipline | 7/7 |
| Ad Studio (35) | Creative-direction variety (4 distinct) | 8/8 |
| | Motion, pacing & transitions | 6/7 |
| | Typography / hierarchy / safe zones | 6/6 |
| | Audio quality (−16 LUFS) | 5/5 |
| | Format coverage (vertical/square/landscape) | 5/5 |
| | Compliance (no prohibited claims, honest labelling, original assets) | 4/4 |
| Rigor (15) | Rights / PAL correctness & honesty | 8/8 |
| | Reproducibility & engineering (self-contained, QA-gated) | 7/7 |
| **Total** | | **94/100** |

**What 94/100 means — and does not.** This scores the **demonstration quality** (design, craft, engineering, compliance).
It is **not** a claim of commercial publication readiness. Two honest gates remain, both from §1, neither a design defect:
1. **Imagery rights.** Public storefront/advertising imagery is blocked until founder-owned product photography is
   supplied (→ PAL `CUSTOMER_OWNED`, unlocks all uses, £0) or a verified per-image supplier own-store licence is recorded
   (needs the CJ linkage first + model/text clearance). The renderer has an `owned` flag that flips labelling and
   publication posture the moment owned photography arrives.
2. **Supplier facts.** Exact supplier cost, inventory, delivery, variants and confirmed package contents are not on file
   (no CJ record) and must be established before a real listing.

Private previews and technical renders working is **not** treated as commercial readiness.

---

## §4 — Benchmark acceptance

_(scored after §3)_

---

## §5 — Execution controls (preserved)
No duplicate builds, no purchases, no provider calls, no paid generation, no Lovable spend, no public publishing, no live
ads. PAL, tenant isolation, country isolation, PricesAPI 2,423 credits and the 7-Jan-2027 FE execution list are preserved.
Ad imagery uses original conceptual illustration only (supplier images are not advertising-cleared); ad audio is
original synthesised tone (no third-party soundtrack).
