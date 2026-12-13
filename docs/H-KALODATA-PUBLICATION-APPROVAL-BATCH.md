# Kalodata Research-Catalogue Publication Approval Batch (Assignment H4)

**Date:** 2026-12-13 · **Prepared by:** Claude (Opus 4.8) · **Status:** PENDING FOUNDER LINE-BY-LINE APPROVAL — nothing published.

`candidate_source_enabled=false` for KALODATA is CORRECT and unchanged (Kalodata is market-intelligence, not a supplier). The governed publication function `fn_catalogue_publish` permits eligible Kalodata **research** products on the basis of `display_derived_cleared=TRUE` (recorded, Andrew Lin 2026-11-11) + the brand/IP gate + market eligibility — NOT on `candidate_source_enabled`. Publication here means adding a product to the **research catalogue** subscribers can research / compare / save / monitor. It is NOT a store listing, NOT an ad, NOT a winner, NOT a profit claim.

## Screening funnel (full inventory incl. the 73 new, deduped by Kalodata product id)
- **235** distinct Kalodata products (by `kalodata_product_id`), all markets GB/US/DE/ES/FR/IT/MY/PH/SG.
- **147** pass the corrected brand/IP classifier (`fn_is_branded_or_ip_sensitive` GENERIC_OK) + compliance (`fn_compliance_pregate` not RESTRICTED). **0** compliance-restricted.
- **138** of those are image-cached (H3).
- **After manual curation for genuine generic + sourceable + coherent product identity: ≈8** (below).

**Honest headline finding:** the Kalodata Product-Rank "top sellers" pool is overwhelmingly **branded cosmetics/fragrance/apparel, creator-exclusive drops, and live-sale / advent / mystery bundles** — categories unsuitable for a generic, sourceable research catalogue. The "147 GENERIC_OK" is an over-count driven by brand-registry gaps (the classifier does not yet know many niche TikTok-Shop brands/creators). Genuinely generic publication candidates are **few**. This reinforces that Kalodata is a market-intelligence signal, not a generic-product supply source.

## Four required distinctions (apply to EVERY record below)
| Dimension | Status for these records |
|---|---|
| Estimated TikTok Shop sales / GMV | **NOT PERSISTED.** Discovery ranked by `revenue_growth_rate` DESC; per-product GMV/units require the Product Detail endpoint (chargeable) and are not stored. No sales number is attached. |
| Category demand | Kalodata **ESTIMATE** (`provenance=PLATFORM_REPORTED`); category field is the ingestion constant `tiktok_shop`, so the real product category is **UNKNOWN** (per G3 — product/rank returns no hierarchy). |
| Supplier-native identity | TikTok-Shop `kalodata_product_id` only — an identifier, **NOT independently verified** product identity. |
| Independently verified product identity | **NONE.** No GTIN/UPC/official-URL verification performed. |

## Individual publication approval records (8) — ELIGIBLE, pending approval
All: brand=GENERIC_OK; compliance=UNKNOWN (research allowed; store/ads fail-closed until evidence); image_cached=YES (private research bucket, REFERENCE_ONLY); publish-eligibility = ELIGIBLE via `fn_catalogue_publish` (display_derived_cleared TRUE + brand/IP pass + market ecommerce_eligible); catalogue image_state at publish = **PENDING_AUTHORIZED_MEDIA** (research-display caching ≠ catalogue-redistribution rights; Kalodata `commercial_redistribution=false`).

| # | Market | Product (title, trimmed) | product_id | kalodata_product_id | Recommend |
|---|---|---|---|---|---|
| 1 | US | 160-Ct 13-Gal Drawstring Garbage Bags / Trash Bags | `0c1b07e3-45c9-46bd-b223-e035551fb6f0` | 1732815072448910146 | APPROVE (strong generic household) |
| 2 | US | Kittens XL Hair Towel Wrap | `e5413704-b252-4463-ab45-1be1a48655c7` | 1732762990517456946 | APPROVE (generic home/beauty accessory) |
| 3 | US | Satin Pillowcase (Kittens) | `0ded9b6d-51bc-45fa-a676-27f66222c1b6` | 1732767738881871922 | APPROVE (generic home textile) |
| 4 | DE | 4L Mini-Kühlschrank / mini fridge (cool+warm, AC/DC) | `6fd164b8-d7ce-402e-b8b2-6c144631a09d` | 1730003328834639906 | APPROVE (generic electronics; store/ads gated on safety evidence) |
| 5 | DE | Kabelloser elektrischer Druckluftreiniger / cordless air duster | `69df10ac-f5b1-4efc-afe8-951aa2e1a7ba` | 1730017620358568876 | APPROVE (generic; lithium → store/ads need safety evidence) |
| 6 | DE | Kabellose USB Lunchbox 7200 mAh (heated) | `2bfcf383-3235-45cb-b7ca-b8ccd773f6ee` | 1729999084768172972 | APPROVE (generic; lithium → store/ads need safety evidence) |
| 7 | DE | DIY-Squishy-Bastelset (Baozi-form craft kit) | `209e24bd-09b7-4108-84a1-10653cb5bca6` | 1729989272901097791 | REVIEW (kids craft — child-safety review before store/ads) |
| 8 | DE | Interactive Projector Shooting Game Set (indoor toy) | `9ce2beea-9aa8-4aa6-9803-4c5b4f92bb71` | 1730024198898555850 | APPROVE (generic novelty toy) |

Records 4–7 are generic but carry an ELEVATED store/advertising posture (electronics with lithium cells, or a children's item): research publication is fine; store/ads remain fail-closed until safety/conformity evidence, per `fn_compliance_pregate`.

## Excluded, with reasons (not in the batch)
- **89 brand-flagged** by the classifier (GTA/PS5/One Piece/Ninja lines/etc. from mig_466) — excluded.
- **Registry-gap brands/creators the classifier missed** (manually excluded; recommend founder review before adding to `commerce_product_brand_registry` — NOT bulk-added): *P. Louise, d'Alba, BPerfect, Cult Beauty, Legami, MYDORA GOLD, Rayhaan, blk cosmetics, GRWM Cosmetics, Chayra Beauty, epii, Angeline, Ariat, Cecotec, Halara, Beckett, Trespass, Kaiia, Aurawell, Nurly, Ohvola, Issy, bare "Ninja" (SharkNinja).*
- **Bundles / mystery / live-sale / advent listings** ("Advent Calendar", "Christmas Present/Box", "PR Box", "Super Surprise Bundle", "FYNE Friday 3 for £25", "MUG MEGA SALE LIVE ONLY", "live auction womenswear", "Brand New Sneakers (Listen For Size)", "Rare cards") — not a single identifiable sourceable product; excluded.
- **Apparel / cosmetics / fragrance** dominating the pool — out of scope for a generic sourceable catalogue at this stage; excluded.

## Founder actions
1. **Approve** records line-by-line (or a subset). On approval, publish each via `fn_catalogue_publish(<product_id>, <market>, '<founder>')`. Image shows as `PENDING_AUTHORIZED_MEDIA` in the shared catalogue (research-display caching does not grant catalogue-redistribution rights).
2. **Optionally** add the registry-gap brand tokens above (after review) so future pilot batches auto-exclude them.
3. No shared publication occurs without (1).
