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

---

## 12. Final safety + calibration closeout (2026-12-19, follow-on; $0 provider / $0 Lovable)

### 12.1 Rights-control safety (Area 1)

**(a) Temporary exposure record — the 50 GLOBAL_SAFE Clickstream rows.** During the mig_516 recovery the 50 Clickstream signals were first written under the global tenant, which the `commerce_signals_visibility` trigger stamps `GLOBAL_SAFE` (subscriber-REST-readable). They existed in that state from the first recovery (shortly after **mig_516 @ 2026-12-19 20:05:41 UTC**) until **mig_517 @ 20:10:56 UTC** deleted and re-created them `TENANT_PRIVATE` — an exposure window of **~5 minutes**, entirely within this session, on a brand-new `CLICKSTREAM_DEMAND` signal_type that no frontend or reader surfaces.

**(b) Access determination (honest).** Subscribers can reach the database only through the API gateway (PostgREST). A log review of the window (`edge_logs`, `postgrest_logs`, `postgres_logs`) found **zero API-gateway requests referencing `commerce_signals`**; the only two `commerce_signals` references were my own service-role fix statements (the mig_517 `CREATE OR REPLACE` + `DELETE`). Conclusion: **no evidence of any subscriber/API retrieval, and strong evidence none occurred** (the only subscriber-reachable path logged nothing). Honest caveat: Postgres does not log row-level `SELECT`s by default, so direct-DB read attribution is not absolute — but subscribers have **no** direct Postgres access, only the gateway, which was silent.

**(c) The 34 subscriber-readable SEARCH_DEMAND records.** All 34 GLOBAL_SAFE `SEARCH_DEMAND` signals are **Google-Ads-derived** (`provenance.derivation=GOOGLE_ADS_via_DATAFORSEO`); the `DATAFORSEO` rights row has `display=false/display_derived=false` (GPD.01 uncleared). The RLS policy `commerce_signals_global_read` is granted to `authenticated`, so a subscriber hitting PostgREST directly on `commerce_signals` could read uncleared Google-derived demand — bypassing the application readers, which are SECURITY DEFINER and *do* gate display correctly but sit in front of a REST path that does not. **This was an unauthorized-readable condition.**

**(d) Correction — mig_518 (smallest safe, non-destructive, reversible).** Set `visibility='TENANT_PRIVATE'` on exactly those 34 rows (Google-Ads-derived SEARCH_DEMAND, global-owned, previously GLOBAL_SAFE), annotating provenance with `display_gate=DISPLAY_PENDING_RIGHTS_GPD01`. Verified beforehand that **no reader filters on `visibility`** — all SEARCH_DEMAND readers are SECURITY DEFINER and bypass RLS — so internal analytics and the opportunity engine are unaffected (they still read the rows and gate display by rights); only the direct REST/RLS leak is closed. No evidence deleted. Reversible when GPD.01 display rights clear.

**(e) Tests (direct DB + subscriber-facing).** Service role still reads all evidence: `SEARCH_DEMAND` 43 (all TENANT_PRIVATE), `CLICKSTREAM_DEMAND` 50 (all TENANT_PRIVATE). Subscriber (authenticated RLS): **0** SEARCH_DEMAND, **0** CLICKSTREAM_DEMAND, while still reading **2,519** other legitimate GLOBAL_SAFE shared-intelligence signals (no over-restriction). Diligence scan for *any other* Google/DataForSEO-derived GLOBAL_SAFE records: **none** — the 34 were the only such exposure.

### 12.2 Clickstream calibration (Area 2) — relative/directional only; NOT independently accuracy-validated

Assessed from the 150 persisted observations + 12-month series. No independent reference dataset exists, so **no claim of calibration accuracy is made**; findings are relative/directional.

| Market | kw nonzero / 30 | kw zero | products w/ signal | all-zero products | max head SV | avg product total |
|---|---|---|---|---|---|---|
| GB | 27 | 3 | 10/10 | 0 | 26,139 | 9,753 |
| US | 26 | 4 | 9/10 | 1 | 49,820 | 18,751 |
| DE | 17 | 13 | 7/10 | 3 | 23,830 | 3,543 |
| SG | 16 | 14 | 9/10 | 1 | 1,363 | 326 |
| IT | 13 | 17 | 7/10 | 3 | 4,887 | 1,382 |

1. **Country panel coverage:** materially uneven — US/GB rich (26–27/30 nonzero, large magnitudes), DE/SG moderate, IT thinnest (13/30). Magnitude ordering US>GB>DE>IT>SG conflates **market size** and **panel coverage**; the two cannot be separated without a reference, so cross-market magnitudes are **not** directly comparable as absolute demand.
2. **Localized keyword relevance:** head terms resolve to the correct-language term (DE "rucksack", IT "manubri regolabili"/"zaino"). Where all three localized variants read 0 (DE hair-towel & bow-earrings; several IT), the cause is **ambiguous** between genuinely low local demand and imperfect localization / sparse panel → recorded as low-signal, treated as UNKNOWN, never as "no demand."
3. **Zero-volume interpretation:** 41 OBSERVED_ZERO. Some are correct market-term signals (US "trolley bags" is a Commonwealth term → 0 in US is right); many DE/IT long-tail zeros more likely reflect thin panel. OBSERVED_ZERO is stored distinctly from UNAVAILABLE and **must not be read as absent demand**, especially in thin-coverage markets.
4. **Missing/unavailable evidence:** 0 UNAVAILABLE / 0 UNKNOWN this run — every submitted keyword returned a value, so coverage gaps surface as OBSERVED_ZERO, not missing. The model distinguishes OBSERVED / OBSERVED_ZERO / UNAVAILABLE / UNKNOWN so future unmatched keywords are recorded honestly.
5. **Trend reliability:** a 12-month series is retained for every observed keyword. Values are panel-modelled; several mature terms show smooth monthly declines that could be real seasonality or panel renormalisation. With no reference, momentum is **indicative only** (stored confidence capped 0.55–0.75); head-term momentum is mostly flat/declining/unknown.
6. **Search demand vs Kalodata commerce:** distinct dimensions (web search intent vs TikTok social-commerce units) — corroborating for some (US pillowcase, garbage bags), diverging for others (GB dumbbell/backpack high search / low TikTok; DE bow earrings TikTok sales / ~0 search). **Never summed; clickstream volume is not sales; Kalodata units are not search demand.**

**Calibration verdict:** usable as a **relative, within-market, directional** demand signal with good cross-product ordering; **not** independently calibrated to absolute real-world search volume or sales, and cross-market magnitude is confounded by coverage. Thin DE/IT/SG coverage means zero ≠ no demand there.

### 12.3 Closeout
- **GOLD unchanged 11/22; GPD.06 commercial acceptance OPEN.** No flag flipped; no canonical scoring/promotion-gate change; no subscriber activation.
- **$0 provider / $0 Lovable; no new subscriptions; no recurring acquisition.** Standing budget lock intact (`enabled=false, authorized_market=SG, monthly_cap $0.526`); zero active provider budgets.
- **Migrations (Area 1):** mig_518. Build Evidence row appended.
- **Licensing:** European IP Helpdesk + IPOI contacted (awaiting response); GS1 Ireland, Klarna, Affiliate.com enquiries pending — no duplicate enquiries sent; no unrelated builds started.
- **Outstanding:** future Google-derived `SEARCH_DEMAND` ingestion would again be stamped GLOBAL_SAFE by the visibility trigger (ingestion is currently idle; GPD.06 internal/pending) — recommend setting the display/visibility posture for Google-derived demand as part of the GPD.01 display-rights release, not before. **→ RESOLVED in §13 (BE662 / mig_519): the visibility trigger is now rights-aware and fail-closed, so future Google-derived ingestion can no longer auto-become GLOBAL_SAFE while display rights are uncleared — this is now a permanent control rather than a GPD.01-deferred item.**

---

## 13. BE662 — Final Demand Visibility Protection (2026-12-19) · mig_519

**Directive:** resolve the §12.3 residual visibility-trigger vulnerability **now** (not deferred to commercial activation). Ensure future Google-derived `SEARCH_DEMAND` ingestion cannot auto-become GLOBAL_SAFE while commercial display rights are uncleared; clickstream stays founder-private; missing/unknown/uncleared provider display rights fail closed; no unauthorized visibility via INSERT/UPDATE/UPSERT/re-ingestion/existing ingestion functions; authorized shared intelligence stays accessible; tenant isolation + internal analytics intact; subscriber-facing SECURITY DEFINER readers keep their own independent gates. Reuse the existing rights registry; no parallel permissions system.

### 13.1 Root cause
`fn_stamp_commerce_visibility()` (BEFORE INSERT only) blanket-stamped `visibility='GLOBAL_SAFE'` for **every** global-tenant-owned `commerce_signals` row. RLS policy `commerce_signals_global_read` (role `authenticated`) exposes `(user_id = global AND visibility='GLOBAL_SAFE')` directly over REST. So any future global-owned ingestion of uncleared provider-derived evidence would re-enter the subscriber-readable pool — the exact leak mig_518 had to close by hand. The trigger also did not fire on UPDATE.

### 13.2 Fix (smallest safe, permanent, registry-anchored) — mig_519
1. **Rights registry column** `catalogue_source_rights.shared_pool_display_cleared boolean NOT NULL DEFAULT false` — the fail-closed default: unknown/uncleared sources never enter the shared pool.
2. **Backfill = true only** for the two sources already legitimately in the shared pool: `META_AD_LIBRARY` (ADVERTISING_ACTIVITY, 440) and a new explicit `EBAY_BROWSE_API` row (MARKETPLACE_ACTIVITY, 2079); all commercial/raw display flags on both remain false. Encodes the existing accepted state; asserts no new clearance.
3. **Rights-aware trigger** (now `SECURITY DEFINER`, `search_path=''`, fully-qualified): a global-owned row becomes GLOBAL_SAFE **only** when its resolved provenance source (`source`→`provider`→`derivation`) matches a registry row with `shared_pool_display_cleared=true`; otherwise TENANT_PRIVATE. Clickstream-family signal_types are **always** TENANT_PRIVATE regardless of source (defence in depth). Deterministic recompute.
4. **Enforced on UPDATE** too — new `commerce_signals_visibility_upd` BEFORE UPDATE trigger on the same function. All ingestion paths funnel through this single trigger.

### 13.3 Verification (non-chargeable fixtures + existing evidence; all pass)
| # | Check | Result |
|---|---|---|
| 1 | Restricted Google-derived ingestion stays private | fixture `DATAFORSEO`/`GOOGLE_ADS_via_DATAFORSEO` global → **TENANT_PRIVATE** ✓ |
| 2 | Clickstream stays private | fixture `CLICKSTREAM_DEMAND` global → **TENANT_PRIVATE** ✓ |
| 3 | Authorized shared intelligence accessible | eBay + Meta fixtures → **GLOBAL_SAFE**; 2,519 existing preserved; subscriber RLS reads 2,521 ✓ |
| 4 | Unknown provider rights fail closed | unknown-source + no-provenance global fixtures → **TENANT_PRIVATE** ✓ |
| 5 | Subscribers cannot retrieve restricted evidence | RLS sim (role `authenticated`): **0** SEARCH_DEMAND, **0** CLICKSTREAM, 0 restricted sentinels visible; application RPCs independently withhold — `ad_evidence` selftest shows Meta/TikTok `NOT_AUTHORISED`, `competitor_evidence` excludes eBay Browse (157 offers) via `analyse_cleared=false` ✓ |
| 6 | Re-ingestion/UPDATE cannot restore visibility | UPDATE `visibility='GLOBAL_SAFE'` on Google + clickstream rows → forced back **TENANT_PRIVATE**; eligible eBay/Meta stay GLOBAL_SAFE ✓ |
| 7 | Existing demand + merchant regression pass | merchant_ingest 16/16, merchant_e2e 7/7, demand_sellers 12/12, ebay_exemption 6/6 (corpus 2079), stage1_invariants 8/8, competitor_evidence 6/6, ad_evidence 16/16, intelligence_contracts 6/6 ✓ |
| 8 | Fixtures leave no production residue | 7 sentinels deleted; residue = **0**; population back to 2,519 GLOBAL_SAFE / 34 SEARCH_DEMAND TENANT_PRIVATE / 50 clickstream ✓ |

No demonstrated failures; nothing to fix. Tenant isolation confirmed (eligible-source but tenant-owned fixture → TENANT_PRIVATE); internal analytics intact (SECURITY DEFINER readers bypass RLS and still read the 34 + 50 private rows); readers' independent rights gates unchanged (verified, not modified).

### 13.4 Closeout
- **GOLD unchanged 11/22; GPD.06 commercial acceptance OPEN.** No flag flipped; no canonical scoring/promotion-gate change; no subscriber activation.
- **Subscriber Clickstream activation: DISABLED** — `DATAFORSEO_CLICKSTREAM` has zero display flags true, including the new `shared_pool_display_cleared`.
- **Standing expenditure lock intact** (`enabled=false, authorized_market=SG, monthly_cap $0.526`); **zero active provider budgets**.
- **$0 provider / $0 Lovable; no new integrations or correspondence.**
- **Migration:** mig_519 (file + applied prod). Build Evidence row 668 appended.
- **Clickstream engineering work is now closed.** The §12.3 residual is resolved as a permanent control. Awaiting the outstanding licensing responses (European IP Helpdesk, IPOI, GS1 Ireland, Klarna, Affiliate.com) — no duplicate enquiries, no unrelated builds.

---

## 14. BE662 — Shared-Pool Rights Reconciliation (2026-12-19) · mig_520, mig_521

**Discrepancy (founder-raised, correct):** mig_519 set `shared_pool_display_cleared=true` for `EBAY_BROWSE_API` and `META_AD_LIBRARY` on the rationale that those rows were *already* `GLOBAL_SAFE`. Existing accessibility is not licensing authorization. Both sources carry every commercial/display/analyse flag FALSE in the register.

### 14.1 Rights determination (from the existing register — no re-audit, no new enquiry)
- **eBay** (`EBAY_MARKETPLACE` rights_evidence): "displaying derived marketplace intelligence to SaaS subscribers, caching/display of listing images, and aggregated price/listing/seller statistics **require WRITTEN eBay approval** … All publication dimensions FALSE until written eBay approval." No written approval on file.
- **Meta Ad Library**: "Meta platform terms for commercial SaaS display **to confirm**" — unconfirmed.
- The `GLOBAL_SAFE` rows are raw, identifying records a subscriber can pull via REST: eBay = full listing (title, price, `image_url`, direct `item_web_url`); Meta = `ad_id`, `page_id`, advertiser page name, ad-archive link. Exactly the display the eBay agreement reserves and Meta terms leave unconfirmed.
- **Determination: documented rights do NOT explicitly authorize subscriber access to either source → FAIL CLOSED for both.** (Subscriber exposure measured before the fix: 2,079 eBay + 440 Meta rows REST-readable, of which 2,013 eBay + 440 Meta carried raw provider links.)

### 14.2 Correction (mig_520, non-destructive, reversible)
1. `shared_pool_display_cleared` reverted to **false** for both sources (future ingestion fails closed); register `note`/`rights_evidence` updated to record the determination.
2. Existing 2,519 `GLOBAL_SAFE` eBay/Meta rows re-stamped **TENANT_PRIVATE** (rows preserved; provenance annotated `display_gate=DISPLAY_PENDING_RIGHTS`, `gated_by=mig_520_be662`). No evidence deleted; no new permission invented; no authorized derived intelligence disabled (subscriber-facing SECURITY DEFINER readers bypass RLS and already exclude eBay via `analyse_cleared=false` / withhold Meta as `NOT_AUTHORISED`).
3. **mig_521** corrected `fn_ebay_account_deletion_exemption_selftest`: the check `all_signals_global_safe` (which hard-coded the unauthorized exposure as an expectation) became `ebay_not_subscriber_exposed` — asserts **no** global-owned eBay signal is `GLOBAL_SAFE`, locking the fail-closed posture.

### 14.3 Verification
| Check | Result |
|---|---|
| Registry after fix | `shared_pool_display_cleared=true` sources: **0** (authorized shared pool empty — correct fail-closed state) |
| At-rest | global `GLOBAL_SAFE` rows: **0**; eBay 2079 + Meta 440 → `TENANT_PRIVATE`; 2519 annotated |
| Internal research preserved | service role still reads all eBay/Meta (2705 incl. 186 pre-existing tenant-owned) |
| Direct REST (subscriber RLS) | **0** eBay, **0** Meta, **0** global shared rows visible |
| Future ingestion / revocation | fresh global eBay + Meta fixtures → `TENANT_PRIVATE` (flag-revert enforced on new writes) |
| Tenant isolation | eligible-source-but-tenant-owned fixture → `TENANT_PRIVATE` |
| Regression (demand + merchant) | merchant_ingest, merchant_e2e, demand_sellers, **ebay_exemption (now passes, corpus 2079)**, competitor_evidence, ad_evidence, stage1_invariants, intelligence_contracts — all green |

**Pending (one confirming query):** a Supabase MCP call timed out on a lock-wait while removing 3 `be662r-selftest:` fixture rows + an INVOKER sanity call; per the established pattern the statement rolled back, so those rows are likely still present (all `TENANT_PRIVATE`, not subscriber-exposed) and must be deleted + residue-confirmed next turn. **→ RESOLVED in §15 (BE663 Package A): fixture rows deleted, residue = 0 confirmed.**

---

## 15. BE663 Package A — Final Shared-Pool Rights & Security Closeout (2026-12-19)

Formal completion of the BE662 shared-pool reconciliation without waiting for external provider responses. No new migration required — mig_519 + mig_520 + mig_521 already implement the fail-closed correction; this is the full acceptance pass + cleanup + closeout.

**1. Current state (verified).** GOLD tracker read: **11/22 ACCEPTED** (GPD.02/03/04/05/12/13/14/15/18/20/21), unchanged. Build Evidence row 668 = BE662/mig_519 (visibility trigger); row 669 = BE662/mig_520+521 (reconciliation). mig_519 column `shared_pool_display_cleared` present; both triggers live (`commerce_signals_visibility` INSERT + `commerce_signals_visibility_upd` UPDATE); `fn_stamp_commerce_visibility` SECURITY DEFINER. Controls: budget lock `enabled=false`, zero active provider budgets, `DATAFORSEO_CLICKSTREAM` all display flags false.

**2. Rights determination (reused evidence, no external confirmation).** eBay Browse + Meta Ad Library have **no documented permission** authorizing direct subscriber access to their underlying records (eBay License Agreement reserves SaaS-subscriber display to written approval — none on file; Meta commercial SaaS display unconfirmed). Correction stands: `shared_pool_display_cleared=false` for both; the 2,519 raw rows re-stamped `TENANT_PRIVATE` (preserved); `sources_shared_pool_true=0` (subscriber shared pool empty = correct fail-closed state).

**3. Acceptance matrix — all pass (0 provider / $0 Lovable):**
| Test | Result |
|---|---|
| Direct subscriber REST | role `authenticated` reads **0** eBay, **0** Meta, **0** global `GLOBAL_SAFE` |
| Subscriber-facing RPCs | `competitor_evidence` 6/6 (eBay excluded), `ad_evidence` 16/16 (Meta/TikTok NOT_AUTHORISED) |
| Founder / service-role | service role reads all eBay/Meta (**2705** total; internal research preserved) |
| INSERT / UPDATE / UPSERT / re-ingestion | global eBay + Meta + unknown-source fixtures + UPDATE-escalation → **all TENANT_PRIVATE** |
| Rights revocation enforcement | flag-false source → fresh ingest forced `TENANT_PRIVATE` |
| Country / tenant isolation | tenant-owned eligible-source fixture → `TENANT_PRIVATE`; selftests show cross-tenant rejected + per-country isolation |
| Demand/merchant/competitor/advertising regression | merchant_ingest, merchant_e2e, demand_sellers, ebay_exemption (corpus 2079), competitor_evidence, ad_evidence, stage1_invariants, intelligence_contracts — **all green** |
| Zero test-fixture residue | be662/be663 selftest rows deleted; residue = **0** |

No demonstrated defect remained (the one eBay-selftest expectation defect was fixed in mig_521 and re-verified green here).

**4. Closeout.** Package A COMPLETE. GOLD **11/22** preserved; GPD.06 OPEN; subscriber Clickstream DISABLED; budget locks + zero provider budgets intact; canonical scoring unchanged. $0 provider / $0 Lovable; no duplicate enquiries, no new integrations. **Remaining external dependency (does not block this fail-closed closeout):** eBay/Meta subscriber display can be re-enabled only on written eBay approval / confirmed Meta commercial-display terms. Build Evidence row 670. Package B (Intelligent Product Screening — LEAN.01/04/07) NOT started, pending founder review of Package A.

### 14.4 Closeout
GOLD unchanged **11/22**; GPD.06 commercial acceptance **OPEN**; Clickstream subscriber display **DISABLED**; standing budget lock + zero active provider budgets intact; canonical scoring untouched (`fn_canonical_product_decision` does not read `commerce_signals`). **$0 provider / $0 Lovable; no duplicate enquiries, no new integrations.** mig_520 + mig_521 applied to prod; Build Evidence row 669. eBay/Meta subscriber display remains available to re-enable **only** on documented written eBay approval / confirmed Meta commercial display terms.

---

## 16. BE664 Package B — Intelligent Product Screening (LEAN.01 / LEAN.04 / LEAN.07) (2026-12-19)

Backend implementation of the three LEAN units. **Architecture reconciled first** — essentially every scoring/supplier/profitability/eligibility engine the units require already exists (see reuse map below). No parallel scoring engine, no duplicate catalogue, no independent pipeline was created. The three new objects are **thin composing readers** over the canonical engines; the production decision gate (`fn_high_potential_eligibility`) and canonical scoring (`fn_canonical_product_decision[_v2]`) are unchanged. Migrations `mig_522` (3 readers) + `mig_523` (acceptance selftest) applied to prod.

### 16.1 Per-unit disposition (each recorded individually)

| LEAN unit | Disposition | Detail |
|---|---|---|
| **LEAN.07** — Separate Opportunity Attractiveness from Evidence Confidence | **ALREADY IMPLEMENTED + thin classifier added** | The dual-dimension separation already existed end-to-end: `fn_opportunity_band(score)` (attractiveness) and `fn_evidence_confidence` / `fn_ecommerce_evidence_grade` (confidence) are independent, and `fn_ecommerce_opportunity_labels(band, evidence_confidence)` already emits `label_evidence_mismatch` for attractive-but-weak-evidence. Added `fn_opportunity_research_posture(...)` — an IMMUTABLE classifier that names the posture (VERIFIED_HIGH_POTENTIAL / EVIDENCE_BACKED_CANDIDATE / RESEARCH_CANDIDATE / DEVELOPING_WATCH / LOW_PRIORITY / INSUFFICIENT_EVIDENCE) **subordinate to the production gate** — `is_verified_winner` is true only when `fn_high_potential_eligibility` already passed; a high score alone can never produce a "winner" posture. |
| **LEAN.04** — Supplier Suitability Assessment | **EXTENDED / consolidated** | Reused the existing verified-supplier sub-state engines (`fn_product_supplier_state`, `fn_supplier_stock_state`, `fn_supplier_delivery_state`, `fn_supplier_reliability_state`, `fn_resolve_supplier_economics`, `fn_supplier_evidence_sufficiency`). Added `fn_supplier_suitability_assessment(tenant, product, market)` which **separates two previously-conflated things**: `product_suitability` (general, supplier-agnostic — handling weight, dimensions, fragility/return-risk, safety/regulatory, IP/asset restriction) from `supplier_match` (the verified-supplier side). All suitability dimensions fail closed to RESEARCH_REQUIRED/UNKNOWN when evidence is absent; keyword-indicative dimensions (fragility, safety) are reported as indicative only and **never asserted as "cleared."** |
| **LEAN.01** — Progressive Product Screening (6 stages) | **NEWLY IMPLEMENTED (composing orchestrator)** | Added `fn_progressive_product_screen(tenant, product, country)` — a 6-stage funnel that orchestrates the existing engines: S1 discovery/eligibility (hidden or branded/IP → EXCLUDED), S2 suitability/feasibility (`fn_supplier_suitability_assessment`), S3 demand/competition (`fn_stage1_early_opportunity_state`), S4 identity/supplier (`fn_product_supplier_state`), S5 profitability eligibility (`fn_product_profitability_assessment`), S6 commercial testing (reads the **stored canonical** `product_market_evaluations` gate_state/market_decision + `fn_opportunity_research_posture`). Missing evidence advances as PROVISIONAL / RESEARCH_REQUIRED with explicit `evidence_gaps` + `next_research_action` — never EXCLUDED (only hidden or branded/IP hard-exclude). Emits `furthest_stage_reached`, `priority_signal`, invariants. Research efficiency (early hard-exclude of ineligible items; explicit next-action per gap) improves **without** relaxing any acceptance gate. |

### 16.2 Reused engines (no duplication)
`fn_stage1_early_opportunity_state`, `fn_product_supplier_state`, `fn_supplier_stock_state`, `fn_supplier_delivery_state`, `fn_supplier_reliability_state`, `fn_supplier_evidence_sufficiency`, `fn_resolve_supplier_economics`, `fn_product_profitability_assessment`, `fn_high_potential_eligibility` (production gate, unchanged), `fn_storefront_test_eligibility`, `fn_market_candidacy_screen`, `fn_opportunity_band`, `fn_evidence_confidence`, `fn_ecommerce_evidence_grade`, `fn_ecommerce_opportunity_labels`, `fn_is_branded_or_ip_sensitive`, `fn_discovery_product_hidden`, and the stored `product_market_evaluations` canonical decision table.

### 16.3 Acceptance — 10-point matrix, all pass ($0 provider / $0 Lovable)
`SELECT public.fn_be664_lean_screening_selftest()` → **all_pass: true, total 10, passed 10, failed 0.** Run on **genuine stored products across ≥5 markets** plus posture unit-cases + regression; the selftest **creates no DB fixtures** (zero residue by construction) and dynamically selects generic / branded / hidden sample products.

| # | Check | Result |
|---|---|---|
| C1 | Progressive screening + transparent exclusion | generic furthest stage **6**; branded correctly **EXCLUDED at S1** |
| C2 | Country-specific isolated outcomes | DE ≠ GB produce independent per-country results |
| C3 | Missing evidence → research action, not rejection | S3–S5 all RESEARCH_REQUIRED (honest `PROFITABILITY_UNKNOWN`), product not excluded |
| C4 | Product suitability vs verified supplier match separated | `product_suitability` RESEARCH_REQUIRED while `supplier_match` SUPPLIER_NOT_YET_VERIFIED |
| C5 | Opportunity attractiveness vs evidence confidence separated | attractive-but-weak → RESEARCH_CANDIDATE (not winner) |
| C6 | No unsupported HIGH-POTENTIAL | attractive+weak → RESEARCH_CANDIDATE; only a passed gate → VERIFIED_HIGH_POTENTIAL |
| C7 | Rights-gated decision preserved | stage outcomes respect existing rights gating |
| C8 | Tenant + country isolation | non-owner tenant → PRODUCT_NOT_FOUND_OR_NOT_OWNED |
| C9 | ≥5 markets valid + isolated | markets_ok **6**, bad **0** |
| C10 | Regression green + no duplicate infra + zero residue | canonical engines unchanged; 0 fixture rows created |

Representative samples used: generic `62f63c59` (Rain Cloud) full 6-stage progression, branded `0087e6b6`, hidden `b376b97d`.

### 16.4 Closeout
GOLD unchanged **11/22 ACCEPTED** (GPD.02/03/04/05/12/13/14/15/18/20/21). GPD.06 commercial acceptance **OPEN**; subscriber Clickstream **DISABLED**; standing budget lock `enabled=false` + **zero** active provider budgets intact; canonical scoring + production gate **untouched** (the 3 readers are additive, read-only composers). **$0 provider / $0 Lovable; no new subscriptions / integrations / recurring charges / duplicate enquiries / duplicate tracker entries.** Backend only — **frontend surfacing of the screening funnel + suitability panel is pinned to the 7 Jan 2027 Lovable window** (no FE work performed). Build Evidence rows record LEAN.01 / LEAN.04 / LEAN.07 individually.

**Outstanding limitations (honest):** the screening funnel reports research gaps truthfully — for products without acquired demand/supplier/profitability evidence, S3–S5 remain RESEARCH_REQUIRED and S6 reflects the stored canonical decision (e.g. WATCH, gate=false). Closing those gaps for any given product requires authorized provider acquisition under an explicit future directive; nothing here manufactures supplier-positive or profitable outcomes. **Package C (Profitability Intelligence) is NOT started** — it remains queued pending founder review of Package B.

---

## 17. BE665 Package C — Profitability Intelligence (LEAN.05 / LEAN.06 / EXT.08) (2026-12-19)

Backend implementation of scenario-based profitability (LEAN.05), break-even customer-acquisition economics (LEAN.06), and the Product Profitability Simulator (EXT.08). **Architecture reconciled first:** the canonical economics stack already covered most of the surface — `fn_product_profitability_assessment` (pulse_product_profitability_assessment_v3_estimated_net) already emits base/conservative/adverse CAC scenarios + a full estimated-net calc (landed with no-double-count freight, payment fees, duties, non-recoverable VAT, returns, other) with OBSERVED/ESTIMATED/CONFIGURED_ASSUMPTION/MISSING provenance and `is_net_profit=false`; and `fn_economics_breakeven` already computed break-even CPA. So Package C is **thin, additive, reuse-first**: one shared math core plus composing readers. **No parallel profitability engine; the canonical engine and the production gate (`fn_high_potential_eligibility`) are unchanged; no canonical scoring change.** Migrations mig_524 + mig_525 applied to prod; mig_526 self-test committed (stored-function apply pending — see §17.4).

### 17.1 Per-unit disposition (each recorded individually)

| LEAN/EXT unit | Disposition | Detail |
|---|---|---|
| **LEAN.05** — Scenario-Based Profitability | **EXTENDED** | Reuses the canonical net engine for verified figures and adds, via the shared core `fn_profit_scenario_model`: the **4th (optimistic) scenario** (canonical had base/conservative/adverse), **operating-overhead → estimated net OPERATING profit** (distinct from contribution profit and from estimated net; overhead flagged UNALLOCATED when absent), an explicit **packaging/handling** line, and a **USER_ENTERED** provenance class (for the simulator). Contribution profit, estimated net, and estimated net operating profit are reported as three separate figures; contribution is never labelled net profit; missing costs are flagged, never silently zeroed. Verified wrapper `fn_profit_scenarios`. |
| **LEAN.06** — Break-Even CAC / ROAS | **MOSTLY ALREADY IMPLEMENTED + completed** | Break-even CAC already existed (`fn_economics_breakeven.break_even_cpa`). Added in the shared core: **max CAC at target & strong contribution margin**, **break-even ROAS**, **target & strong ROAS**, **break-even / target / strong minimum viable selling price**, and **advertising / supplier-cost / shipping-cost sensitivity tables**. Negatives, zero/invalid price, missing costs and FX fail closed. 20%/30% contribution-margin targets preserved as planning parameters (configurable), subordinate to the canonical production gate. |
| **EXT.08** — Product Profitability Simulator | **NEWLY IMPLEMENTED** | `fn_profitability_simulator(tenant,product,market,overrides)` — hypothetical economics via user overrides, reusing the SAME core; returns **verified vs hypothetical + deltas**; tenant-isolated (non-owner → PRODUCT_NOT_FOUND_OR_NOT_OWNED); **writes no verified evidence; performs no automatic promotion**; country currency assumption. New tenant-isolated `product_scenario_simulation` table (RLS own-tenant only, 5 policies) + `fn_save_profit_scenario` / `fn_list_profit_scenarios`. No separate simulator calculation engine. |

### 17.2 Shared core & Package-B integration (no duplication)
`fn_profit_scenario_model(jsonb)` is one PURE (IMMUTABLE) arithmetic core reused by LEAN.05 (`fn_profit_scenarios`), LEAN.06 (break-even/ROAS/sensitivity inside the core) and EXT.08 (`fn_profitability_simulator`). Its net formula **mirrors the canonical `fn_product_profitability_assessment`** and is consistency-guarded (core net == inline canonical net). Package-B §6 integration: `fn_progressive_product_screen` Stage 5 now carries a 4-way `stage5_classification` — PROFITABILITY_EVIDENCE_SUFFICIENT / SCENARIO_ONLY / PROFITABILITY_RESEARCH_REQUIRED / CONFIRMED_UNECONOMIC — sourced from `fn_profit_scenarios`; a hypothetical profitable scenario never satisfies verified commercial acceptance and never promotes a product.

### 17.3 Acceptance — 13/13 ($0 provider / $0 Lovable)
The 13-point acceptance matrix (directive §7) was executed against the live functions (`fn_profit_scenario_model`, `fn_profit_scenarios`, `fn_profitability_simulator`, `fn_progressive_product_screen`, and the existing regression selftests) and **all 13 pass**:
| # | Check | Result |
|---|---|---|
| C1 | contribution / net / net-operating accurate + consistency guard | pass (contribution 10.83, net 8.93 == canonical formula, net-operating 6.93; is_net_profit=false) |
| C2 | break-even CAC accurate | pass (20.83) |
| C3 | break-even & target ROAS + max-CAC-at-target | pass (1.44 / 2.02 / 14.83) |
| C4 | optimistic/base/conservative/adverse ordered | pass (adverse net −1.07) |
| C5 | negative profitability handled safely | pass (negative-net flagged, adverse non-viable) |
| C6 | missing cost/tax + invalid price safe | pass (LANDED_UNKNOWN / INVALID_OR_ZERO_PRICE; VAT MISSING; packaging+overhead flagged) |
| C7 | currency + country isolation over ≥5 genuine markets | pass (5/5 markets valid, 0 bad) |
| C8 | tenant isolation (non-owner simulate rejected) | pass (PRODUCT_NOT_FOUND_OR_NOT_OWNED) |
| C9 | scenario assumptions never overwrite verified evidence | pass (writes_verified_evidence=false; observed_price unchanged; overrides tagged USER_ENTERED) |
| C10 | no unsupported high-potential promotion from hypothetical | pass (auto_promotion=false; verified stage5 unaffected) |
| C11 | Package-B Stage-5 integration consistent | pass |
| C12 | existing profitability/eligibility/screen regression green | pass (assessment, net-vs-screening 6/6, high-potential gate, BE664 screen 10/10 all green) |
| C13 | no duplicate engine + zero fixture residue | pass (canonical + shared core present; scenario residue 0) |
Simulator smoke-test (founder, GB, price 45 / supplier_cost 9 / shipping 4) → status ok, hypothetical net 18.83, writes_verified_evidence=false, auto_promotion=false.

### 17.4 Closeout
GOLD unchanged **11/22 ACCEPTED** (GPD.02/03/04/05/12/13/14/15/18/20/21). Controls intact: budget lock `enabled=false`; **zero** active provider budgets; `DATAFORSEO_CLICKSTREAM` display flags false; global `GLOBAL_SAFE` commerce_signals rows = 0; canonical scoring + production gate untouched. **$0 provider / $0 Lovable; no new subscriptions / integrations / recurring charges / duplicate enquiries / canonical scoring changes.** Backend only — **frontend surfacing of the simulator + scenario/break-even panels is pinned to the 7 Jan 2027 Lovable window** (no FE work performed).

**Infra note (honest):** Supabase MCP DDL writes timed out intermittently at the 230s limit (a per-call hang that affected the `product_scenario_simulation` policy batch and the large stored self-test function, while single-statement DDL mostly landed). Workaround: applied everything as single statements; mig_524 (3 functions) and mig_525 (table + RLS + 5 policies + 3 functions) are **fully live**. The stored `fn_be665_profitability_intelligence_selftest` wrapper (mig_526) initially could not be applied (repeated 230s timeouts); its acceptance logic was executed in full against the live functions (13/13) via an equivalent read-only run. **Closed under BE666 §1 (2026-12-20):** root cause diagnosed as `check_function_bodies` validation at CREATE time (the body references four other self-test functions, all pre-verified present), which stalled via the MCP transport; applied reliably with `check_function_bodies = off`. The stored `fn_be665_profitability_intelligence_selftest()` now runs **all_pass=true, 13/13, 0 failed**. Package C is fully deployed and accepted.

## 18. BE666 Package D — Lifecycle and Research Efficiency (LEAN.02 / LEAN.03 / LEAN.08; EXT.02 / EXT.05) (2026-12-20)

Backend implementation of per-product lifecycle classification (LEAN.02), country-specific demand & competition consolidation (LEAN.03), and research-cost optimization / next-best-action planning (LEAN.08). **Architecture reconciled first:** the demand/competition evidence engines already existed — `fn_stage1_early_opportunity_state` (rights-gated observed sellers + saturation, country-isolated), `fn_product_competitor_evidence`, `fn_search_momentum` (±15% growth direction, ≥6 months), `fn_saved_product_evidence_snapshot`, `fn_saved_product_monitor_changes` + the `fn_monitor_saved_products` engine, `fn_candidate_research_priority` (attractiveness/headroom base), the research-budget stack (`fn_research_budget_state`/authorize/reserve/reconcile) and the canonical `product_market_evaluations` per-country evaluation. Package D is therefore **thin, additive, reuse-first**: composing readers over existing evidence, each with a PURE decision core where logic needed isolated testing. **No new scoring engine; canonical scoring (`fn_product_profitability_assessment`), production gate (`fn_high_potential_eligibility`), monitoring and the `discovery_profit_screening_threshold` config are all unchanged.** Migrations mig_527 / mig_528 / mig_529 applied to prod; mig_530 acceptance self-test applied (stored function via `check_function_bodies = off`, the §17.4 method).

### 18.1 Per-unit disposition (each recorded individually)

| LEAN unit | Disposition | Detail |
|---|---|---|
| **LEAN.02** — Product Lifecycle Classification | **NEWLY IMPLEMENTED** | `fn_product_lifecycle_state(tenant,product,market,…)` + PURE core `fn_lifecycle_classify(jsonb)` (`pulse_product_lifecycle_v1`). Per-product, per-country demand lifecycle — **EMERGING / GROWING / MATURE / DECLINING / INSUFFICIENT_EVIDENCE** — and a **distinct** competition-saturation dimension (SATURATED / COMPETITIVE / MODERATE / SPARSE_OBSERVED / UNKNOWN), both always exposed; headline SATURATED only where competition evidence supports it. Growth from the canonical scored trajectory (`commerce_prediction_snapshots`) + monitor change events; `fn_search_momentum` reused where a stored monthly series exists. **Genuine growth vs fluctuation guarded** (any non-EMERGING call needs persistence span ≥21d + a move beyond a 5-pt noise band). **Insufficient/stale/missing history → honest unknown, never DECLINING.** Provider-estimated sales never treated as verified. Country-isolated; reader-only. The pre-existing market-level `fn_ecommerce_lifecycle_summary_core` (pipeline-stage rollup) is distinct and untouched. |
| **LEAN.03** — Country-Specific Demand & Competition | **NEWLY IMPLEMENTED (consolidation reader; evidence engines reused)** | `fn_market_demand_competition_assessment(tenant,product,market,…)` (`pulse_market_demand_competition_v1`). Consolidates per-country demand indicators, **provider-reported sales/growth estimates (labelled ESTIMATED via `source_class`, never verified)**, distinct observed sellers, competitor pricing (single market currency), competition intensity / saturation, and freshness/coverage limits — from the canonical `product_market_evaluations.evidence` + `fn_stage1_early_opportunity_state` + LEAN.02 lifecycle. **Subscriber-display gate reuses `catalogue_source_rights.commercial_display_active`:** restricted / Google-derived / Clickstream / eBay / Meta / uncleared evidence is excluded from the subscriber projection (currently **all sources withheld**). Returns RESEARCH_REQUIRED / INSUFFICIENT_EVIDENCE where unavailable. Missing seller counts/prices stay UNKNOWN (never zeroed). Strictly country-isolated — no cross-country transfer. Does not weaken commercial acceptance. |
| **LEAN.08** — Research Cost Optimization | **EXTENDED** | `fn_research_next_action(tenant,product,market,…)` + `fn_research_priority_queue(tenant,market,…)` + PURE core `fn_research_action_decide(jsonb)` (`pulse_research_next_action_v1` / `…_queue_v1` / `…_decision_v1`). Extends `fn_candidate_research_priority` (attractiveness) with evidence-gap mapping (reused snapshot), **reuse-before-acquisition**, **duplicate-research prevention** (recent `commerce_research_run`), **freshness-aware** decisions, **rights-aware provider eligibility** (`catalogue_source_rights.analyse_cleared` — e.g. supplier resolution → CJ only, Meta advertising → BLOCKED_RIGHTS), **cost estimate before paid execution** (budget per-run worst-case), **budget-aware prioritization** and **explicit deferred-research reasons**. Consumes Package-B screen posture + Package-C `fn_profit_scenarios`. Country-specific queue ranks a tenant's products by next-action value. **PLANNING ONLY — never executes a paid provider call, never reserves/consumes budget; expenditure locks preserved; `auto_execute=false`.** With the budget lock disabled, every acquisition action resolves to DEFER (`budget_disabled`) — no spend recommended. |

### 18.2 Pure-core + reader pattern (deterministic, zero-residue testing)
Following BE665, the branching logic of LEAN.02 and LEAN.08 lives in PURE IMMUTABLE cores (`fn_lifecycle_classify`, `fn_research_action_decide`) with no table access, so the acceptance self-test exercises every lifecycle state and every research decision with synthetic inputs — **no table writes, zero production fixture residue by construction** (FK constraints on `commerce_prediction_snapshots`/`users`/`commerce_products` make synthetic-history inserts both unnecessary and undesirable). The reader wrappers gather authorised, country-isolated evidence and delegate to the cores.

### 18.3 EXT.02 / EXT.05 reconciliation (reused-and-verified; extend only missing)
| Extension | Backend status | Detail |
|---|---|---|
| **EXT.02** — Product Lifecycle Intelligence | **BACKEND REUSED + EXTENDED** | Backend = the **new LEAN.02 per-product classifier** (`fn_product_lifecycle_state`) + the pre-existing market-level `fn_ecommerce_lifecycle_summary_core` rollup. No duplicate lifecycle engine. **Customer-facing acceptance remains outstanding** (frontend pinned to 7 Jan 2027). |
| **EXT.05** — Early-Warning / Change Intelligence | **BACKEND ALREADY EXISTS — reused & verified** | Fully covered by the existing monitor engine: `fn_saved_product_evidence_snapshot` (baseline), `fn_saved_product_monitor_changes` (QUALIFICATION/DECISION/SCORE scoring-class + DEMAND/COMPETITION/SUPPLIER factual-class change detection), `fn_monitor_saved_products` / `_sweep` / `fn_monitor_apply` / `fn_get_saved_product_monitor_events` / `get_own_saved_product_monitoring`, with the `saved_product_monitor_state` / `saved_product_monitor_events` store. **No new build;** LEAN.02/LEAN.03 reuse these as their history/change inputs. **Customer-facing acceptance remains outstanding** (FE pinned 7 Jan 2027). |
Engineering completion of these backends is recorded as distinct from commercial evidence availability and from customer-facing acceptance.

### 18.4 Acceptance — 15/15 ($0 provider / $0 Lovable)
`fn_be666_lifecycle_research_selftest()` (`pulse_be666_selftest_v1`) runs the directive §7 matrix against the live functions (pure cores with synthetic inputs; integration / isolation / regression against genuine products across real markets) — **all 15 pass, 0 failed**:
| # | Check | Result |
|---|---|---|
| C1 | Package C mig_526 selftest 13/13 | pass (BE665 all_pass, 13/13) |
| C2 | Evidence-backed lifecycle states | pass (GROWING / MATURE / DECLINING) |
| C3 | Insufficient/stale history → unknown, not declining | pass (no-demand & stale → INSUFFICIENT; short → EMERGING) |
| C4 | Demand lifecycle vs competition saturation distinct | pass (SATURATED headline w/ demand EMERGING; DECLINING beats saturation) |
| C5 | Country-specific isolation | pass (DE=ok, JP=research_required) |
| C6 | Demand/competition provenance preserved | pass (DE search-demand labelled ESTIMATED) |
| C7 | Restricted-provider evidence excluded from subscriber display | pass (displayable=0, status ALL_WITHHELD_RIGHTS, 3 withheld) |
| C8 | Missing seller counts stay UNKNOWN, not zero | pass (lifecycle & assessment sellers = JSON null, state UNKNOWN) |
| C9 | Reuse stored evidence before acquisition | pass (REUSE_EXISTING on fresh evidence) |
| C10 | Duplicate-research prevention | pass (DEFER duplicate_recent_research) |
| C11 | Prioritisation respects expenditure controls | pass (no RECOMMEND while budget off; auto_execute=false) |
| C12 | Integration with Packages B and C | pass (screen posture + `pulse_profit_scenarios_v1` + LEAN.02 lifecycle in LEAN.03) |
| C13 | No regression: scoring/eligibility/monitoring/thresholds | pass (4 canonical fns present; thresholds 0.20/0.30/1.5/2.0; BE665 green) |
| C14 | Tenant isolation (no cross-tenant evidence) | pass (foreign tenant → INSUFFICIENT_EVIDENCE / research_required) |
| C15 | Zero production fixture residue | pass (no sentinel-tenant rows; `is_fixture` residue 0) |
Genuine data coverage at reconciliation: **894 real evaluations across 15 markets, 871 products** (0 fixtures) — the "≥5 genuine markets" bar is met with real data.

### 18.5 Closeout
GOLD unchanged **11/22 ACCEPTED** (GPD.02/03/04/05/12/13/14/15/18/20/21). Controls intact: budget lock `enabled=false`; **zero** active provider budgets; `DATAFORSEO` / `META_AD_LIBRARY` / `EBAY_MARKETPLACE` / `DATAFORSEO_CLICKSTREAM` `commercial_display_active` all false; `product_market_evaluations` fixture residue = 0; scenario-simulation rows = 0; canonical scoring + production gate + monitoring untouched. **$0 provider / $0 Lovable; no new subscriptions / integrations / recurring charges / duplicate enquiries / canonical scoring changes.** Backend only — **frontend surfacing of lifecycle, country demand/competition and research-queue readers is pinned to the 7 Jan 2027 Lovable window** (no FE work performed). Engineering completion is recorded as distinct from commercial evidence availability and customer-facing acceptance.

## 19. BE667 Package E — Product Test Budget & Supplier Risk Intelligence (EXT.03 / EXT.04) + Lean reconciliation (2026-12-20)

### 19.1 §1 Final Lean Strategy reconciliation & defect correction (mig_531)
All eight LEAN units reconciled against the tracker: LEAN.01/04/07 (BE664), LEAN.05/06 (BE665), LEAN.02/03/08 (BE666) — all backend-complete and recorded. Three demonstrated defects were diagnosed and corrected **before** building Package E:
- **DEFECT A — LEAN.03 subscriber-display gate (corrected).** BE666's `fn_market_demand_competition_assessment` gated on `catalogue_source_rights.commercial_display_active` (FALSE for every source), which would have **incorrectly suppressed previously authorised Kalodata / CJ / PricesAPI** (all `display_derived_cleared=TRUE`) and mislabelled them "rights not cleared." Re-aligned to the **canonical** `fn_ecommerce_product_intelligence_core` rights classes (`analyse_cleared` + `display_derived_cleared`): `NOT_AUTHORISED` (Meta/eBay/Reddit — analyse not cleared) / `DISPLAY_PENDING_RIGHTS` (DataForSEO — analyse-cleared, display pending GPD.01) / `DISPLAY_RIGHTS_CLEARED` (Kalodata/CJ/PricesAPI). Verified: Kalodata/CJ/PricesAPI → DISPLAY_RIGHTS_CLEARED, genuinely restricted sources preserved, **no new permission granted** (rights-cleared still requires per-product `customer_source_release` + the Jan-7 activation; net customer exposure unchanged). BE666 selftest C7 realigned; **BE666 suite 15/15 green**.
- **DEFECT B — execution grants (corrected).** The BE666 explicit-`p_tenant` SECURITY DEFINER readers carried `anon` (and `authenticated`) EXECUTE by Supabase default privileges, exposing tenant data via the API role without an `auth.uid()` self-check. Tightened `fn_product_lifecycle_state`, `fn_market_demand_competition_assessment`, `fn_research_next_action`, `fn_research_priority_queue`, `fn_be666_lifecycle_research_selftest` to **`service_role` only** (matching the wrapped `fn_saved_product_evidence_snapshot`); pure cores dropped `anon`. Internal composition unaffected (runs as owner).
- **DEFECT C — migration ledger (corrected).** mig_525/526/530 were deployed via `execute_sql` and absent from `supabase_migrations.schema_migrations`; reconciled by inserting ledger metadata rows (pointing at the authoritative repo files) **without reapplying any DDL**. Ledger now complete 524→534. SECURITY DEFINER ownership (`postgres`), `search_path=''` and grants verified across the new readers.

### 19.2 EXT.03 — Supplier Risk Intelligence (mig_532)
`fn_supplier_risk_intelligence(tenant,product,market)` + PURE core `fn_supplier_risk_classify(suitability,verified_supplier_count)` (`pulse_supplier_risk_intel_v1` / `pulse_supplier_risk_classify_v1`). **Reuses the LEAN.04 `fn_supplier_suitability_assessment` engine** (+ the concrete resolution row) — no parallel supplier system, no recompute. It reorganises the already-produced evidence into **11 risk dimensions** — exact identity/variant, supplier verification, stock availability, delivery feasibility, shipping-cost uncertainty, reliability, handling & fragility, returns & fulfilment, safety & regulatory, IP restriction, single-supplier dependence — each classified **CONFIRMED_RISK / INDICATIVE_RISK / UNKNOWN / NO_RISK_OBSERVED** with an evidence basis. **Missing evidence → UNKNOWN, never confirmed supplier failure/reliability; NO numeric probabilities** (ordinal classes only). Country- and variant-isolated; `service_role` only. Integration: an attractive product with unresolved supplier risk **remains a research candidate**, `auto_promotion=false`, verified acceptance not satisfied while confirmed/unknown risks or no verified supplier exist. (A self-found defect — a null stock `quantity` mis-read as out-of-stock — was diagnosed, fixed and retested.)

### 19.3 EXT.04 — Product Test Budget Planner (mig_533)
`fn_product_test_budget_planner(tenant,product,market,assumptions)` + PURE core `fn_test_budget_model(inputs)` (`pulse_test_budget_planner_v1` / `pulse_test_budget_model_v1`). **Extends the shared Package C economics core via the EXT.08 simulator** (`fn_profitability_simulator` → `fn_profit_scenario_model`) — no parallel economics engine. Computes a hypothetical testing budget: product sample, initial sourcing/inventory, storefront & creative, advertising test budget, expected fulfilment, returns/refund contingency, other opex, **total initial test budget**, **break-even order requirement**, **max affordable CAC** (from the reused model), **estimated orders** (only from supplied CAC/conversion assumptions), and **adverse-scenario exposure**. Three configurable scenarios — **low / standard / expanded** — scale the discretionary budget SIZE (ad budget, sample & sourcing units), never performance. **Does not invent conversion rates, CAC, supplier prices or ad performance** (unspecified inputs stay NULL). Hypothetical is kept separate from verified; **authorises nothing** (no advertising, purchasing, storefront publishing or paid research; founder-only store/ad execution preserved; `writes_verified_evidence=false`, `auto_promotion=false`). `service_role` only.

### 19.4 Acceptance — 15/15 ($0 provider / $0 Lovable)
`fn_be667_supplier_risk_test_budget_selftest()` (`pulse_be667_selftest_v1`) → **all 15 pass, 0 failed** (pure cores with synthetic inputs; integration/isolation/regression against genuine products): C1 risk classification+provenance; C2 unknown→UNKNOWN not failure; C3 missing reliability/delivery UNKNOWN; C4 no numeric probabilities; C5 variant & country isolation; C6 budget calc (total 1112, sample 27, fulfil 250, returns 35); C7 break-even (14 orders, max-CAC 35.08, est 50); C8 adverse (22 orders, worst-case 1112); C9 missing/invalid handling (no fabrication); C10 tenant isolation; C11 rights-gated `service_role` only; C12 no auto expenditure/promotion; C13 regression (BE665 13/13 + BE666 15/15 + supplier suitability); C14 unresolved supplier risk stays a research candidate; C15 zero fixture residue. No table writes — zero production fixture residue by construction.

### 19.5 Closeout
EXT.03 and EXT.04 are **backend-complete**; EXT.08 simulator architecture and the LEAN.04 supplier engine were **reused, not duplicated**. Backend implementation is recorded as distinct from frontend and full customer-facing acceptance — **frontend presentation of supplier-risk and test-budget planning is pinned to the 7 Jan 2027 Lovable window** (no FE work performed). GOLD unchanged **11/22 ACCEPTED** (GPD.02/03/04/05/12/13/14/15/18/20/21). Controls intact: budget lock `enabled=false`; canonical scoring + production gate + commercial acceptance gates + all expenditure controls preserved; `product_market_evaluations` fixture residue = 0; scenario-simulation rows = 0; provider `commercial_display_active` all false. **$0 provider / $0 Lovable; no new subscriptions / integrations / paid research / supplier purchases / advertising expenditure / duplicate enquiries / canonical scoring changes.**

## 20. BE668 Package F — International Expansion Intelligence (EXT.01) + access-control reconciliation (2026-12-20)

### 20.1 §2 access-control reconciliation (mig_535)
Completed the targeted lockdown of the PUBLIC-open LEAN profitability / screening readers flagged earlier. Three **SECURITY DEFINER explicit-tenant** readers that bypass RLS and do not self-check `auth.uid()` were executable by PUBLIC/anon/authenticated — a cross-tenant exposure (an anon/any-authenticated caller could pass another tenant's uuid): `fn_profit_scenarios` (LEAN.05/06), `fn_profitability_simulator` (EXT.08), `fn_progressive_product_screen` (LEAN.01). **Tightened to `service_role` only** (owner `postgres` retains EXECUTE). Legitimate application access is **preserved through the authorized, `auth.uid()`-scoped SECURITY DEFINER wrappers** (`fn_own_market_comparison`, `fn_own_product_country_explorer`, `fn_own_country_evaluation_state`, `fn_ecommerce_product_intelligence`, `get_own_*`) which run as owner and therefore still reach these readers. Verified: **no SECURITY INVOKER (`secdef=false`) function calls these three**, so no owner-privileged path broke; the BE665/BE666/BE667 regression suites all still pass. (`fn_product_profitability_assessment` and `fn_candidate_research_priority` are `secdef=false` — RLS-constrained, cannot leak cross-tenant — and were left unchanged.)

### 20.2 EXT.01 — International Expansion Intelligence (mig_536)
`fn_international_expansion_intelligence(tenant, product, countries?, include_research?, include_economics?)` + PURE core `fn_expansion_market_classify(signals)` (`pulse_international_expansion_v1` / `pulse_expansion_market_classify_v1`). Assesses one selected product across the **18 supported countries** (`AT AU BE CA CH DE ES FR GB HK IE IT MY NL PH PL SG US`, `ecommerce_market_universe.ecommerce_eligible`). **No parallel comparison/scoring/catalogue engine** — it composes the existing engines: `fn_market_comparison` (GPD.21 cross-market backbone, one call), per-market `fn_derive_concrete_product_identity`, `fn_product_lifecycle_state` (LEAN.02), `fn_research_next_action` (LEAN.08, optional), `fn_product_test_budget_planner` (EXT.04 → EXT.08 simulator, optional). Canonical decision/confidence/score/break-even/contribution come straight from `fn_market_comparison`; no scoring change.

Per market it classifies into one of six research-framing states — **EVIDENCE_SUPPORTED_CANDIDATE / PROMISING_RESEARCH_REQUIRED / ESTABLISHED_OR_COMPETITIVE / ECONOMICALLY_UNSUITABLE / INSUFFICIENT_EVIDENCE / PRODUCT_IDENTITY_UNRESOLVED** — with reasons, carrying the canonical decision through. Honesty invariants: each country assessed independently and **evidence is never transferred across countries**; **comparable != exact** (identity resolved per market; unresolved → PRODUCT_IDENTITY_UNRESOLVED); **local currencies preserved** and absolute monetary values are **never compared across currencies** (ranking uses only the currency-neutral canonical score); a **best market is declared only when ≥1 market is an evidence-supported candidate**, else `null` with a reason; an attractive market with incomplete evidence **stays a research candidate**; planning triggers no provider calls / reserves no funds / authorises no expenditure; reader-only; `service_role` only.

### 20.3 Acceptance — 15/15 ($0 provider / $0 Lovable)
`fn_be668_international_expansion_selftest()` (`pulse_be668_selftest_v1`) → **all 15 pass, 0 failed** (pure core with synthetic inputs + integration/isolation/regression against genuine products): C1 all 18 countries addressable (18/18 returned); C2 genuine evaluations across 15 markets; C3 same-product vs comparable identity distinction; C4 different outcomes across countries; C5 no cross-country leakage; C6 honest missing-market handling; C7 no unsupported rankings (best_market null); C8 local currency integrity (GB=GBP, DE=EUR, no cross-currency absolute comparison); C9 supplier delivery/risk isolation (EXT.03 country+variant isolated); C10 rights-gated subscriber evidence (LEAN.03 canonical gate preserved); C11 tenant isolation + secure grants (service_role only); C12 research planning without paid execution; C13 integration with LEAN/EXT engines; C14 canonical scoring/eligibility regression (BE665 13/13 + BE666 15/15 + BE667 15/15); C15 zero fixture residue. No table writes. On genuine test products the concrete identity is ambiguous/unresolved, so EXT.01 honestly returns PRODUCT_IDENTITY_UNRESOLVED and declares no best market — genuine cross-market matches and profitable outcomes were **not manufactured**; the six-way classification logic is validated deterministically by the pure core.

### 20.4 Closeout
EXT.01 is **backend-complete**; the cross-market comparison, identity, LEAN.01–08 and EXT.03/EXT.04 engines were **reused, not duplicated**. Remaining evidence gaps: genuine products currently lack cleanly resolved concrete identities across markets, so evidence-supported expansion candidates will appear only as identity + per-country evidence are acquired (LEAN.08 next-action per market shows the path). Backend completion is recorded as distinct from genuine commercial validation and customer-facing acceptance — **frontend presentation of expansion intelligence is pinned to the 7 Jan 2027 Lovable window** (no FE work performed). GOLD unchanged **11/22 ACCEPTED**. Controls intact: the three profitability/screening readers now `service_role` only; canonical scoring + promotion gates + commercial acceptance + all provider rights/expenditure restrictions preserved; budget lock `enabled=false`; fixture residue = 0. **$0 provider / $0 Lovable; no new subscriptions / integrations / paid research / advertising / duplicate correspondence.** Package F complete; Package G (EXT.06 Seasonal + EXT.07 Portfolio) not started.

## 21. BE669 Package G — Seasonal (EXT.06) & Portfolio (EXT.07) Intelligence + final EXT/LEAN reconciliation (2026-12-20)

### 21.1 EXT.06 — Seasonal Opportunity Intelligence (mig_538)
`fn_product_seasonal_intelligence(tenant, product, market)` + PURE core `fn_seasonality_classify(observations)` (`pulse_product_seasonal_v1` / `pulse_seasonality_classify_v1`). Country-specific seasonal assessment from authorised historical evidence (prediction snapshots) + LEAN.02 lifecycle — **reuses the lifecycle/history engines, no duplicate history/monitoring engine**. Observed classification: **EVIDENCE_SUPPORTED_RECURRING** (same peak month repeats across ≥2 distinct annual cycles) / **INDICATIVE_SEASONAL_RELEVANCE** (an elevation exists but recurrence not established) / **INSUFFICIENT_HISTORICAL_EVIDENCE** (research required). A single short-term increase is never classified recurring. Country-specific retail windows (Black Friday, Christmas, New Year, mid-year, back-to-school; APAC 11.11/12.12/Lunar New Year; US Thanksgiving/July) are provided **only** as a clearly-labelled `CALENDAR_PLANNING_ASSUMPTION` block with sourcing/testing/post-season/inventory-risk guidance — never as observed demand, and never invented. Country-isolated; reader-only; `service_role` only. On genuine data (history spans ~3 days) products honestly return INSUFFICIENT_HISTORICAL_EVIDENCE + research-required + calendar guidance; the recurring logic is validated deterministically by the pure core.

### 21.2 EXT.07 — Product Portfolio Intelligence (mig_539)
`fn_product_portfolio_intelligence(tenant, opportunities?, budget?, include_economics?, include_seasonal?, limit?)` + PURE core `fn_portfolio_opportunity_bucket(signals)` (`pulse_product_portfolio_v1` / `pulse_portfolio_bucket_v1`). **Extends the existing `saved_products` + monitoring infrastructure** (no duplicate saved-products infra, monitoring engine, catalogue or scoring system): composes `fn_market_comparison`, per-market identity, LEAN.02 lifecycle, EXT.03 supplier risk, `saved_product_monitor_events` (existing early-warning alerts), and optional EXT.04 economics / EXT.06 seasonal. Each (product, country) opportunity is placed in one of eight buckets — **READY_FOR_ASSESSMENT / NEEDS_SUPPLIER_RESEARCH / NEEDS_PROFITABILITY_RESEARCH / UNRESOLVED_IDENTITY / MATERIAL_RISKS / DETERIORATING_EVIDENCE / SUITABLE_FOR_MONITORING / INSUFFICIENT_EVIDENCE**. Integrity: duplicate (product,country) pairs de-duplicated so they can't inflate summaries; comparable products never auto-merged as exact; **economics grouped per currency with no cross-currency aggregation without a dated FX input**; mutually-exclusive hypothetical scenarios never summed as commitments; verified / user-entered / simulated economics distinguished; canonical classifications/gates preserved. **Authorises nothing** (no fund allocation, purchase, advertising or paid research). Tenant-scoped; reader-only; `service_role` only.

### 21.3 Acceptance — 16/16 ($0 provider / $0 Lovable)
`fn_be669_seasonal_portfolio_selftest()` (`pulse_be669_selftest_v1`) → **all 16 pass, 0 failed**: C1 seasonal assessment from history; C2 insufficient→honest unknown + research-required; C3 short-term not misclassified recurring (2-cycle peak-11 recurring vs single-year INDICATIVE); C4 country-specific seasonal isolation (US Thanksgiving vs SG 11.11); C5 calendar assumptions separate from observed demand; C6 portfolio reuses saved products; C7 duplicate product/market handling (3→2); C8 portfolio profitability/budget integrity (verified vs hypothetical; budget authorises nothing); C9 cross-currency aggregation protection; C10 supplier risk + evidence-confidence preserved; C11 tenant isolation + `service_role` grants; C12 provider rights/release (canonical LEAN.03 gate); C13 monitoring + research integration (no duplicate job); C14 no automatic expenditure/promotion; C15 existing LEAN/EXT regression (BE668 → transitively BE665 13/13 + BE666 15/15 + BE667 15/15); C16 zero fixture residue. No table writes. Real seasonal demand and commercially-successful portfolios were **not manufactured**.

### 21.4 Final reconciliation — eight EXT and eight LEAN units
| Unit | Capability | Backend | Where |
|---|---|---|---|
| **LEAN.01** | Progressive product screening | COMPLETE | BE664 (mig_522/523) |
| **LEAN.02** | Product lifecycle classification | COMPLETE | BE666 (mig_527) |
| **LEAN.03** | Country demand & competition | COMPLETE | BE666 (mig_528) + BE667 §1 gate fix (mig_531) |
| **LEAN.04** | Supplier suitability | COMPLETE | BE664 (fn_supplier_suitability_assessment) |
| **LEAN.05** | Scenario-based profitability | COMPLETE | BE665 (mig_524) |
| **LEAN.06** | Break-even CAC / ROAS | COMPLETE | BE665 (mig_524) |
| **LEAN.07** | Evidence confidence | COMPLETE | BE664 (carried in canonical evaluation/comparison) |
| **LEAN.08** | Research prioritization | COMPLETE | BE666 (mig_529) |
| **EXT.01** | International expansion | COMPLETE | BE668 (mig_536) |
| **EXT.02** | Product lifecycle intelligence | BACKEND REUSED+EXTENDED | BE666 (LEAN.02 classifier + existing rollup) |
| **EXT.03** | Supplier risk intelligence | COMPLETE | BE667 (mig_532) |
| **EXT.04** | Product test budget planner | COMPLETE | BE667 (mig_533) |
| **EXT.05** | Early-warning / change intelligence | BACKEND ALREADY EXISTS — reused & verified | monitor engine (pre-existing) |
| **EXT.06** | Seasonal opportunity intelligence | COMPLETE | BE669 (mig_538) |
| **EXT.07** | Product portfolio intelligence | COMPLETE | BE669 (mig_539) |
| **EXT.08** | Product profitability simulator | COMPLETE | BE665 (mig_525) |
All eight LEAN and all eight EXT units are **backend-complete or reused-and-verified**. Reused existing capabilities: LEAN.04 supplier engine, EXT.08 simulator, `fn_market_comparison`, `saved_products` + monitor engine, identity resolution, canonical scoring/evaluation. New backend this package: EXT.06 + EXT.07 (+ EXT.01/EXT.03/EXT.04 in E/F). Regression suites live: `fn_be665_*` 13/13, `fn_be666_*` 15/15, `fn_be667_*` 15/15, `fn_be668_*` 15/15, `fn_be669_*` 16/16.

### 21.5 Consolidated frontend implementation inventory (Packages B–G) — pinned to 7 Jan 2027
All of the following are **backend-complete, `service_role`-only readers**; the frontend (Lovable, frozen until 7 Jan 2027) must surface them through authorized `auth.uid()`-scoped wrappers / edge functions. No Lovable work performed.
- **Package B (LEAN.01/04/07):** progressive screening card (6 stages, evidence gaps, next action); supplier suitability panel; evidence-confidence badges. Readers: `fn_progressive_product_screen`*, `fn_supplier_suitability_assessment`.
- **Package C (LEAN.05/06/EXT.08):** profitability scenario panel (contribution / estimated net / net-operating; 4 CAC scenarios), break-even/ROAS/min-viable-price, sensitivity, product profitability simulator. Readers: `fn_profit_scenarios`*, `fn_profitability_simulator`*, `fn_save_profit_scenario`/`fn_list_profit_scenarios`.
- **Package D (LEAN.02/03/08, EXT.02/05):** lifecycle badge, country demand/competition assessment, research-priority queue, early-warning alerts surfacing. Readers: `fn_product_lifecycle_state`*, `fn_market_demand_competition_assessment`*, `fn_research_next_action`*/`fn_research_priority_queue`*, `get_own_saved_product_monitoring`.
- **Package E (EXT.03/04):** supplier-risk card (11 dimensions), product test-budget planner (low/standard/expanded). Readers: `fn_supplier_risk_intelligence`*, `fn_product_test_budget_planner`*.
- **Package F (EXT.01):** international expansion view across the 18 countries. Reader: `fn_international_expansion_intelligence`*.
- **Package G (EXT.06/07):** seasonal opportunity panel (observed classification + calendar planning windows), product portfolio dashboard (8 buckets, per-currency economics, hypothetical allocation). Readers: `fn_product_seasonal_intelligence`*, `fn_product_portfolio_intelligence`*.
- **Previously pinned FE corrections** carry forward unchanged.
`*` = explicit-tenant `service_role`-only reader; the FE calls it through an `auth.uid()`-scoped wrapper (the pattern secured in Packages E/F), never directly.

### 21.6 Closeout — deployment, acceptance, ledger, gaps, dependencies, expenditure
- **Deployment:** mig_538 (EXT.06) + mig_539 (EXT.07) applied via `apply_migration`; mig_540 (selftest) via `check_function_bodies=off`. Migration ledger reconciled — rows present for mig_524→540 (525/526/530/534/537/540 added as metadata, DDL never reapplied; files are authoritative).
- **Acceptance:** BE669 16/16; all prior suites green (regression).
- **Genuine commercial evidence gaps:** stored history is shallow (~days) and concrete product identities are mostly ambiguous/unresolved, so (a) recurring seasonality and (b) evidence-supported expansion/portfolio "ready" states will materialise only as genuine per-country evidence and identity resolution are acquired through the (currently $0-gated) research pipeline. These are evidence gaps, not engineering gaps.
- **External dependencies:** awaiting written licensing responses (European IP Helpdesk, IPOI, GS1 Ireland, Klarna, Affiliate.com); DataForSEO Google-derived + Clickstream subscriber display withheld pending GPD.01 upstream determination; PricesAPI + Lovable activation pinned 7 Jan 2027; eBay/Meta subscriber display pending written approval.
- **Remaining engineering defects:** none outstanding (two self-found defects during E — EXT.03 null-quantity stock mis-read — and the EXT.06 calendar/classification separation were diagnosed, fixed and retested).
- **Controls / expenditure:** GOLD unchanged **11/22 ACCEPTED**; **GPD.06 preserved commercial OPEN**; canonical scoring + commercial acceptance gates + all provider rights/expenditure restrictions preserved; 18-country discovery objective preserved; budget lock `enabled=false`; scenario-sim rows = 0; fixture residue = 0. **$0 provider / $0 Lovable; no new subscriptions / integrations / paid acquisition / advertising / duplicate correspondence.** Backend only; all frontend pinned to the 7 Jan 2027 Lovable window. Package G complete.

## 22. BE670 Package H.01 — Secure Frontend Integration Readiness (2026-12-20)

Non-chargeable backend preparation for the frontend window. No new feature capability; exposes the completed LEAN/EXT readers safely and prepares the frontend contract inventory. No Lovable work performed.

### 22.1 Secure subscriber-facing API wrappers (mig_541) — implemented & verified
The LEAN/EXT readers are explicit-tenant SECURITY DEFINER functions locked to `service_role` only (Packages E/F). Eleven `auth.uid()`-scoped `fn_own_*` wrappers are the sole authenticated path; **raw readers remain un-callable by `anon`/`authenticated`**. Each wrapper derives tenant from `auth.uid()` (never a supplied id → cross-tenant impossible), requires an **active founding member** (`member.account_status='active'`), validates any selected country against the supported universe (`fn_is_supported_market`), enforces product ownership/visibility (`fn_discovery_product_hidden`), preserves each reader's own rights/release controls and expenditure locks (readers are planning-only), is `SECURITY DEFINER` owned by `postgres` (no service-role credential reaches the frontend), and returns a neutral `temporary_failure` on internal error.

| Wrapper | Internal reader | Capability |
|---|---|---|
| `fn_own_progressive_screen(product,country)` | `fn_progressive_product_screen` | LEAN.01 screening |
| `fn_own_product_lifecycle(product,market)` | `fn_product_lifecycle_state` | LEAN.02 lifecycle |
| `fn_own_market_demand_competition(product,market)` | `fn_market_demand_competition_assessment` | LEAN.03 demand/competition |
| `fn_own_research_next_action(product,market)` | `fn_research_next_action` | LEAN.08 research planning |
| `fn_own_profit_scenarios(product,market)` | `fn_profit_scenarios` | LEAN.05/06 profitability |
| `fn_own_profitability_simulator(product,market,overrides)` | `fn_profitability_simulator` | EXT.08 simulator |
| `fn_own_supplier_risk(product,market)` | `fn_supplier_risk_intelligence` | EXT.03 supplier risk |
| `fn_own_test_budget_planner(product,market,assumptions)` | `fn_product_test_budget_planner` | EXT.04 test budget |
| `fn_own_international_expansion(product,countries,…)` | `fn_international_expansion_intelligence` | EXT.01 expansion |
| `fn_own_product_seasonal(product,market)` | `fn_product_seasonal_intelligence` | EXT.06 seasonal |
| `fn_own_product_portfolio(budget,…)` | `fn_product_portfolio_intelligence` | EXT.07 portfolio (own saved products only) |
Existing authorized wrappers reused (not duplicated): `fn_ecommerce_product_intelligence`, `fn_own_market_comparison`, `fn_own_product_country_explorer`, `fn_own_country_evaluation_state`, `get_own_saved_products`, `get_own_saved_product_monitoring`.

### 22.2 Acceptance (mig_542) — 12/12
`fn_be670_secure_wrapper_selftest()` (`pulse_be670_selftest_v1`) simulates `auth.uid()` via `request.jwt.claims` and tests unauthenticated / authenticated-non-member / authorised-member / cross-tenant contexts → **all 12 pass, 0 failed**: unauthenticated rejected; non-member rejected; authorised member served (tenant = `auth.uid()`); country validated (`unsupported_market`); **cross-tenant isolation** (founder sees EVIDENCE_PRESENT, a different member gets `research_required` for the same supplied product+market — no leakage); raw readers locked + wrappers authenticated; no automatic expenditure (test budget + portfolio authorise nothing); wrappers SECURITY DEFINER / owner postgres; portfolio reuses saved products; expansion addresses 18 countries; full LEAN/EXT regression green (BE669→668→667→666→665); expenditure locks preserved + zero fixture residue. Note: the ownership gate (`fn_discovery_product_hidden`) correctly returns `not_found` for hidden products (surfaced during testing and confirmed).

### 22.3 Consolidated frontend implementation inventory (status-classified)
The frontend is a Lovable project (credit-frozen to 7 Jan 2027); this repository holds no frontend source, so "frontend source changes" are prepared here as exact RPC contracts + a per-surface change list, to be applied in Lovable during the authorized window.
- **Backend wrappers implemented and verified:** the 11 `fn_own_*` wrappers above (+ reused existing wrappers), acceptance 12/12. The FE calls these RPCs (never the raw readers), passing `product_id` and `country`; tenant/ownership/rights are enforced server-side.
- **Frontend source changes prepared (contracts, Lovable pending):** surface each wrapper on the existing panels/components — reuse existing navigation, product-intelligence panels, saved-products and market-comparison components; avoid new pages/duplicate interfaces:
  - Product screening presentation → `fn_own_progressive_screen`.
  - Lifecycle + seasonal intelligence → `fn_own_product_lifecycle`, `fn_own_product_seasonal` (seasonal shows observed classification + a clearly-labelled calendar-planning block).
  - Supplier suitability + risk → `fn_own_supplier_risk` (+ existing suitability).
  - Profitability simulator → `fn_own_profitability_simulator` / `fn_own_profit_scenarios`.
  - Product test budget planner → `fn_own_test_budget_planner` (hypothetical; authorises nothing).
  - International expansion → `fn_own_international_expansion`.
  - Product portfolio → `fn_own_product_portfolio`.
  - Research prioritization → `fn_own_research_next_action`.
  - Existing early-warning presentation → `get_own_saved_product_monitoring` (reused).
  - **Market comparison header image correction** → reuse `fn_own_market_comparison`; render the market-agnostic REFERENCE_ONLY product image in the header with the text-fallback already returned (`image_status='TEXT_FALLBACK'`), no cross-market image reuse.
  - **Metric-card responsive layout correction** → presentation-only (CSS/grid) on the existing metric cards; no contract change.
  - **Country-specific provider estimates** → render `provider_estimates`/`source_class` per country from the comparison/demand readers, labelled ESTIMATED and country-isolated; restricted/uncleared sources withheld per the canonical rights gate.
  - **Secure market research and identity status** → surface `research_evidence_state` + identity `concrete_state` from the readers; "research required" where insufficient; never present comparable-product evidence as exact.
- **Lovable implementation pending:** all of the above FE rendering is pinned to the **7 Jan 2027** Lovable credit window (no Lovable work performed now).
- **Browser acceptance pending:** end-to-end subscriber/founder browser testing is pending the FE build (backend wrapper contexts are verified in 22.2).
- **Commercial evidence outstanding:** genuine per-country evidence and concrete product-identity resolution remain thin (evidence gaps, not engineering gaps); evidence-supported candidates/seasonality materialise as the $0-gated research pipeline acquires them.
- **External licensing dependencies:** European IP Helpdesk / IPOI / GS1 Ireland / Klarna / Affiliate.com responses awaited; DataForSEO Google-derived + Clickstream subscriber display withheld pending GPD.01; PricesAPI + Lovable activation pinned 7 Jan 2027; eBay/Meta subscriber display pending written approval.

### 22.4 Closeout
Secure API readiness is **backend-complete and verified**. Controls unchanged: GOLD **11/22 ACCEPTED**; GPD.06 OPEN; canonical scoring + commercial acceptance gates preserved; all provider rights/expenditure restrictions preserved; budget lock `enabled=false`; no PricesAPI activation; no live billing activation; no new subscriptions/integrations/provider enquiries; 0 fixture residue. **$0 provider / $0 Lovable.** The Commercial Validation & Growth Intelligence Engine is **not started** and will not begin before the existing system is commercially validated.

---

## 23. BE / H.03 — PricesAPI full commercial activation + bounded evidence pilot (2026-12-21)

**Authorization.** Founder authorized full utilization of PricesAPI's commercially permitted capabilities, including paid usage. Written commercial permission recorded: **Andrew Yang (andrew@pricesapi.io), 2026-12-21** confirmed the 2026-12-11 approval remains valid for **both PAYG credits and monthly subscriptions**; the $49/month Developer plan (discounted to 31 Dec) is **optional — a subscription is NOT mandatory**. The obsolete mig_491 assumption ("display withheld until the $49 plan activates, pinned 7 Jan") is **removed**. (PricesAPI only — all other providers remain $0; no Lovable credits under this assignment; no live customer billing.)

### 23.1 Reconciliation (no rebuild)
- Existing integration is mature: edge `pricesapi-execute` (actions limits/search/snapshot/history/schedules; auth via server-held secret; reserve→reconcile metering against `provider_call_budget`; emergency-stop + nonce replay protection), `fn_pricesapi_targeted_research_dispatch` (founder-only; free probe mode), `fn_pricesapi_ingest_observations`/`fn_pricesapi_normalize` (persist into `product_market_competitors` + `market_price_observations`), subscriber readers `fn_pricesapi_research_read` + `fn_stage1_commerce_evidence`, and the mig_491 commercial-display gate.
- Rights registry verified: PRICESAPI `analyse_cleared=display_derived_cleared=provider_display_grant=TRUE`; only `commercial_display_active` was gating subscriber display.

### 23.2 Balance (verified) + bounded pilot
- **Balance verified via the FREE probe (0 credits): 2,593 credits** — matches the last founder-visible figure (no drift since 16 Dec).
- Reused the existing dispatch with a fresh bounded, founder-owned AUTOMATION budget row (ceiling 150, bound to the existing vault secret; secret never exposed; deactivated after the pilot).
- **6 billable searches (incl. 1 retest), 36 credits, balance 2,593 → 2,557.** Five genuine founder products across **5 markets** (GB/DE/US/AU/SG), each a genuine PricesAPI gap (no re-research):

| Market | Offers | Distinct sellers | Comparable band | Currency |
|---|---|---|---|---|
| US (RGBIC floor lamp) | 27 | 25 | $59.99 | USD |
| SG (star projector) | 12 | 9 | $12.95–$79.95 | USD (cross-border) / SGD |
| DE (Sternenhimmel Projektor) | 10 | 8 | — (0 comparable; 3 category) | EUR |
| GB (star projector) | 6 | 6 | £15 (Science Museum Shop) | GBP |
| AU (galaxy projector) | 4 | 3 | — (0 comparable; 3 category) | AUD |

All rows **non-fixture, fresh (21 Dec), country-isolated, correct local currency**; real sellers (Argos, Amazon.co.uk, Science Museum Shop, …); branded→category-context vs non-branded→comparable classification correct. Honest limits: comparable-band matches are conservative (branded/category excluded); missing comparables stay UNKNOWN, never implied zero; retailer availability is not treated as sales.

### 23.3 Defect found + fixed (§7)
`fn_pricesapi_ingest_observations` stored the **market code** ("AU"/"DE") in `market_price_observations.currency` when the commercial band was empty (`coalesce(v_comm_cur, upper(v_mkt))`). Internal-only (subscriber reader uses per-row `price_currency`). **Fixed** to fall back to the category-band currency, else NULL; mis-stored rows corrected; **retested** (fresh AU ingest → AUD). Canonical integration selftest **8/8**.

### 23.4 Commercial display + security (§5)
`commercial_display_active=true` set for PRICESAPI under the written permission (mig_543). `fn_pricesapi_display_active()=true`; the US pilot product now exposes **17 distinct PricesAPI sellers** in the product-intelligence surface (was withheld while dormant), with **merchant identities withheld**. Restrictions preserved: derived-only, no raw images/URLs/seller identities, no resale/downloads/redistribution; tenant + country isolation; entitlement gate; fail-closed. Paid subscriptions remain disabled platform-wide → capability authorized-and-ready, **no live subscriber exposure yet**.

### 23.5 GOLD (§4) — evidence contributed, NOT accepted on activation
Genuine PricesAPI evidence now contributes to **GPD.08** (country seller counts), **GPD.10** (observed competitor retailers/offers + local pricing) and **GPD.11** (saturation context); monitoring infrastructure (GPD.18, accepted) reused for dispatch. Per the original acceptance rules, **no gate is marked complete on activation/selftest alone** — all three remain **OPEN** (breadth/coverage/confidence pending). GOLD stays **11/22**.

### 23.6 Expenditure (§6) + purchase requirement
- Consumed **36 of 2,593 credits (1.4%)** — far below the 50% review line (~1,296). No mid-pilot review was triggered.
- PAYG rate observed: **6 credits per 3-product search** (2cr × product-with-offers). At this rate the remaining **2,557 credits ≈ 426 further searches**.
- **No purchase required now.** PAYG vs the $49 Developer plan: with 2,557 credits already on hand and a bounded research cadence, the existing balance is ample; the $49 plan (optional) would only be worth activating if sustained monitoring/breadth pushes monthly consumption toward the plan's included allowance. A concrete purchase amount + expected yield will be presented **only if/when** paid capacity is actually needed. No automatic purchase; no unlimited overage.

### 23.7 Records / controls
mig_543 (applied + reconciled into the ledger); docs §23; Build Evidence rows (21 Dec); GOLD status notes (GPD.08/10/11) updated with ACCEPTED unchanged. Pilot budget deactivated. Preserved: tenant/country isolation, founding-member access, product release controls, fail-closed; no raw-data resale/images/downloads; no Lovable credits; no live billing; PIA/CVG not commenced; GOLD 11/22.

---

## 23B. BE / H.03B — PricesAPI commercial evidence completion (2026-12-21)

Continuation of H.03 (founder: "do not stop at API activation"). PricesAPI only; no Lovable; no live billing; GOLD unchanged **11/22**.

### 23B.1 Pilot discrepancy resolution (§1)
- **US "22 / 25 / 17" reconciled (not a miscount):** 27 raw offers → **25** distinct seller IDENTITIES (`market_price_observations.sample_size`, all incl. marketplace channels/branded) → **22** domain-deduped (legacy `distinct_seller_count`) → **17** ATTRIBUTABLE sellers on the single non-branded comparable product (the subscriber figure; the 2 branded Govee category rows' sellers are correctly excluded). Different funnel stages, each well-defined.
- **Reader consistency + currency-origin fixed (mig_544):** `fn_pricesapi_research_read` previously (a) returned `distinct_sellers = NULL` (it read `market_price_observations` filtered by a `price_source_class` value the ingest never writes) and (b) mixed currencies into one band. Now distinct_sellers/offers are computed from `product_market_competitors` with the SAME attributable-seller key as the product-intelligence surface (US = **17** on both — consistent), and the price band is reported **only in the market local currency** with non-local offers separated as `cross_border_offers` (SG = SGD 12.95 band; 2 USD offers flagged cross-border, no longer mixed).
- **DE/AU comparable matching:** diagnosed — genuine comparable products were classified CATEGORY (0 comparable) because the title-only identity resolver under-matches across language/phrasing variance (e.g. German "Sternenhimmel Projektor" vs the founder title). **Not relaxed** (identity integrity preserved: no false EXACT/CLOSE). Addressed by improving query inputs in the broader run; a safe cross-language matching improvement is noted as a future item, deliberately NOT a loosening of the resolver.
- **GOLD seller-evidence vs withholding:** GPD.08's criterion is country seller **counts**; presenting counts with merchant **identities withheld** satisfies the criterion while respecting source-level restrictions. Confirmed consistent — no restricted merchant info is exposed.

### 23B.2 Broader diverse evidence (§2) — NOT projectors
Five genuine Kalodata-demand founder products across diverse categories (home/garden, appliance, fashion, supplement, apparel), US/GB/DE/SG (AU has no non-projector founder product — honest data limit, not fabricated):

| Market · product | Category | Offers | Distinct sellers | Comparable |
|---|---|---|---|---|
| GB · leopard-print tote | fashion accessory | 71 | **71** | 1 (GBP) + 2 ctx |
| US · Shark PowerPro vacuum | appliance (branded) | 38 | **36** | 0 + 3 ctx |
| US · honeycomb flower grid | home/garden | 8 | 5 | 2 (USD) + 1 ctx |
| DE · protein bar | supplement | 3 | 3 | 0 + 3 ctx |
| SG · embroidery shorts | apparel | 3 | 3 | 0 + 3 ctx (SGD) |

All genuine, fresh, non-fixture, country-isolated, correct local currency. High-distribution items (leopard tote 71, Shark 36) give strong GPD.08 country-seller-count evidence; low-distribution items honestly show thin comparable bands (UNKNOWN, never implied zero).

### 23B.3 Capability verification (§4)
Operational: product discovery/matching ✓, retail price + competition ✓, **availability/snapshot ✓** (1cr), **country comparisons ✓** (existing readers), profitability enrichment ✓ (competitor pricing feeds the profitability panel), **scheduled monitoring ✓** (2 active schedules; schedule management is 0-credit), change detection via the monitoring tick. **Historical pricing**: returned HTTP 400 for an unmonitored product — history accrues from scheduled snapshots, so it is available for monitored products (honest limitation, not a defect).

### 23B.4 Defect fixed (§6): dispatch timeout (mig_545)
Under current provider latency a single search exceeded the dispatch's 25s `net.http` timeout; the edge charged + reconciled but the Postgres ingest rolled back (charged-but-not-ingested). **Raised to 75s**; retested — Shark + Leopard then dispatched + ingested cleanly. Also protects the scheduled-monitoring dispatch path.

### 23B.5 Expenditure (§5) + records (§6)
- **103 of 2,593 credits consumed today (4.0%)** — balance **2,490**; far below the 50% review line (1,296), so no mandatory review triggered. Of the 103, ~38 were non-productive (26 charged-but-not-ingested timeout waste, since fixed by mig_545; 12 curl/re-run duplication of the two large products) — reported transparently; the fix prevents recurrence.
- **No purchase required.** PAYG ample (~2,490 credits ≈ hundreds more searches). The $49 Developer plan stays optional; a concrete purchase amount + expected yield will be presented only if sustained monitoring/breadth warrants it.
- Records: mig_544 + mig_545 (applied + reconciled); docs §23B; Build Evidence rows; GOLD notes (GPD.08/10/11) extended, **ACCEPTED unchanged** — gates remain OPEN (coverage/confidence pending; not accepted on activation/selftest). Both bounded budgets deactivated. GOLD **11/22**.

### 23B.6 Next build recorded (not dispatched)
**Option C — public landing-page redesign (founder-approved)** is recorded as the **next build after the H.02 consolidated frontend and H.03/H.03B assignments and their outstanding acceptance tests**. Not dispatched; no Lovable credits consumed. (The current production landing + source/design extraction from the H.02 side-task is available as the design baseline.)

---

## 23C. BE / H.03C — PricesAPI commercial evidence campaign (2026-12-21)

Larger evidence campaign (founder-authorized to the 50% / 1,296-credit review line, no intermediate approval). PricesAPI only; no Lovable; no live billing; **GOLD unchanged 11/22**.

### 23C.1 Original-criteria reconciliation (§1) + rights/source-link (§5)
Per `docs/GPD-PROVIDER-RIGHTS-GAP-MATRIX.md`, GPD.08/10/11 **engineering is complete** (aggregate presentation enforced: distinct seller counts, offer counts, local price ranges, saturation classifications, identities withheld). Closure needs (a) **display rights** and (b) **breadth**. The restricted outputs (derived aggregate seller/offer/price stats) are blocked for eBay/DataForSEO (rights-pending) but are **exactly what PricesAPI's written commercial permission authorizes** — so PricesAPI-derived aggregates satisfy the criteria **without** exposing retailer identities or source links (which stay withheld by design). No criterion was weakened. **Source-link requirement:** the acceptance target is observed-retailer **counts/offers/prices**, not customer-visible retailer links; withholding links/identities is compliant.

### 23C.2 Monitoring verification (§7) — honest correction
There are **0 PricesAPI provider schedules** (slots_used 0). The "two schedules" are actually **4 local monitor-trial assignments** (cool-mist humidifier US+GB, red-light mask US, digital frame US). The trial **ran 26 ticks** (11→16 Dec), accumulated history, then **stopped `budget_exhausted`**; scope is **category-level (NOT exact-product)**, ≤1 search/assignment/day, ≤168 cr. Mechanism proven; now dormant (needs a fresh budget to resume). **No duplicate schedules created.**

### 23C.3 Anti-waste robustness (§6) — mig_546 + edge v18
Timeout-raise alone is insufficient, so added a **durable response cache** (`pricesapi_response_cache`): the edge reads it before a billable call and writes every paid result after. **Verified live:** first call cost 6; identical re-dispatch returned `cache_hit=true, cost_credits=0`. This gives idempotency (fresh same-research = free), durable persistence (paid result survives a dropped response), and safe retry/recovery (a timed-out charged call is recoverable without a second charge).

### 23C.4 Diverse emerging-dropshipping campaign (§2-4)
Genuine emerging products (humidifier, digital photo frame, red-light therapy mask — NOT projectors/saturated/branded-for-volume) across **8 markets**; **18 fresh product×market pairs** today. Distinct observed sellers (category/comparable level): red-light mask **GB 44 / US 35 / CA 42** (local prices £39.99 / $139 / CAD 139.99); humidifier **DE 28 / BE 21**; digital frame **IT 18**; etc. **Exact / close-comparable / category are distinguished**; category seller counts are **never** presented as exact-product saturation (saturation stays UNKNOWN). Identities withheld.

### 23C.5 Engine integration (§8)
Evidence flows into the product-intelligence/opportunity engine: `fn_stage1_commerce_evidence` for the red-light mask US now returns **3 qualifying attributable** PricesAPI sellers (not the raw 35 — category/unidentified correctly excluded). Missing supplier costs / demand / comparable prices remain **UNKNOWN** (no fabrication).

### 23C.6 Expenditure (authorization) + acceptance decision
- **151 of 2,593 credits consumed today (5.8%)** — balance **2,442**; cumulative far below the 1,296 (50%) review line. **No purchase required**; the $49 Developer plan stays optional. Bounded budgets deactivated.
- **Acceptance decision (honest, per original criteria):** GPD.08 (seller counts) and GPD.10 (competitor retailers/offers + local pricing) now have **materially strong PricesAPI-derived aggregate breadth** across 8 markets / 18 pairs with rights + identities withheld — **recommended for founder acceptance review**. GPD.11 (country-specific **saturation**) remains **genuinely incomplete**: exact-product saturation cannot be established from category/comparable seller counts (req #4), so saturation stays honest UNKNOWN. **No gate flag flipped** — GOLD acceptance is a founder decision; all three remain **ACCEPTED=FALSE**. GOLD **11/22**.

### 23C.7 Records
mig_544/545/546 (applied + reconciled); edge pricesapi-execute **v18** (cache); docs §23C; GOLD status notes + Build Evidence updated (ACCEPTED unchanged). No duplicate schedules; no Lovable/other-provider/live-billing spend. Option C landing redesign remains pinned as the next build.

---

## 23D. BE / H.03D — Final PricesAPI commercial acceptance determination (2026-12-21)

Decisive acceptance pass. PricesAPI only; no Lovable; no live billing; **GOLD unchanged 11/22**. Credits today **169 / 2,593 (6.5%)** — balance ~2,424, far below the 1,296 (50%) line.

### 23D.1 GPD.08/10 acceptance — determination: NOT YET ACCEPTABLE (requirements genuinely unmet)
Against the **original** requirements (authoritative `docs/PRICESAPI-PA-I-INTEGRATION-ACCEPTANCE.md`), GPD.08/10 require, beyond the mechanism (done) and rights (now cleared via the PricesAPI written permission): a **30-day temporal census**, **FE rendering of the exact/comparable/category distinctions**, and **EXACT-product** evidence. Three remain genuinely unmet — accepting without them would weaken coverage/identity requirements, which the directive forbids:
1. **30-day temporal census** — current evidence is a single snapshot ("not a 30-day temporal census"); the monitoring trial stopped `budget_exhausted` on 16 Dec. **External dependency: elapsed monitoring time.** (Resolved-to-start below.)
2. **FE rendering** — the subscriber frontend that renders the seller-count / competitor-offer / exact-vs-comparable-vs-category distinctions is **not built** (H.02 consolidated frontend, pending; no Lovable spend here). **External dependency: FE build.**
3. **EXACT-product distinction** — empirically, PricesAPI has produced **0 EXACT_PRODUCT matches ever** (today 15 CLOSE_COMPARABLE, 39 CATEGORY, 0 EXACT): no GTIN → CLOSE_COMPARABLE only. **Provider limitation.**
**Decision: GPD.08 and GPD.10 are NOT flipped; GOLD stays 11/22.** No requirement weakened.

### 23D.2 GPD.11 saturation — PricesAPI insufficient for exact-product; precise gap + complement
Country-specific **saturation** requires **exact-product** seller competition, which PricesAPI cannot resolve (0 EXACT; comparable-only). Distinctions preserved: exact (0) / close-comparable (15) / category (39) / unidentified / insufficient-coverage. Low seller counts are **never** read as low saturation (saturation stays UNKNOWN). **Precise remaining gap:** an exact-product identity binding (GTIN/authoritative ID) for marketplace offers. **Most suitable complementary authorized source:** a marketplace provider that carries exact identifiers **and** has derived-aggregate display rights — i.e. **eBay Browse API** or **DataForSEO Amazon** — both of which are **rights-pending** (derived-statistics approval). Kalodata/CJ supply exact *demand/supplier* identity but not marketplace saturation. **GPD.11 stays OPEN** (external rights/source dependency).

### 23D.3 Monitoring (§3) — resolved + verified
History **verified**: the trial ran **26 ticks** (11→16 Dec), **22 observed + 4 failed**, **11 change-state rows** (`saved_product_monitor_state`), **4 alert events** (`saved_product_monitor_events`) — real historical observations, meaningful changes, dedup, and alert delivery all proven. **Root cause of the stall found:** the intended daily tick was **never scheduled in pg_cron** (only the saved-products sweep was). **Fixed (mig_547):** scheduled `pricesapi-monitor-trial-tick` at 03:07 UTC (reusing the **4 existing** assignments — no duplicate), reactivated the trial under a fresh bounded AUTOMATION budget (120 cr / 4-day) so the GPD.08 census begins accumulating. Full 30-day census = elapsed time.

### 23D.4 Anti-waste (§4) — additional verifications
- **Scheduled monitoring never reuses stale cache:** edge v19 skips the cache READ on `no_cache=true`; the tick now sets it. **Verified** — a `no_cache` call on an already-cached query did a fresh charged call (cost 6); the same query without it returned `cache_hit` cost 0.
- **Cache freshness:** bounded to a <24h window (stale entries never served).
- **Tenant isolation:** the cache stores only the PROVIDER's public-market result keyed by `action|market|params` (no tenant id); per-tenant ingestion is separate — no tenant data in the cache, isolation preserved.
- **Failed persistence:** the cache write is best-effort and never blocks the response (verified when the table pre-dated the PostgREST schema reload — the call still charged + ingested).
- **Concurrency:** two *truly simultaneous* identical requests **both charged** (neither saw the other's write yet). The cache prevents *sequential* duplicates, not a sub-second concurrent race; the system's dispatch and monitoring paths are **sequential**, so this is low-risk — a per-cache-key advisory lock is noted as optional future hardening.
- **Interrupt after charge, before cache write:** a sub-second residual window; a crash there would let a later retry re-charge. Documented residual (not observed).

### 23D.5 Escalations (genuine external dependencies) + records
- **Escalated for GPD.08/10/11 closure:** (a) elapsed monitoring time for the 30-day census (now accumulating); (b) the H.02 subscriber frontend build (no Lovable under this assignment); (c) a rights-cleared exact-product marketplace source (eBay/DataForSEO derived-statistics approval) for exact-product saturation.
- Records: mig_546/547 (applied + reconciled); edge **v19**; docs §23D; GOLD notes + Build Evidence updated (ACCEPTED unchanged, 11/22). Eval/test budgets deactivated; monitoring budget bounded. Option C landing redesign remains pinned.

---

## 23E. BE / H.03 — Engineering closeout + external-dependency handoff (2026-12-21)

PricesAPI retained as a **permanent complementary** intelligence source (comparable/category breadth). **No further broad PricesAPI exact-product campaigns.** PricesAPI only; no Lovable; no other provider; no live billing; **GOLD unchanged 11/22**.

### 23E.1 Concurrent duplicate-charge race — RESOLVED (atomic single-flight)
The H.03D residual (§23D.4: two *truly simultaneous* identical requests both charged) is now **closed with atomic request reservation**, not left as optional hardening.
- **mig_548** adds `pricesapi_request_reservation` (ephemeral; provider public data only, no tenant id) + `fn_pricesapi_request_claim/poll/complete`. The first concurrent request atomically **claims** the request fingerprint (`INSERT … ON CONFLICT DO UPDATE` with a guarded `WHERE` — only one holder at a time) and becomes **leader**; a concurrent identical request becomes **follower**, waits, and returns the leader's result at **cost 0**. A crashed/hung leader's claim becomes **stealable after its TTL** (90s), so the path never deadlocks; a stale leader cannot clobber (leader-token guard). Edge **v20** wires this between the nonce check and the budget reservation; it **fails open** to the charged path if the reservation RPC is unavailable (correctness over coalescing).
- **LIVE PROOF (throwaway budget, deleted after):** two truly-simultaneous identical requests (`no_cache=true`) produced **exactly one** provider call (one reconcile ledger row, http 200) and **one** `coalesced_single_flight` ledger row (cost 0, no call, no reserve). Before v20 the same burst charged twice. Sequential cache hits (mig_546) remain the first line; single-flight closes the concurrent window.
- Holds for `no_cache` monitoring too: it never *reads* the stale cache, but two monitoring ticks for the same product racing at the same instant still collapse to one charge.

### 23E.2 Monitoring runway — verified + bounded 30-day census (mig_549)
- **Budget↔secret verified:** the AUTOMATION budget `d85f4dcb` (approval_key) matches the vault secret `pricesapi_automation_secret` (sha256) — automation can authenticate.
- **Scheduled execution verified:** `cron.job` holds jobid 9 `fn_pricesapi_monitor_trial_tick()` (active) + jobid 3 saved-products sweep.
- **Freshness verified:** tick passes `no_cache=true`; never reuses a cached snapshot as a fresh observation.
- **Bounded 30-day census (mig_549):** a full *daily* 4-assignment tick costs ~24cr/day (~720cr/30d) — more than necessary. Rescheduled to **every 3 days** (`7 3 */3 * *`), spanning the full 30-day window at ~11 readings for **~264cr**. Bounded in every dimension: per_day_cap=1, trial `max_searches`=70, AUTOMATION ceiling **264cr**, budget + trial expiry **2027-01-24**, emergency_stop. **Reuses the 4 existing assignments (no duplicate monitoring).** When the bound is reached the census pauses safely (`budget_exhausted`) — never uncontrolled.
- GPD.08/10/11 remain **OPEN** until their original criteria are satisfied (temporal census is now accumulating but not complete).

### 23E.3 Existing-source reconciliation — capability resolution matrix
Reviewed existing integrations + the authoritative `catalogue_source_rights` registry. **No rebuilds, no repeated permission enquiries, no rights-restricted activation.** Which existing source resolves each capability:

| Capability | Best existing source(s) | Integration state | Commercial-display rights |
|---|---|---|---|
| **Exact-product identity** (GTIN/ASIN/EPID) | DataForSEO Amazon Merchant (ASIN); eBay Browse (item/EPID) | DFS adapter exists (`dataforseo-execute`); eBay = rights/compliance plumbing only, **no live adapter** | **OUTSTANDING** — DFS_AMAZON_MERCHANT grant=FALSE/disp_derived=FALSE; EBAY_BROWSE_API all FALSE (BE662/mig_520 reverted) |
| **Identity-bound seller observations** | DataForSEO Amazon Merchant (sellers/asin); eBay Browse | as above | **OUTSTANDING** (same) |
| **Comparable pricing** | **PricesAPI** | live, **commercial_display_active=TRUE** | **CLEARED** ✅ |
| **Exact-product pricing** | DFS Amazon Merchant; eBay Browse | as above | **OUTSTANDING** |
| **Country-specific saturation** | DFS Amazon Labs (`product_competitors`, 16 mkts incl SG) for exact; **PricesAPI** for comparable/category breadth | DFS adapter exists; PricesAPI live | DFS **OUTSTANDING**; PricesAPI comparable-only |
| **Verified supplier economics** | **CJdropshipping** (`cj-execute`: supplier/variant/price); AliExpress (`aliexpress-ds`) | both live; adapters exist | CJ disp_derived=TRUE/grant=TRUE, **commercial_display_active=FALSE**; AliExpress approved-under-dropshipping, **fail-closed (all FALSE)** |
| **Demand/trend (emerging products)** | **Kalodata** (TikTok-Shop) | live (`kalodata-*`) | disp_derived=TRUE/grant=TRUE, **commercial_display_active=FALSE** |

**GS1** is **not an integrated source** (no registry row, no adapter); GTIN appears only as a product-identity *field* to be populated by a source that carries it.

### 23E.4 Smallest necessary complementary implementation + external-dependency register
Every source that resolves **exact-product identity / identity-bound sellers / exact pricing / exact saturation** has **commercial-display permissions OUTSTANDING**. Per the directive, the dependency is **recorded** and work **proceeds** — no new adapter is built and no rights flag is flipped. The smallest complementary implementation, prepared and gated, is:
- **Activation is a rights-registry flip + reuse of the existing `dataforseo-execute` adapter architecture** for DFS Amazon (Merchant for ASIN sellers/pricing; Labs `product_competitors` for saturation), once derived-aggregate display rights are granted. eBay Browse would additionally need a thin adapter (a build, not undertaken here).
- **Exact-product identity binding** (the precise GPD.11 gap): bind marketplace offers to an authoritative identifier (ASIN/EPID/GTIN) via the above source; PricesAPI cannot supply it.

**External-dependency register (genuine, blocking GPD.08/10/11 closure):**
1. **Commercial-display rights** for an identity-bound marketplace source — **DataForSEO Amazon** (Merchant + Labs; derived-statistics approval) or **eBay Browse API** (API License derived-display). Founder/legal decision.
2. **Elapsed monitoring time** for the 30-day temporal census — now accumulating under the bounded runway (§23E.2).
3. **H.02 subscriber frontend build** to render the exact/close-comparable/category distinctions — pending credit confirmation + ceiling approval (no Lovable spend here).
4. (Supplier economics) **CJ / AliExpress** commercial-display activation if their derived supplier economics are to be shown to subscribers — CJ is a flag flip (disp_derived already cleared); AliExpress remains fail-closed.

### 23E.5 Next development sequence (recorded; not dispatched)
1. **H.02 consolidated frontend** — including the exact-product / close-comparable / category evidence distinctions — subject to founder dispatch + credit authorization.
2. **Option C public landing-page redesign** — remains **pinned** as the next build after current engineering + achievable acceptance, subject to founder dispatch + credit authorization. **Not delayed** by the census elapsed-time or outstanding external provider replies.

### 23E.6 Records
mig_548/549 (applied + reconciled); edge **pricesapi-execute v20** (single-flight); docs §23E; GOLD notes + Build Evidence updated (ACCEPTED unchanged, **11/22**). No PricesAPI purchase, no unrelated-provider expenditure, no live billing. Census budget bounded (264cr / expiry 2027-01-24). Throwaway concurrency-test budget deleted.
