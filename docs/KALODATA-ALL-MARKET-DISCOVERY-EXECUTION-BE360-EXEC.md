# BE360-EXEC — Kalodata all-market Product Discovery execution

**Executed:** 2026-11-30 · **Authority:** founder written authorization 2026-11-30 — bounded Product Discovery test across all supported+enabled Kalodata markets, hard cap **0.7 Kalodata credits** (0.1/page × 7 markets), one discovery call per market, no per-call approval required. **This is execution of the existing BE360 plan, not a new build.** No components rebuilt; no subscriptions/credit purchases; budget protection, Product Asset Lock, licensing flags and the social-attention≠demand distinction all preserved.

---

## Outcome — genuine products acquired
**70 new real TikTok-Shop products across 7 previously-uncovered markets (10 per market). Zero failures. 0.7 credit consumed (exactly at cap).**

| Market | Call | Edge HTTP | Lane status | Raw→Promoted | New native products |
|---|---|---|---|---|---|
| GB | req 271, page 1 | 200 | SUCCESS_WITH_CANDIDATES | 10→10 | 10 |
| IT | req 272, page 1 | 200 | SUCCESS_WITH_CANDIDATES | 10→10 | 10 |
| FR | req 273, page 1 | 200 | SUCCESS_WITH_CANDIDATES | 10→10 | 10 |
| ES | req 274, page 1 | 200 | SUCCESS_WITH_CANDIDATES | 10→10 | 10 |
| MY | req 275, page 1 | 200 | SUCCESS_WITH_CANDIDATES | 10→10 | 10 |
| PH | req 276, page 1 | 200 | SUCCESS_WITH_CANDIDATES | 10→10 | 10 |
| SG | req 277, page 1 | 200 | SUCCESS_WITH_CANDIDATES | 10→10 | 10 |

Kalodata-native product coverage went from **2 markets (DE 23, US 10)** to **9 markets**. DE/US reused unchanged (no re-spend). IE kept excluded (Kalodata-unsupported).

## Execution path (reused production infrastructure; nothing rebuilt)
1. Pre-flight (read-only): confirmed all 7 markets `supported+enabled`; 0 active KALODATA budgets; emergency_stop false; cursors ES/FR/IT/MY/PH/SG at page 2 (from the 2026-11-18 pre-auth-fix run that persisted zero), GB none.
2. Opened one `provider_call_budget` per market via `fn_provider_budget_open('KALODATA', founder, <market>, max_calls=1, ttl=20m)` — the atomic `max_calls=1` is the overrun guard (hard ≤0.1/market, ≤0.7 total).
3. Dispatched `fn_kalodata_run_discovery(founder, <market>, 10, <anon_key>, page)` — GB validated first end-to-end, then the six fanned out. **Page 1 used for all** (the six markets' cursors sat at page 2 only because the 2026-11-18 pre-fix run advanced them while persisting nothing, so page 1 is the genuine first unbought page — one authorized call each, not a blind retry).
4. The production `kalodata-discovery` edge (server-side, via pg_net) called Kalodata Product Rank and persisted through the existing commerce adapter / `ingest_commerce_product`.

## Spending
- **Budget gate:** `fn_provider_budget_try_consume` consumed exactly 1 call/market (all 7 budgets `max_calls=1, consumed=1`). Hard cap respected; no overrun possible.
- **Credits consumed:** 7 × 0.1 = **0.7 Kalodata credit — exactly the authorized cap.** No further markets dispatched.
- **Half-budget checkpoint (visibility):** consumption crossed 0.35 at the 4th market (ES); per the authorization this is visibility-only, so execution continued within the cap to 0.7. No fresh authorization required (cap not exceeded).
- External balance: the Kalodata wallet balance has no server-side DB reader and the balance edge is unreachable from this container, so it was not independently read; all 7 calls returned HTTP 200 SUCCESS_WITH_CANDIDATES, confirming the account had sufficient credit (Kalodata would reject, not fabricate, on insufficient credit).

## Verification (Step 6)
- **Native Kalodata product IDs:** all 70 carry `extended.kalodata_product_id`; `identity_basis=platform_id`; `provider_product_native=KALODATA`. 10 distinct IDs per market; **no duplicate ID within a market and none shared across markets** (dedup by product identity holds).
- **Source countries:** every product's `extended.market` equals its discovery market (market isolation; the reader is `tenant_market_scoped` — `fn_product_explorer('GB')` returned only GB).
- **Timestamps:** all `first_observed_at`/`created_at` = 2026-11-30 (fresh; reader `freshness.is_stale=false`).
- **Tenant isolation:** all 70 under the founder tenant; cross-tenant leak = 0; other-tenant visibility of these IDs = 0.
- **Product Discovery reader visibility:** `fn_product_explorer('GB')` (contract `pulse_product_explorer_v5`) returns `total:10`, all GB, source KALODATA, growth VERIFIED (Kalodata revenue-growth, provider-reported, `revenue_estimated=true`).
- **Image rights / PAL:** images are `rights_state=PROVIDER_DISCOVERY_REFERENCE`, `reference_only=true`, `commercial_cleared=false`, direct-URL reference (no download/rehost) — Product Asset Lock preserved.
- **Social attention ≠ demand:** no Product Detail was bought, so `fn_gpd07_social_attention_display` returns `UNAVAILABLE_NO_EVIDENCE` for the new products; the reader shows competitor/seller/advertiser coverage `UNKNOWN` and `ad_saturation "not demand alone"`; growth is labelled provider-reported revenue growth, not verified demand. Products are `TENANT_PRIVATE` candidates (not customer-released).
- **Persisted evidence note:** records include `kalodata_seller_id`/`kalodata_seller_name` (existing Kalodata ingestion contract — public TikTok-Shop shop attribution; Kalodata analyse/display-derived rights cleared; tenant-private, not customer-released). This is the provider's shop attribution, not eBay-style member PII.

## Native product IDs per country
- **GB:** 1729917154493962623, 1729946045661813236, 1729966640031504884, 1729970030735694324, 1729975067862211296, 1729975873476336062, 1729985864688376308, 1729989902950046097, 1729999079055268539, 1730003871304751467
- **IT:** 1729955968384539407, 1729975831506229758, 1729986697874545069, 1729994357049104962, 1729999850475920027, 1730003597817781164, 1730004367052347852, 1730008188391495722, 1730011891419420714, 1730013039480314005
- **FR:** 1729945605926000695, 1729949832853559665, 1729956517015951552, 1729963023884785961, 1729966808434579975, 1729970290871999122, 1729970344922159473, 1729986252098738220, 1729992051876010894, 1730007058299197809
- **ES:** 1729630957274503831, 1729883201667897647, 1729953546606582769, 1729956963167148269, 1729958903902148845, 1729977667279886625, 1729979781773367365, 1729982838763591682, 1729988967949638492, 1729998326671644906
- **MY:** 1738263427656418336, 1738353223622690349, 1738353374374889005, 1738406498616837637, 1738443660511511965, 1738484465563109045, 1738495016880473434, 1738585746752570563, 1738660381227190136, 1738773793441416916
- **PH:** 1738003895030809758, 1738026005652015061, 1738326373598332228, 1738368342857844380, 1738368500027655836, 1738473909244364389, 1738564738873853011, 1738624631985047422, 1738667563550147659, 1738702084868768909
- **SG:** 1738220177852499955, 1738225844580942939, 1738638491735131468, 1738640111059961546, 1738658327245260613, 1738662061472908647, 1738700475832305560, 1738752056461526337, 1738809329067656499, 1738809347860170035

## Failures
None. All 7 markets returned 10 genuine products. No zero-yield market; no blind retry; no market reported successful without genuine products.

## GOLD / acceptance
No GOLD acceptance gate is flipped by discovery acquisition. GPD.07 remains **OPEN / NOT ACCEPTED** (social attention ≠ demand; no Product Detail bought for the new products; search leg still GPD.06/GPD.01-blocked). The genuinely new evidence is **Kalodata-native discovery coverage across 9 markets (DE, US + GB/IT/FR/ES/MY/PH/SG)** vs 2 before. **GOLD 11/22 unchanged.** Recorded: GOLD row 8 evidence + Build Evidence row (BE360-EXEC). No new BE number (execution of BE360, per the directive).
