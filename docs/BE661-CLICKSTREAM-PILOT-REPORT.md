# BE661 — DataForSEO Clickstream Controlled Pilot — Completion Report

**Date:** 2026-12-19 · **Operator:** founder-only internal research · **Status:** COMPLETE, budget torn down, $0.078 spent (within $1 ceiling).

This is the durable record of the pilot. DataForSEO Clickstream `/live` results are **not** auto-ingested or persisted anywhere (they land in `net._http_response`, which prunes within hours) — so the per-keyword values below, transcribed from the live responses, ARE the retained evidence.

---

## 1. Rights reconciliation (supplier authority + preserved caveats)

- **Recorded** in `catalogue_source_rights.DATAFORSEO_CLICKSTREAM` via **mig_515** (applied prod; commit 0323df8): DataForSEO's 2026-12-19 legal reply (Andrii Cheban, legal@dataforseo.com; Gmail msg `1a28e4b757673729`, founder-conveyed) **confirms supplier authority under standard terms** for internal commercial use, derived subscriber display, historical retention, monitoring, cross-provider analytics, and AI-assisted inference.
- **Gmail could not be read directly** from this session (OAuth re-auth dependency) — the reply is recorded as founder-conveyed, not independently retrieved. Honest dependency, not an assumption.
- **Preserved caveats (NOT unconditional clearance):** (a) end-to-end upstream panel provenance is not itself resolved by the supplier reply; (b) panel-derived volume needs calibration before any customer-facing claim. Clickstream is a **distinct demand dimension** from Amazon search demand and Kalodata social attention — **DO NOT sum**.
- **Flags unchanged (fail-closed):** `analyse_cleared=true` (pre-existing); every `display_*` / `redistribute_*` / `reuse_*` / `candidate_source` flag remains **FALSE**. Subscriber-facing Clickstream display stays **DISABLED**. This pilot is internal-use research only.

## 2. Architecture reused (zero new builds)

- Dispatch via existing `fn_dataforseo_execute_dispatch` (founder-only, SECURITY DEFINER, Vault token) → governed edge `dataforseo-execute` v20 (already whitelists `CLICKSTREAM_BULK_SEARCH_VOLUME`) → `/v3/keywords_data/clickstream_data/bulk_search_volume/live`.
- Three fail-closed gates unchanged: executor token, provider credential, `fn_dataforseo_pilot_consume` (budget authoriser). Cost reconciled by `fn_dataforseo_merchant_record_cost`.
- **No new table, edge, migration (beyond the mig_515 rights record), or integration was built.**

## 3. Technical changes + regression

- Only change: **mig_515** (data-only rights-note update; engine/gates untouched). No schema change, no function change, no edge redeploy. Nothing to regress in the opportunity/scoring engines; GOLD scoring paths untouched.
- **Known defect surfaced (not fixed here — would be a new build):** Clickstream `/live` results are never persisted. The 2026-12-16 run (below) spent $0.072 and left **no retrievable evidence**. Recommendation recorded for a future authorized unit: a minimal internal `clickstream_obs` store wired into the dispatch path, so Clickstream evidence is durable like SEARCH_VOLUME_LIVE auto-ingest.

## 4. Product-by-country demand evidence (150 observations; representative = max of 3 localized variants, current month = Nov 2026)

10 genuine generic catalogue products × 5 supported markets × 3 localized keywords. Values are monthly clickstream search volume; `0` = no measurable panel demand for that localized term (honest, not UNKNOWN — the panel returned a zero). Full 12-month series was present in each response (trend available); US series captured in detail (trend column).

| # | Product (category) | US | GB | DE | IT | SG | US trend (12-mo) |
|---|---|---|---|---|---|---|---|
| 1 | Garbage/bin bags | 7,633 | 2,390 | 1,018 | 209 | 21 | declining |
| 2 | Satin/silk pillowcase | 18,727 | 11,874 | 407 | 139 | 219 | declining |
| 3 | Hair towel wrap | 2,290 | 637 | 0 | 69 | 43 | declining |
| 4 | Satin bonnet | 2,646 | 1,275 | 305 | 0 | 21 | ~flat |
| 5 | Adjustable dumbbell | 29,820 | 15,380 | 814 | 4,887 | 615 | declining |
| 6 | Electric potato masher | 3,969 | 2,550 | 1,222 | 628 | 65 | declining |
| 7 | Collapsible trolley bags | 0 | 478 | 0 | 0 | 21 | n/a (US 0) |
| 8 | Backpack | 49,820 | 26,139 | 23,830 | 3,490 | 1,363 | declining |
| 9 | Midi skirt | 18,421 | 9,802 | 203 | 907 | 373 | rising |
| 10 | Bow earrings | 1,170 | 478 | 0 | 0 | 0 | declining |

**Per-keyword detail (current-month search volume):**

- **US** (loc 2840/en): garbage bags 2493, trash bags 7633, drawstring garbage bags 0; satin pillowcase 5139, silk pillowcase 18727, satin pillow case 508; hair towel wrap 814, microfiber hair towel 2290, hair drying towel 50; satin bonnet 2646, hair bonnet 2086, sleep bonnet 1781; adjustable dumbbell 1730, adjustable dumbbells 29820, adjustable dumbbell set 4071; electric potato masher 101, potato masher 3969, electric masher 50; collapsible/shopping/rolling trolley bags 0/0/0; backpack 49820, laptop backpack 10584, travel backpack 20457; midi skirt 18421, satin midi skirt 1882, bias cut skirt 916; bow earrings 1170, ribbon earrings 152, bow stud earrings 203.
- **GB** (2826/en): bin bags 2390, rubbish bags 398, refuse sacks 557; satin pillowcase 2231, silk pillowcase 11874, satin pillow case 159; hair towel wrap 398, microfibre hair towel 637, hair drying towel 79; satin bonnet 1195, hair bonnet 1275, sleep bonnet 239; adjustable dumbbell 1434, adjustable dumbbells 15380, adjustable dumbbell set 2151; electric potato masher 478, potato masher 2550, electric masher 79; shopping trolley bags 478, collapsible trolley bags 0, trolley bags on wheels 0; backpack 26139, laptop backpack 5419, rucksack 10041; midi skirt 9802, satin midi skirt 1354, bias cut skirt 239; bow earrings 478, ribbon earrings 79, bow stud earrings 0.
- **DE** (2276/de): Müllbeutel 1018, Mülltüten 203, Abfallsäcke 101; Satin Kissenbezug 407, Seiden Kissenbezug 305, Satin Kopfkissenbezug 101; Haarturban 0, Haarhandtuch 0, Mikrofaser Haarturban 0; Satin Haube 305, Schlafhaube 305, Haarhaube Satin 0; verstellbare Hantel 712, Kurzhantel verstellbar 814, Hantelset verstellbar 305; elektrischer Kartoffelstampfer 0, Kartoffelstampfer 1222, elektrischer Stampfer 0; Einkaufstrolley/Einkaufswagen/faltbarer Trolley 0/0/0; Rucksack 23830, Laptop Rucksack 2953, Reiserucksack 2546; Midirock 203, Satin Midirock 0, Rock Midi 101; Schleifen Ohrringe 0, Schleife Ohrstecker 0, Maschen Ohrringe 0.
- **IT** (2380/it): sacchetti spazzatura 209, sacchi immondizia 0, buste spazzatura 0; federa raso 0, federa satin 139, federa di seta 139; asciugamano per capelli 0, turbante asciugacapelli 0, asciugamano microfibra capelli 69; cuffia di raso 0, cuffia per capelli notte 0, bonnet raso 0; manubri regolabili 4887, manubrio regolabile 349, set manubri regolabili 209; schiacciapatate elettrico 139, schiacciapatate 628, pressa patate elettrica 0; borse carrello spesa 0, borse trolley pieghevoli 0, sacche carrello spesa 0; zaino 3490, zaino portatile 0, zaino da viaggio 2164; gonna midi 907, gonna longuette 488, gonna midi raso 0; orecchini fiocco 0, orecchini a nodo 0, orecchini a fiocco 0.
- **SG** (2702/en): garbage bags 21, trash bags 21, rubbish bags 0; satin pillowcase 65, silk pillowcase 219, satin pillow case 0; hair towel wrap 0, microfibre hair towel 43, hair drying towel 0; satin bonnet 0, hair bonnet 21, sleep bonnet 0; adjustable dumbbell 21, adjustable dumbbells 615, dumbbell set 43; electric potato masher 0, potato masher 65, electric masher 0; shopping trolley bag 21, collapsible trolley bag 0, foldable trolley bag 0; backpack 1363, laptop backpack 87, travel backpack 263; midi skirt 373, satin midi skirt 0, bias cut skirt 21; bow earrings 0, ribbon earrings 0, bow stud earrings 0.

**Commercial usefulness (per the §4 criteria):**
- **Demand levels:** clearly differentiated and plausible (backpack/dumbbells/pillowcase are large; nicher terms small). Head term vs long-tail separation is meaningful (e.g. US "silk pillowcase" 18,727 ≫ "satin pillow case" 508).
- **Trends:** 12-month series returned for every keyword → emerging/declining is computable (US: midi skirt rising; most mature categories gently declining into Nov).
- **Localization is essential and the data proves it:** US "trolley bags" = 0 (Commonwealth term; GB "shopping trolley bags" 478); DE "Rucksack" 23,830 while English "backpack" is not the DE search term; DE/IT long-tail English translations frequently 0 → the engine must localize keywords per market, confirmed.
- **Independent comparisons:** cross-market demand is directly comparable within a product row (country-isolated; each call scoped to one location_code/language_code — no cross-country leakage).
- **Country isolation:** each market was a separate dispatch with its own location/language; no market's keywords appeared in another's response. SG volumes are uniformly an order of magnitude smaller (smaller market + thinner clickstream panel) — an honest coverage signal, not a defect.

## 5. Actual calls + expenditure

| Market | idempotency_key | status | actual cost |
|---|---|---|---|
| US | p5-us-clickstream-us-pilot-20261219194719 | INGESTED | $0.0156 |
| GB | p5-gb-clickstream-gb-pilot-20261219194858 | INGESTED | $0.0156 |
| DE | p5-de-clickstream-de-pilot-20261219194858 | INGESTED | $0.0156 |
| IT | p5-it-clickstream-it-pilot-20261219194858 | INGESTED | $0.0156 |
| SG | p5-sg-clickstream-sg-pilot-20261219194858 | INGESTED | $0.0156 |

**Total: 5 calls, 150 keyword observations, $0.078** (projected worst-case was $0.036/call = $0.18; actual reconciled lower). Within the $1 absolute ceiling; existing prepaid balance only; no top-up, subscription, or recurring acquisition. One earlier US attempt (net req 415) was correctly **refused** by the authoriser (`SPEND_CEILING_MONTH`) and cost $0 — see §10.

## 6. Kalodata corroboration (origin-market, country-isolated; social-commerce units vs independent web search demand — distinct dimensions, not summed)

| Product | Origin | Kalodata units | Origin-mkt clickstream (head term) | Reading |
|---|---|---|---|---|
| Satin pillowcase | US | 11,006 | 18,727 | **Corroborated** — strong on both |
| Garbage bags | US | 5,268 | 7,633 | **Corroborated** — steady commodity |
| Hair towel wrap | US | 6,034 | 2,290 | Partial — TikTok-led, modest search |
| Satin bonnet | US | 889 | 2,646 | Corroborated — modest both |
| Adjustable dumbbell | GB | 30 | 15,380 | **Divergent** — high search, low TikTok (established category bought via search/retail, not TikTok-native) |
| Electric potato masher | GB | 118 | 2,550 | Corroborated — modest both |
| Collapsible trolley bags | GB | 123 | 478 | Consistent — niche, low both |
| Backpack | GB | 138 | 26,139 | **Divergent** — huge generic search, tiny TikTok sample |
| Midi skirt | SG | 670 | 373 | Corroborated — modest both (small SG market) |
| Bow earrings | DE | 172 | 0 | **Divergent** — TikTok sales but ~0 DE web search for translated terms (social-native trend, or DE-keyword localization gap — caveat) |

**Value demonstrated:** Clickstream adds a genuine independent demand lens. It **corroborates** several Kalodata winners (pillowcase, garbage bags) and **flags divergence** on others — distinguishing search-established categories (dumbbell, backpack) from social-native trends (bow earrings). This is exactly the independent demand/competition signal the architecture needs; it must never be summed with Kalodata or Amazon demand.

## 7. GPD.06 technical-acceptance evidence (NOT commercial acceptance)

The pilot demonstrates the independent (non-Google) search-demand pathway functions end-to-end under governance: authorised dispatch → provider 20000 → cost reconciled → per-product × per-country demand with trend, country-isolated. This is **technical** evidence that the Clickstream demand capability works. It is **NOT** commercial/subscriber acceptance: display stays disabled, GPD.06 remains OPEN (see §9). No GOLD flag is flipped.

## 8. Prior-run transparency (reuse-first finding)

Five `CLICKSTREAM_BULK_SEARCH_VOLUME` calls already existed from **2026-12-16** across the same 5 markets (GLOBAL tenant, keyword label `clickstream-bulk-demand`, $0.0144/call = $0.072). Their **results were never persisted and are now pruned**; the keywords were a generic label, not product terms. So no reusable per-product evidence survived — this pilot is **not a duplicate of usable data**; it acquired product-specific evidence that did not otherwise exist. The prior run proved the pipeline and the ~$0.015/call benchmark, and exposed the §3 results-retention gap.

## 9. Outstanding legal/operational risks BEFORE any subscriber-facing Clickstream activation

1. **Upstream provenance** — supplier authority confirmed; end-to-end panel-source licensing not independently closed. Founder decision required.
2. **Calibration** — panel-derived volume is modelled; needs calibration before any customer-facing demand claim.
3. **Independent Gmail verification** — the legal reply is founder-conveyed; a direct read (or forwarded copy) should back the register entry when Gmail access is restored.
4. **Dimension separation** — enforce in any future display that Clickstream is never summed with Amazon/Kalodata demand.
5. **Results retention** — no durable Clickstream store exists (§3); activation would need one.

Until all five are resolved and founder-approved, Clickstream stays **internal research only, display disabled**.

## 10. Tracker / Build Evidence reconciliation

- **GOLD: unchanged at 11/22.** No flag flipped. GPD.06 remains OPEN (technical evidence only; display gated).
- **Spending controls restored & verified:** `research_budget_config` = {enabled=false, authorized_market=SG, monthly_cap=$0.526, per_run=$0.075}; **zero** active `provider_call_budget` rows; pilot budget `active=false, consumed 5/6`. No recurring acquisition.
- **Build Evidence:** new row recorded (BE661 Clickstream pilot).
- **Migrations:** mig_515 only (committed 0323df8).

---

## 11. Clickstream persistence fix + technical closeout (2026-12-19, follow-on; $0 provider / $0 Lovable)

The §3 retention gap is now closed. The pilot is accepted as **technical** evidence; commercial acceptance stays OPEN.

**Reuse-first design (no parallel system).** Clickstream demand now persists into the EXISTING demand-evidence store `public.commerce_signals`, as a DISTINCT `signal_type='CLICKSTREAM_DEMAND'` with a distinct `dedup_key` prefix (`clickstream:<product>:<market>:clickstream_demand`), so it is never conflated with or summed into the Google-Ads `SEARCH_DEMAND` signal and the Google-demand consumers never read it.
- **mig_516** — new writer `fn_dataforseo_clickstream_ingest` (parses `tasks[0].result[0].items[]`); reaper `fn_dataforseo_search_volume_reap` made operation-aware (routes CLICKSTREAM ops to the new writer; SEARCH_VOLUME_LIVE unchanged); dispatcher `fn_dataforseo_execute_dispatch` v6 also enqueues CLICKSTREAM ops so future calls auto-persist when a product_keyword_map is supplied.
- **mig_517** — security correction: the `commerce_signals_visibility` trigger forces GLOBAL_SAFE (subscriber-readable) for global-tenant rows. The writer now owns rows under a **non-global founder tenant** (fail-closed: refuses null/global/non-founder owner) so the trigger stamps **TENANT_PRIVATE** — service-role + founder only, never subscriber-readable. The 50 rows first written under the global tenant were deleted and re-recovered under the founder tenant.

**Fields preserved per observation:** market (country), owner tenant (authorized scope), provider + endpoint, localized keyword, observation date, current + 12-month monthly search volumes, seasonality + momentum (reused `fn_classify_seasonality`/`fn_search_momentum`), provenance. Volume labelled `ESTIMATED` (panel-derived); provenance carries `do_not_sum=true`, `display=DISABLED`, and the mig_515 upstream-provenance + calibration caveats.
**Zero vs unknown:** item present & 0 → `OBSERVED_ZERO`; map keyword absent from response → `UNAVAILABLE`; present but non-numeric → `UNKNOWN`. Never fabricated.

**Recovery (no re-paid calls).** The 150 observations were recovered at **full fidelity** directly from the still-present `net._http_response` rows (416–420), not from this report — so 12-month history is intact. Result: **50 CLICKSTREAM_DEMAND signals = 10 products × 5 markets, 150 keyword observations** (OBSERVED 99 / OBSERVED_ZERO 51). No fabrication; no chargeable API calls (0 new clickstream dispatches; $0).

**Verification (all pass):** persistence (50/150); 12-month retrieval (min history length 12); country+keyword binding (e.g. DE backpack head = "rucksack" 23,830); idempotency (re-ingest → total stays 50, no duplicate); zero-vs-unknown (99/51 split); rights-gated access — **subscriber sees 0** CLICKSTREAM_DEMAND while still seeing shared SEARCH_DEMAND (34), **founder sees 50**; persistence after `net._http_response` id=416 deletion (US 10 signals / 30 obs survive); regression — reaper v3 ok, `fn_dataforseo_search_volume_ingest` unchanged, `fn_dataforseo_demand_sellers_selftest` 12/12, `fn_dataforseo_merchant_ingest_selftest` 16/16.

**GPD.06:** engineering readiness advanced (independent demand pathway now durable, retrievable, country/keyword-bound, rights-gated internal). **Commercial acceptance remains OPEN** pending upstream-provenance confirmation, panel-volume calibration, independent Gmail verification of the DataForSEO reply, and remaining validation. **GOLD unchanged at 11/22; no flag flipped.**

**Spend/controls preserved:** research_budget_config `enabled=false, authorized_market=SG, monthly_cap $0.526`; **zero active provider budgets**; no recurring acquisition; no top-up/subscription; Google-derived routes remain disabled.

**Outstanding limitations:** (1) commercial-display prerequisites above are external/founder decisions; (2) a future clickstream call auto-persists only when its dispatch supplies a `product_keyword_map` (else the reaper SKIPs, by design — demand must attribute to a product); (3) licensing: European IP Helpdesk + IPOI contacted (awaiting response); GS1 Ireland, Klarna, Affiliate.com enquiries pending — no duplicate enquiries sent.

**Migrations (this follow-on):** mig_516, mig_517.
