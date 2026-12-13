# Strateloq — Commercial Research Catalogue: Consolidated Publication Approval Batch (Assignment E §2)

**Prepared:** 2026-12-13 · **Author:** Claude (Opus 4.8) · **Status:** AWAITING FOUNDER APPROVAL (nothing published)

This batch is prepared for founder review per Assignment E §2. **No product has been published to
the subscriber-facing catalogue.** Projection into the research-product architecture and per-product
release remain **gated OFF** pending the founder's line-by-line approval below. This is explicitly
*not* a blanket publication of founder-private research.

---

## 1. Eligibility gates applied (how this list was derived)

| Gate | Rule | Effect |
|---|---|---|
| **Source-rights (candidate)** | `catalogue_source_rights.candidate_source_enabled` must be TRUE | **Only CJ-sourced records qualify.** KALODATA, DATAFORSEO, BRIGHTDATA, EBAY, REDDIT, TIKTOK, META, PRICESAPI all have `candidate_source_enabled = FALSE` → **not publishable as catalogue candidates** |
| **Identity / comparable-class** | `fn_supplier_comparable_class` guard (mig_462/463) — RELATED_UNVERIFIED excluded | 4 related-unverified excluded; 143 rejected for no exact-demand match; 43 prefilter-rejected |
| **Brand / IP** | `fn_is_branded_or_ip_sensitive` (mig_457/460) | Branded/IP titles blocked from candidacy |
| **Country isolation** | each candidate carries a single observed market; no cross-market transfer | Preserved |
| **Image rights** | CJ `display_cache_images_cleared = FALSE` → `image_state = PENDING_AUTHORIZED_MEDIA` | **No-image research entries** (text evidence only) until media rights cleared |
| **Release control** | per-product release stays OFF pending approval | Nothing visible to subscribers yet |

### Key gate outcome — the 164 Kalodata records are NOT publication candidates
`KALODATA.candidate_source_enabled = FALSE`. The 164 Kalodata records (DE 33, US 28, GB 24, SG 20,
IT 19, ES/FR/MY/PH 10 each) are **display-derived market-attention evidence only** — they remain
founder-private and are **excluded from catalogue publication by the source-rights gate**. (Separately,
the Kalodata pool is weak for publication regardless: 0/80 reviewed cells carry cleared images, most
sit at INSUFFICIENT evidence band, and the brand gate has observed leakers such as "Grand Theft Auto 6
PS5", "Ninja Luxe Café", "One Piece TCG" classified GENERIC_OK — these are flagged for founder
exclusion; the brand registry was **not** re-expanded, per "do not repeat completed work".)

---

## 2. Approval batch — eligible CJ supplier-backed candidates (11)

Source for all: **CJ (cjdropshipping)** · `candidate_source_enabled=TRUE`, `display_derived_cleared=TRUE`,
`display_cache_images_cleared=FALSE` → image_state **PENDING_AUTHORIZED_MEDIA** (no-image entry).
Identity for all: **COMPARABLE_CLASS** (demand-category match, **NOT** exact-product identity) unless noted.
`local_price` / `listings` columns are DataForSEO/marketplace **category** observations — *listings and
category prices, NOT the exact product's sales*. Profitability везде **PROFITABILITY_UNKNOWN** unless a
complete landed-cost chain exists (freight to the observed market is unverified for all but noted rows).

| # | Product (title) | CJ pid | Mkt | Supplier cost | Wt (g) | Freight risk | Demand-category evidence | Identity | Economics flag | Classification |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | Iridescent Ambient Light **Projection Alarm Clock** | 2609190113211625100 | GB/US | $7.29 | 300 | LIGHT | GB "projection alarm clock" 5,400/mo HIGH comp (DataForSEO, this assignment); US listings 2,397 | **variants+stock VERIFIED** (E§3); exact market-identity unverified | freight GB UNKNOWN → landed UNKNOWN | **WATCH** |
| 2 | **Aromatherapy Essential Oil Diffuser 550ml** wood-grain | 2107660565314351106 | GB | $7.94 | 500 | MODERATE | GB "aroma diffuser" 74,000/mo HIGH comp (DataForSEO); category listings 421, £14.99 | COMPARABLE_CLASS (token 0.80) | cost<price plausible; freight UNKNOWN → landed UNKNOWN | **WATCH** |
| 3 | **Rain Cloud Humidifier / Mini Aroma Diffuser** 7-colour | 2103378852506546177 | — | $8.61 | 650 | (free ship) | ties GB "aroma diffuser" 74,000/mo; BE253 enrichment reused | COMPARABLE_CLASS; variant catalog present (BE253) | landed per BE253 record | **WATCH** |
| 4 | Blue Floral Folding **Compact Mirror** (PU leather) | 2096778299129638913 | GB | $0.58 | 180 | LIGHT | GB "led hollywood makeup mirror" category; listings 2,395, £34.99 | COMPARABLE_CLASS (token 0.67) | very low cost; freight UNKNOWN | **WATCH** |
| 5 | Coquette Bow Heart **Compact Mirror** (PU leather) | 2096806965319327745 | GB | $0.58 | 180 | LIGHT | same category as #4 | COMPARABLE_CLASS | **near-duplicate of #4** (dedup: present one) | INSUFFICIENT_EVIDENCE |
| 6 | **Hidden-type Dash Cam** (vehicle camera) | 7CBB83CF-9ABA-4D3A-B25A-FC569F4C7970 | US | $6.48 | 115 | LIGHT | US "dash cam front and rear 4k" category; listings 5,018, $85.99 | COMPARABLE_CLASS (token 0.50) | cost<price plausible; **"hidden/covert" suitability needs founder review** | **WATCH (suitability review)** |
| 7 | 1080P Dual-Lens Car DVR **Dash Cam** | 2097970332511297538 | US | $32.00 | 312 | MODERATE | US "dash cam front and rear 4k"; listings 5,018, $85.99 | COMPARABLE_CLASS (token 0.75) | cost<price plausible; freight UNKNOWN | **WATCH** |
| 8 | Smart Portable **Theater Projector** (keystone) | 2087732671816167426 | US | $49.99 | 820 | MODERATE | US "mini projector portable"; listings 12,526, $31.99 | COMPARABLE_CLASS (token 1.00) | **UNECONOMIC** — supplier cost $49.99 > market $31.99 | **UNECONOMIC** |
| 9 | Electric **Gua Sha** Board Beauty Massager | 2609040227101608900 | GB | $12.19 | 552 | MODERATE | GB "gua sha jade roller set"; listings 774, £5.95 | COMPARABLE_CLASS (token 0.50) | **UNECONOMIC** — cost $12.19 > market £5.95 | **UNECONOMIC** |
| 10 | **Vinyl Record Player** Bluetooth retro | 2412170349071602700 | GB | $33.00 | 3,300 | HEAVY_REVIEW | GB "bluetooth turntable record player"; listings 2,233, £79.70 | COMPARABLE_CLASS (token 0.75) | heavy (3.3 kg) → freight risk; landed UNKNOWN | **WATCH (freight review)** |
| 11 | Christmas **Projection Lamp** | 2509210838001609000 | GB | $19.90 | 1,400 | HEAVY_REVIEW | GB "sunset lamp projector led"; listings 401, £8.38 | COMPARABLE_CLASS (token 0.67) | **UNECONOMIC** — cost $19.90 > market £8.38; seasonal; heavy | **UNECONOMIC** |

**Scan provenance:** `fn_supplier_backed_scan(200)` v3 — 200 scanned → 157 pre-filter survivors →
143 rejected (no exact-demand match) + 43 rejected (prefilter) + 4 related-unverified excluded →
**10 market-validated** (+ Rain Cloud reused from BE253 = 11 in batch).

---

## 3. Per-candidate outstanding gaps (common)

For **every** candidate below WATCH/INSUFFICIENT:
- **Exact-product identity** is NOT established — all are COMPARABLE_CLASS (the CJ product is a
  category comparable to the demand keyword, not a verified exact match to a specifically demanded SKU).
- **Freight / landed cost** to the observed market is **UNKNOWN** for all rows except where a verified
  CJ shipping line exists (none verified to GB for #1 — fail-closed by `cj_freight_no_verified_shipping_line_to_destination`).
- **Selling expenses / margin** cannot be computed until the subscriber sets a selling price; the
  canonical engine returns **PROFITABILITY_UNKNOWN** without a complete landed-cost chain.
- **Images**: PENDING_AUTHORIZED_MEDIA (CJ images not display-cleared) → no-image research entries.
- **Competition**: category listing counts are **marketplace presence, not sales**; saturation UNKNOWN.

**None of these candidates is a "winner."** WATCH / INSUFFICIENT_EVIDENCE / UNECONOMIC are the honest
verdicts; a top-tier classification requires verified demand + exact identity + supplier + profitability
and never occurs pre-spend.

---

## 4. Recommended founder decision

1. **Approve for gated projection (research entries, no-image, per-product release OFF):** #1, #2, #3,
   #4, #6, #7, #10 (the WATCH-class candidates with plausible unit economics).
2. **Hold / exclude:** #5 (dedup of #4), #8/#9/#11 (UNECONOMIC on category price vs supplier cost),
   and re-confirm #6 ("hidden/covert" dash-cam suitability for a research catalogue).
3. **Kalodata 164:** keep founder-private (source-rights gate `candidate_source_enabled=FALSE`); do not
   publish as candidates. Use only as market-attention display enrichment on an *already-eligible* CJ
   candidate, never as a standalone catalogue product.
4. On approval, projection + publication executes per-product via the existing `fn_catalogue_publish`
   (brand/IP + source-rights + image gates fail-closed) with per-product release controls — no bulk flip.

*Every figure above is sourced from the stored evidence; where a figure is not genuinely supported it is
marked UNKNOWN. This batch adds nothing to the subscriber catalogue until the founder approves each line.*
