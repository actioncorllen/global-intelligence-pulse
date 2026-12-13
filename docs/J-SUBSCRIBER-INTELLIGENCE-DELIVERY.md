# Assignment J — Subscriber Intelligence Delivery & Commercial Validation

**Date:** 2026-12-13 · **Prepared by:** Claude (Opus 4.8) · Continues commit b72c44b (mig 469–471, Build Evidence 554). Backend-only analysis + verification; **$0 cash, 0 Lovable, no new provider calls, nothing published.** Project: Pulse Implementation (`12db6c84-161b-4c23-aac4-e19e8cd24ab1`), prod Supabase `nxaunmyihhjixxxljcqt`.

---

## J1 — Frontend integration verification + consolidated patch

**Method:** inspected the actual production Lovable source (git repo of the Pulse Implementation project) and the deployed backend RPC/edge contracts. **Backend availability ≠ frontend delivery** — verified each contract against the exact components/hooks/readers.

### Backend state (correct; ahead of the frontend)
- `fn_catalogue_browse` (mig_469 v3) **already returns** `image_available`, `image_authority` and recognizes `AUTHORIZED_RESEARCH_REFERENCE`; withholds the raw founder-private `image_ref` for research-reference rows (I1 selftest: no-leak). **No defect.**
- `catalogue-image-url` edge + `fn_catalogue_image_signed_ref` deployed (I1), REVOKED from anon/PUBLIC. **No defect.**
- `fn_product_explorer` (Product Intelligence read) sources metrics from `commerce_signals` — so **estimated sales, revenue, observed price, currency, verified revenue-growth %, and observation freshness already reach the Product Intelligence page** for any product carrying a signal. It does **not** project `launch_date`, the `channel_revenue` breakdown, an observation *period*, or an explicit provider-estimate provenance label. `extended.kalodata_metrics` (I3) is a per-product read convenience; the explorer does not read it (it reads the signal, which always carried these fields).

### Exact existing readers/components
| Concern | Reader / component | Status |
|---|---|---|
| Catalogue list + image | `src/lib/business-discovery/platform-catalogue-contract.ts` (`decodeCatalogueItem`, `catalogueCoverUrl`) + `src/components/business-discovery/shared-catalogue.tsx` | `catalogueCoverUrl` renders **only** `imageState==="AUTHORIZED"` with a raw https `image_ref`; ignores `AUTHORIZED_RESEARCH_REFERENCE`, `image_available`, `image_authority`; never calls `catalogue-image-url` |
| Research image (Explorer) | `src/lib/business-discovery/product-explorer-contract.ts` + `product-media-contract.ts` | Uses the **older** `kalodata-research-image-url` resolver (SELF_HOSTED_SIGNED) — works for the Explorer surface, not the catalogue |
| Product Intelligence metrics | `product-explorer-contract.ts` `decodeExplorerItem` | Reads `revenue`, `sales_units`, `price`, `currency`, `observed_at`, `revenue_growth_rate`/`growth_pct` (verified-only) — delivered. No `launch_date`/`channel_revenue`/period/estimate-label |
| image_authority | `src/lib/commerce/commerce-actions-api.ts` (`decodeImageAuthority`) | Decoded on the **founder commerce** surface only, not the subscriber catalogue |

### Demonstrated frontend gaps (no backend defect found)
1. **Catalogue image for research-reference products.** A published Kalodata research product (`image_state=AUTHORIZED_RESEARCH_REFERENCE`, raw ref withheld) renders as a **compact no-image card** — the catalogue FE neither recognizes the new state nor calls `catalogue-image-url`. (Backend is ready; FE change needed.) No leak risk: the FE's AUTHORIZED-only guard + the backend's withheld ref mean no founder-private path is ever rendered.
2. **Recovered richer metrics on Product Intelligence.** `launch_date`, `channel_revenue` split, observation *period*, explicit `PROVIDER_ESTIMATE` provenance chip are not shown (the core sales/revenue/price/growth already are). Requires a paired backend read-projection (signal→explorer) + FE render.
3. **`extended.kalodata_metrics` not consumed by any FE reader** — not a data-loss defect (the equivalent fields reach the Explorer from the signal), but the new launch/channel/period fields have no read surface.

### Consolidated patch (prepared; NOT executed — needs Lovable credits)
Paired backend + FE change, deploy together so backend fields always have a consumer:
- **FE-A (catalogue image):** in `platform-catalogue-contract.ts`, decode `image_available`+`image_authority`; add `fetchCatalogueImage(catalogueId)` invoking `catalogue-image-url`; extend `catalogueCoverUrl` so an `AUTHORIZED_RESEARCH_REFERENCE` item with `image_available` resolves a short-lived signed URL (component state only, never persisted). In `shared-catalogue.tsx` render it with a REFERENCE_ONLY + provider-attribution caption. ~2 files.
- **FE-B (metrics + provenance):** extend `decodeExplorerItem` to read `launch_date`, `channel_revenue{live,video,showcase}`, `observation_period`, `metric_class`; render a "Provider estimate" chip + launch date + channel split + observation window on the Product Intelligence detail. ~2–3 files + 1 component.
- **BE-pair (prepared migration, not deployed):** `fn_product_explorer` v-next additively projects `launch_date`/`channel_revenue`/`metric_class`/period from the retained signal (+`extended.kalodata_metrics` fallback); optional `fn_catalogue_browse` v-next additive provider-estimate metrics for catalogue cards. Additive, backward-compatible (FE decoders ignore unknown fields), auth.uid()-scoped, no raw payloads/private paths.
- **Credit estimate:** ~**6–10 Lovable credits** (presentational change over existing components; one coordinated build). Preserves the approved workspace design, country isolation, attribution, REFERENCE_ONLY media rights, PAL. **Not executed — founder authorization + credit required.**

**Note:** all of this is moot for subscribers until a product is published to `platform_catalogue` (0 Kalodata rows today) and the subscriber adopts it — publication is a separate founder gate (J2).

---

## J2 — Complete individual publication approval records (with recovered metrics)

Shared facts: source Kalodata TikTok-Shop; **identity = supplier-native `kalodata_product_id` only, NOT independently verified**; **supplier status = no binding**; research image = **CACHED** research-reference (H3; `AUTHORIZED_RESEARCH_REFERENCE`-eligible, REFERENCE_ONLY signed delivery); metrics = **PROVIDER_ESTIMATE / PLATFORM_REPORTED** (not verified transactions; ranking ≠ sales; UNKNOWN≠0); canonical verdict `fn_product_decision_customer` = **INSUFFICIENT_EVIDENCE**, **PROFITABILITY_UNKNOWN**, supply NOT_ACCEPTABLE for all; **category hierarchy UNKNOWN** (product/rank returns none). Currency per market. **Research publication ≠ permission to sell.**

**1. 160-Ct 13-Gal Drawstring Garbage Bags** — UUID `0c1b07e3-45c9-46bd-b223-e035551fb6f0` / kid `1732815072448910146` · **US/USD** · pack **160 count, 13-gallon drawstring** · est. GMV **$230,765.22**, est. sales **5,268**, growth **+37.03%**, obs. price **$43.81** (the 160-ct pack, not one bag), launch 2026-12-05, obs 2026-12-12 (~7-day window, FRESH) · channel: showcase $213,257 / live $17,389 / video $120 (showcase-driven = more durable than a video spike) · image CACHED · brand **GENERIC_OK** · compliance **LOW** (household plastic consumable) · supplier/identity **none / supplier-native-unverified** · canonical **INSUFFICIENT_EVIDENCE / PROFITABILITY_UNKNOWN** · **Research-pub: APPROVE; Sell: low-risk** — but see J5 (unsuitable for cross-border sourcing model).

**2. Kittens XL Hair Towel Wrap** — UUID `e5413704-b252-4463-ab45-1be1a48655c7` / kid `1732762990517456946` · **US/USD** · est. GMV **$108,529.98**, sales **6,034**, growth **+12.28%**, price **$17.99**, launch 2026-11-30, obs 2026-12-13 · channel: video $105,321 (video-creator-driven) · image CACHED · brand classifier GENERIC_OK **but plausibly Kitsch-branded** · **HOLD — founder brand-review** (I4). **Research-pub: HOLD; Sell: HOLD.**

**3. Satin Pillowcase in Kittens** — UUID `0ded9b6d-51bc-45fa-a676-27f66222c1b6` / kid `1732767738881871922` · **US/USD** · est. GMV **$214,420.36**, sales **11,006**, growth **−48.51%** (DECLINING), price **$19.48**, launch 2026-11-30, obs 2026-12-08 · channel: video $211,339 · image CACHED · plausibly **Kitsch** · **HOLD — founder brand-review** (I4); note the high GMV masks a −48.5% decline. **Research-pub: HOLD; Sell: HOLD.**

**4. 4L Mini-Kühlschrank (6-can cool/warm mini fridge, AC/DC)** — UUID `6fd164b8-d7ce-402e-b8b2-6c144631a09d` / kid `1730003328834639906` · **DE/EUR** · est. GMV **€10,595.05**, sales **295**, growth **+283.26%** (emerging, but off a tiny 295-unit base → % inflated by small denominator), price **€35.92**, launch 2026-12-04, obs 2026-12-13 · channel: video €10,513 · image CACHED · brand GENERIC_OK · compliance **ELEVATED — electrical** (thermoelectric, mains+12V → CE/LVD/EMC, WEEE, energy label) · canonical INSUFFICIENT/UNKNOWN · **Research-pub: APPROVE; Sell: BLOCKED pending electrical conformity.**

**5. Kabelloser elektrischer Druckluftreiniger (cordless air duster)** — UUID `69df10ac-f5b1-4efc-afe8-951aa2e1a7ba` / kid `1730017620358568876` · **DE/EUR** · est. GMV **€22,260.41**, sales **1,391**, growth **+15.79%**, price **€16.00**, launch 2026-12-04, obs 2026-12-13 · channel: video €22,180 · image CACHED · brand GENERIC_OK · compliance **ELEVATED — lithium battery + electrical** (UN38.3, CE/EMC, EU Battery Reg.) · **Research-pub: APPROVE; Sell: BLOCKED pending battery+electrical conformity.**

**6. Kabellose USB Lunchbox 7200 mAh (heated)** — UUID `2bfcf383-3235-45cb-b7ca-b8ccd773f6ee` / kid `1729999084768172972` · **DE/EUR** · est. GMV **€14,087.99**, sales **751**, growth **−36.41%** (declining), price **€18.76**, launch 2026-11-22, obs 2026-12-13 · channel: video €14,056 · image CACHED · brand GENERIC_OK · compliance **ELEVATED — lithium battery + heating + food-contact** (UN38.3, CE, EU 1935/2004) · **Research-pub: APPROVE; Sell: BLOCKED pending battery+electrical+food-contact conformity.**

**7. DIY-Squishy-Bastelset (Baozi-form craft kit)** — UUID `209e24bd-09b7-4108-84a1-10653cb5bca6` / kid `1729989272901097791` · **DE/EUR** · est. GMV **€20,990.14**, sales **1,149**, growth **−71.76%** (strongly declining), price **€18.27**, launch 2026-11-15, obs 2026-12-13 · channel: video €20,990 · image CACHED · brand GENERIC_OK · compliance **ELEVATED — children's + chemical** (EN71, REACH/phthalates, small-parts; title's "no warranty" is a red flag) · **Research-pub: REVIEW; Sell: BLOCKED pending toy-safety + chemical conformity.**

**8. Interactive Projector Shooting Game Set (indoor toy)** — UUID `9ce2beea-9aa8-4aa6-9803-4c5b4f92bb71` / kid `1730024198898555850` · **DE/EUR** · est. GMV **€19,443.14**, sales **225** (thin), growth **+79.30%**, price **€86.41**, launch 2026-12-05, obs 2026-12-13 · channel: video €17,833 / showcase €1,610 · image CACHED · brand GENERIC_OK · compliance **ELEVATED — children's electronic + optical** (EN71 incl. -1/-2/-3, optical/laser, battery, RED if wireless) · **Research-pub: REVIEW; Sell: BLOCKED pending toy-safety + electronic + optical conformity.**

**Reassessment with recovered metrics:** the DE items are overwhelmingly **video-creator-spike driven** (channel_revenue ~all video), several **declining** (#3 −48.5%, #6 −36.4%, #7 −71.8%); #4/#8 show high growth off tiny unit bases. Only #1 garbage bags shows durable, showcase-weighted positive demand — but is structurally unsuitable for the sourcing model (J5). **No record is a verified winner; recovered metrics reinforce (do not overturn) the prior verdicts.** Nothing published; `platform_catalogue` has 0 Kalodata rows; publication remains a per-product founder decision, with #2/#3 held for brand resolution and #4–#8 sell-blocked for compliance.

---

## J3 — Reranked commercially relevant candidates (recovered metrics)

Reranked the eligible generic inventory (235 metric-bearing Kalodata rows) by positive/emerging growth + meaningful GMV + commercially relevant price + generic sourceability + manageable shipping + compliance, reusing the brand (mig_471) + compliance gates. **Key finding:** raw GMV surfaces mostly **non-sourceable live-sale bundles / cosmetics coffrets / fragrance sets / card breaks** (Issy ₱199 Deals $1.07M, MUG 11.11 Sale $990k @ $10,003, Camellia Bundle $938k, Nurly coffret, Sol/Sol fragrance sets, Topps card break) that pass only because they are not brand-flagged — they are **rejected** as not independently sourceable generic products. (Follow-up brand/IP candidates: Topps, KITBEEZ, Nurly, Ütopya, Issy — flag in a later screen; not added here.)

**Strongest 5 MARKET-LED (Kalodata) generic candidates** (dedup'd; TikTok-Shop est. sales ≠ total country demand; high revenue alone ≠ winner):
| # | Product (market) | UUID | GMV est | sales | growth | price | Why / smallest missing evidence |
|---|---|---|---|---|---|---|---|
| 1 | Sheep Yarn Holder for Knitting/Crochet (US) | `e88bc6b0-e121-4433-9727-d43f606b44d0` | $86,683 | 6,001 | +173.2% | $14.44 | **Cleanest**: generic craft, no electrical/battery/children's risk, light/manageable shipping. Missing: independent US demand + a sourceable supplier match + landed cost |
| 2 | 1PC RGBIC Wall-Wash Music-Sync Floor Lamp (US) | `207dbaa8-82af-4daf-ac39-52067ba78d0f` | $191,239 | 6,374 | +64.6% | $30.00 | Strong generic home-electronics; durable demand. Missing: electrical conformity (CE/FCC) + supplier identity + landed cost |
| 3 | Cat Teasing Projection Light / interactive pet toy (US) | `625459ce-0f35-4fea-98f1-3c84db4d7cbe` | $114,510 | 5,513 | +72.1% | $20.77 | Generic pet gadget. Missing: battery/laser-safety review + supplier match + landed cost |
| 4 | 160-Ct Garbage Bags (US) | `0c1b07e3-…` | $230,765 | 5,268 | +37.0% | $43.81 | Highest GMV + showcase-durable, BUT heavy/bulky 160-ct commodity → poor cross-border freight; **no supplier match (J5)**. Keep as market-intelligence only |
| 5 | Ladybug Floor Projector Toy / bug-stomp game (US) | `ed2f0aa3-853f-4098-a9bf-da2381712918` | $88,323 | 2,945 | (launch artifact) | $29.99 | Just launched 2026-12-08 → the +588817% growth is a small-denominator artifact, treat as NOT-meaningful. Children's (EN71). Missing: durable demand + supplier + toy-safety |

**Strongest 5 SUPPLIER-LED (CJ supplier-first projections; all WATCH / confidence NONE / PROFITABILITY_UNKNOWN):**
| # | Product | UUID | supplier pid | cost | ships | market eval | smallest missing evidence |
|---|---|---|---|---|---|---|---|
| 1 | Iridescent Alarm Clock | `a7c70682-…` | 2609190113211625100 | $7.29 | CN/CN_US | US WATCH | **Freight resolved ($9.12, I5)**; still needs independent US market price + verified identity (see J4) |
| 2 | Car Dual-Lens Dash Cam | `d7491e90-…` | 1955931147639619586 | $28.66 | CN_US/US | US WATCH | independent US price + identity + freight + electrical/radio compliance |
| 3 | Rain Cloud Humidifier | `62f63c59-…` | 2103378852506546177 | $8.61 | GB | GB WATCH / DE WATCH | independent GB price + identity + freight; electrical |
| 4 | Aromatherapy Diffuser 550ml | `701df597-…` | 2107660565314351106 | $7.94 | CN_US/US | GB WATCH | GB fulfilment line unconfirmed (ships US) → freight; price/identity; electrical |
| 5 | Vinyl Record Player (BT) | `3a3976c5-…` | 2412170349071602700 | $33.00 | CN only | GB WATCH | **no GB/US domestic line (ships CN only)** → freight unknown; price/identity; electrical |

Dedup: no market-led candidate overlaps a supplier-led one (different products). **Common theme:** every candidate's smallest missing evidence is **independent (non-Kalodata, non-supplier) market selling price + independently verified product identity**, and for supplier-led also **freight/landed cost**. None is launch-ready; none is a verified winner. No historical acquisition repeated.

---

## J4 — US projection alarm-clock commercial assessment

**Preserved verified evidence (no re-acquisition):** CJ SKU **CJYD3177413** (variant SKUs `…01AZ` black / `…02BY` white), variant **`2609190113211626000`**, product cost **$7.29**, packed weight **320 g**, verified US freight **$9.12** (CJPacket SP Sensitive, 7–13 days), **product+freight subtotal $16.41**.

**Weight reconciliation (two distinct fields, not confused):**
- `commerce_products.extended.weight_grams = 300` — the **projection's product-weight estimate** (H2 supplier-led projection).
- `commerce_supplier_products` variant_catalog `weight_grams = 320` and `packing_weight_grams = 320` — the **authoritative CJ packed variant weight**. The freight was correctly computed on the 320 g packed weight. The 300 g is a looser product estimate; the 320 g packed weight governs freight.

**Stock-terminology reconciliation (vs retained CJ stock response):** `stock_evidence` = `{factory_inventory: 6931, cj_warehouse_inventory: 0, area:"China Warehouse", country:"CN", observed 2026-12-13}`. So **6,931 units = China/factory-warehouse inventory**, and **CJ (overseas) warehouse inventory = 0**. The product is **not** stocked in a CJ US warehouse; it ships from China on the CN_US line (consistent with the 7–13 day aging). "Warehouse stock 6,931" must be stated as factory/China stock, not US-warehouse availability.

**US-specific evidence:** US market eval = WATCH, confidence **NONE**. No independent US market selling price (the $7.29 is CJ supplier cost; no retail US price); identity is **SUPPLIER_NATIVE_NOT_EXACT_VERIFIED**; no independent US demand observation for the exact product. (No GB projection-alarm-clock demand transferred — the GB alarm-clock evidence belongs to a separate GB product/source and is excluded.)

**Canonical engine (reused from I5, same evidence, no re-run acquisition):** `fn_product_decision_customer` = **INSUFFICIENT_EVIDENCE**, **PROFITABILITY_UNKNOWN** (`NO_SUPPLIER_BINDING`, supply NOT_ACCEPTABLE). Freight ($9.12) is now a verified input but does not change the verdict.

**Precise remaining acquisition to resolve profitability (not fabricated):** (1) an **independent US retail selling price** for the exact product (not the CJ cost, not a Kalodata estimate) — e.g. an authorized DataForSEO/marketplace price observation; (2) **independent product-identity verification** (barcode/GTIN or authoritative listing) to lift SUPPLIER_NATIVE_NOT_EXACT_VERIFIED; (3) the full selling-expense set (duties, TikTok-Shop/platform fees, payment, ad/CAC, returns). Until (1)+(2)+(3), profitability stays UNKNOWN; product+freight subtotal **$16.41** is the only verified economic fact. No supplier binding or verified profitability fabricated.

---

## J5 — Strongest Kalodata candidate vs existing supplier inventory

**Garbage bags configuration first (no assumption):** observation **US / USD**, window ~7 days (launch 2026-12-05 → obs 2026-12-12), **pack = 160-count, 13-gallon drawstring**, observed price **$43.81 for the 160-ct pack** (≈ $0.27/bag) — **not** a single-bag price. GMV $230,765 / sales 5,268 = ~$43.8 average order (consistent with the pack price).

**Supplier-catalogue comparison (existing 1,318-item CJ catalogue; no new acquisition):** a search for garbage/trash-bag/drawstring/bin-liner products returned **no legitimate comparable** — the only hits were two U-shaped neck pillows (rejected: different product entirely). The "floor lamp" near-matches for the market-led lamp candidate were 3.5–7.5 kg decorative solid-wood/Nordic lamps (rejected: different product class + absurd shipping weight). **No misleading pack/material/dimension/spec match was accepted.**

**Outcome:** the highest-GMV Kalodata generic (garbage bags) has **no sourceable supplier match** in authorized inventory **and** is structurally unsuited to the cross-border research/supplier model — a 160-count 13-gal pack is heavy, bulky and low value-density, so international dropship freight would dwarf the ~$0.27/bag unit economics. **High GMV ≠ a sourceable opportunity.** No other recovered Kalodata generic (yarn holder, lamp, pet toy, ladybug toy) has a ready supplier match in the already-acquired 1,318-item catalogue either. Establishing any Kalodata→supplier binding requires a **new authorized CJ supplier search** (chargeable; out of scope here). The opportunities that are *already* supplier-backed are the 5 supplier-led projections (J3), of which the alarm clock is the furthest along (freight resolved) — still PROFITABILITY_UNKNOWN. **Recommendation: do not pursue garbage bags as a sourcing target; treat it as market-intelligence only.**

---

## J6 — Category taxonomy acquisition budget (adapter stays undeployed)

Accepted the prepared `kalodata-category` adapter + staged L1→L2/L3 plan (H5 + I7 addendum); **not rebuilt**; Andrew Lin already contacted (no duplicate). Adapter stays **undeployed**, mig_456 overrides stay **DISABLED** until validated IDs exist.

**Exact bounded acquisition budget (minimum useful; L1-only is NOT adequate):**
- **Stage 1 — L1 map: exactly 3 calls** (`category/rank` level 1, one each GB/US/DE, `page_size:100, page_number:1, date_range:last7Day`). **Stop condition:** stop when each market's L1 list is retrieved (1 page × 3 markets); do not page beyond page 1 (L1 is a short list).
- **Stage 2 — targeted L2 on generic-sourceable branches only: up to 3 calls per market = ≤9 calls**, issued ONLY for the L1 branches that are generic-sourceable and launch-relevant (e.g. Home/Kitchen/Pet/Sports — never branded/regulated branches), `category_ids:[<L1 id>], category_level:2`. **Stop condition:** stop at ≤3 branches/market, and stop entirely once the validated IDs cover the launch target categories.
- **Stage 3 — L3 only on demonstrated need:** issue an L3 call for a branch **only if** its L2 list is still too broad to separate generic from branded sub-categories. Expected ≤3 total.
- **Total bounded budget: 3 (L1) + ≤9 (L2) + ≤3 (L3) = ≤15 `category/rank` calls**, each hard-capped by a separate per-market max-calls KALODATA budget (NOT the reserved daily discovery allowance). **Pre-flight:** a free `/account/limits` (or the adapter's `balance_probe`) read immediately before any chargeable call to confirm per-call credit cost (UNDETERMINED in the official docs; likely ~0.1 cr/page but unconfirmed → gate on the live read). **Validation gate before mig_456 enablement:** each override ID must have a confirmed name + level + this-country applicability.
- **Overall stop condition:** stop as soon as the validated ID→name→country map covers the generic-sourceable launch categories for GB/US/DE; do not acquire the full tree.

**Founder authorization still required** to (a) deploy the adapter, (b) open the separate taxonomy budget, (c) enable mig_456 on validated IDs. No chargeable request executed; daily allowance untouched.

---

## J7 — Commercial operating-cost model (measured consumption update)

Extends `docs/E-OPERATING-COST-SCENARIOS-P5E.md` (structure + honest ‹NEEDS INVOICE› unknowns reused, not duplicated). **Measured consumption this cycle:** Kalodata pilot 0.6 cr spent (3 markets × 0.1 cr/page/day), balance 12.4→~12.1; DataForSEO **$0.54** MTD (enforced budgets); PricesAPI monitoring trial **90/168** prepaid credits (expires 2026-12-18); CJ **6/8** authorized calls = **$0 cash** (free points); image cache **215 objects** in private storage (sample 67,956 bytes ⇒ order ~10–20 MB total — negligible Supabase storage).

**Fixed monthly (infrastructure + provider plans):** Supabase plan ‹NEEDS INVOICE›; Lovable plan ‹NEEDS INVOICE› (dev build credits, not per-subscriber runtime); PricesAPI ~$49/mo after trial (PA.12); Kalodata plan $/credit ‹NEEDS INVOICE›; domain/email ‹NEEDS INVOICE›; DataForSEO = $0 committed (experiment only, pilot disabled, standing cap $0.526). **Variable per-subscriber:** essentially **only** Kalodata Product-Detail credits (0.1 cr) for products a subscriber opens that carry a Kalodata id — and **catalogue cache reuse** means the detail is fetched once and shared across entitled viewers, so marginal cost per extra subscriber falls as the catalogue stabilises. Stripe ≈2.9%+30¢ per paid transaction (revenue-linked). AI/Gemini = founder-only creative, **not** a subscriber cost.

**Subscriber-count grid (credits/month; cash depends on the ‹INVOICE› figures):** Kalodata detail credits ≈ `9 shared + band×subs`, band = low 0.1 / expected 0.3 / high 0.8 cr/sub (0.3 is an **assumption**, not measured — no subscriber has driven a detail call yet):
| Subs | Low (0.1) | Expected (0.3) | High (0.8) |
|---|---|---|---|
| 10 | 10 cr | 12 cr | 17 cr |
| 50 | 14 cr | 24 cr | 49 cr |
| 100 | 19 cr | 39 cr | 89 cr |
| 500 | 59 cr | 159 cr | 409 cr |
| 1000 | 109 cr | 309 cr | 809 cr |

**Honest conclusions:** (1) at launch scale (10–100 subs) total cost is **dominated by fixed infrastructure/provider plans**, not per-subscriber credits — so early unit economics hinge on the ‹NEEDS INVOICE› figures (Supabase, Lovable, Kalodata plan $/credit, domain/email). (2) **Not zero marginal cost** — each subscriber can drive Kalodata detail credits; the claim of near-zero marginal holds only under high catalogue overlap and is explicitly an assumption. (3) CJ (free points) and the DataForSEO pilot carry **no recurring commercial cash** at launch. (4) **Unknowns returned explicitly**, not invented: Supabase plan, Lovable plan, Kalodata plan $/credit, domain/email, founder AI, and the real per-subscriber Kalodata-detail rate (needs live subscriber data).

---

## J8 — Subscriber acceptance

Reused `acceptance_harness.cjs` (unchanged). QA env checked (names only, values never read): `STRATELOQ_QA_EMAIL` / `STRATELOQ_QA_PASSWORD` **UNSET**. The unauthenticated production route-guards already passed **4/4** (I9) — not repeated. The nine authenticated areas — including the **catalogue image round-trip** and **recovered-metric presentation** — remain **BLOCKED_NO_CREDENTIAL**: the standard email+password flow needs a founder-provided QA subscriber credential (Google/OTP unavailable; password-reset forbidden; no founder-auth substitution; harness not rebuilt).

---

## J9 — Provider authorization & safety (preserved)

Kalodata GB/US/DE pilot **unchanged**: page_size 25, candidate_limit 25, 1 scheduled page/market/day, end 2026-12-25, 4.2-credit ceiling. Remaining prior authorizations **unchanged, not reset/expanded**: CJ **2 calls** remaining (star-projector + alarm-clock scope; 6/8 used), DataForSEO **$0.54** (standing cap restored $0.526, pilot disabled), targeted PricesAPI **0**, Lovable **0**. Scheduled PricesAPI monitoring trial preserved (90/168, expires 2026-12-18). No manual chargeable acquisition in Assignment J. Authoritative Kalodata balance **12.4** (2026-12-12 sample) → ~12.1 est; the empty-cache 0 is **not** reported as actual.

---

## J10 — See §P5J in LAUNCH-READINESS-RECONCILIATION.md + Build Evidence row 555. GOLD 11/22 unchanged (no GPD unit flipped). Package 5 remains OPEN.
