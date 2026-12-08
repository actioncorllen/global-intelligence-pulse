# BE389 — Italy run verified genuine + 50% trial checkpoint (pause before Singapore)

**Executed:** 2026-12-08 · The founder ran Refresh Discovery (IT) in production. Verified from production records only — **no new provider call, $0.** This reaches the **50% checkpoint of the authorized trial call limit** (3 of ≤6 real Kalodata calls). BE389 stays OPEN; **paused before Singapore, awaiting authorization to continue.**

## 10-point verification of the IT run

| # | Item | Result |
|---|---|---|
| 1 | Request ID / timestamps / country | `09759852-effd-4cb7-abe4-51f4283bfcfe` · created 2026-12-08 **16:34:32Z** · dispatched 16:34:32 · completed 16:34:34 · market **IT** · DISCOVERY_REFRESH |
| 2 | Lifecycle status | **SETTLED** (RESERVED → EXECUTING → SETTLED), `provider_outcome=SUCCESS`, `completed_at` set |
| 3 | Genuine Kalodata API call? | **YES — exactly 1** real `tiktok/product/rank` call (page 2; 10 items returned). Not cached. |
| 4 | Products retrieved / new / deduplicated | retrieved **10**; **persisted-new = 9**, **genuine duplicate = 1** (one pre-existing IT product from the 30-Nov BE360 run, re-observed). ⚠️ **Counter discrepancy:** the request row recorded `new_products=8, duplicates=2`; the authoritative persisted rows show **9 new + 1 duplicate**. Benign off-by-one in the ingest settle tally — see note below. |
| 5 | Founder discovery-credit balance before/after | **3 → 2** (ledger: RESERVE −1 for `09759852`, SETTLE 0 "success new=8"). |
| 6 | IT provider-budget consumption | `consumed_calls=2 / max_calls=2` → exhausted. Same verified double-consume (2 budget units for 1 real call). |
| 7 | Persistence + Product Explorer visibility | **9/9 new IT products persisted under the founder tenant and Explorer-visible** (each carries exactly one `COMMERCE_PRODUCT_NATIVE` signal that `fn_product_explorer` requires). |
| 8 | Country isolation | **Verified.** Founder-tenant products partitioned by market: **GB=8, US=10, IT=9** (today's runs). No cross-market bleed; IT products carry market=IT, currency=EUR. 19 distinct IT identities all-time (10 historical + 9 new), **no identity collision / double-insert**. |
| 9 | Product identities + usefulness (honest) | 9 genuine IT TikTok-Shop candidates: Legami stationery accessories (€501.58); P.Louise advent calendar (€347.55); Jacquemus Le Grand Bambino bag (€300.30); CIRCLIO cordless vacuum (€89.78); Lady Christmas Box (€77.77); Women's Vintage Plaid Shirt (€30.78); heated wireless USB meal container 7200mAh (€26.59); 3D popcorn puffy-paint pens DIY set (€13.83); Labello Kiss collection (€2.84). **Mostly branded** (Legami, P.Louise, Jacquemus, Labello) or aggregate/gift-box (Lady Christmas Box) → limited sourcing value under the generic-only gate. **Generic-sourceable:** 3D puffy-paint pens, heated USB meal container, vintage plaid shirt, arguably the cordless vacuum. All are research candidates, not qualified winners. |
| 10 | Errors / discrepancies | No execution errors; settlement complete. One benign accounting discrepancy (item 4 counter) + the known double-consume + the `provider_call_ledger` coverage gap — all recorded under Unit 3.10; none affects cost, real-call count, or data integrity. |

### New/duplicate counter discrepancy (item 4) — recorded, not fixed

The IT run persisted **9 new** products (all Explorer-visible) and re-observed **1** pre-existing, but the request row's summary tally says **8 new / 2 duplicates**. The ingest settle step (`fn_kalodata_ingest_candidates` / refresh-complete path) mis-classified **one genuinely-new product as a duplicate in the counter while still persisting it correctly as new.** Impact: **none on cost (1 credit either way), real-call count (1), or data (all 9 new products are present and visible)** — it is a summary-accuracy nuance, and it errs in the customer-favourable direction (more products present than the modal reported). Recorded under Unit 3.10 alongside the double-consume + ledger-coverage notes as a deferred smallest-safe candidate. **No code change made** (per no-new-build instruction). GB (8/0) and US (10/0) tallies matched exactly, so this is IT-specific to this page's dedup.

## Cumulative reconciliation — UK + US + Italy

| Market | Request | Real Kalodata calls | Retrieved | Persisted-new (Explorer-visible) | Genuine duplicates | Discovery credit |
|---|---|---|---|---|---|---|
| GB | `3a2f59f3` SETTLED | 1 | 10 | 8 | 2 | −1 |
| US | `201ed730` SETTLED | 1 | 10 | 10 | 0 | −1 |
| IT | `09759852` SETTLED | 1 | 10 | 9 (counter said 8) | 1 | −1 |
| **Total** | 3 SETTLED | **3** | **30** | **27** | **3** | **−3** |

- **CORRECTION (founder-confirmed):** an earlier draft of this table understated GB duplicates as 0. GB's verified result is **8 new + 2 duplicates** (two pre-existing GB products from the 30-Nov BE360 run, re-observed). Corrected cumulative = **30 retrieved, 27 new, 3 duplicates** (UK 8+2, US 10+0, IT 9+1).
- **27 genuine new products** across GB/US/IT, all Explorer-visible, all country-isolated.
- Country partition verified: GB 8 · US 10 · IT 9.

## 50% CHECKPOINT (the two measures kept distinct)

**(A) 50% of the authorized trial CALL LIMIT — reached now.** Authorized ≤6 **real** Kalodata calls; **3 real calls done = exactly 50%.** (Provider-budget *units* consumed = 6 due to the double-consume, but the authoritative real-call count is 3 — 1 page each.)

**(B) 50% of the available Kalodata provider CREDIT BALANCE — not reached, and not computable by this session.** The trial's provider-credit consumption is **~0.3 credit estimated** (3 pages × ~0.1 credit/page, documented convention); **confirmed** consumption from authoritative DB records = 3 real page-calls. The **exact remaining Kalodata provider balance is server-owned and NOT obtainable by this automation session** — the free balance reader (`kalodata-credit-balance`) is service_role/nonce-gated and rejects this session; I did **not** make a chargeable call to obtain it. The ≤0.6-credit authorized cap (not the full prepaid balance) is the binding limit, and ~0.3 of it is used. The trial is a tiny fraction of the provider balance — **(A) and (B) are not the same denominator**: (A) = 3 of 6 authorized calls; (B) = ~0.3 of the full prepaid balance (unknown, but far more than 0.6).

### Spend + allowance ledger at the checkpoint

| Measure | Value |
|---|---|
| Real Kalodata API calls | **3 of ≤6 authorized** (3 remaining) |
| Estimated Kalodata credit consumed | **~0.3 credit** (3 × ~0.1) |
| Confirmed credit consumed (authoritative) | 3 real page-calls; exact provider-credit delta needs the founder-workspace balance view (free read not reachable by this session) |
| Remaining Kalodata provider balance | **Not obtainable here** (server-owned; founder-workspace only) — well above the 0.6-credit cap |
| Additional cash expenditure | **$0** (prepaid credits; no cash, no Stripe, no Lovable) |
| Remaining authorized credit allowance | **~0.3 of ≤0.6 credit** |
| Founder discovery-credit balance | **2** (independent cap → ≤2 further refreshes) |
| CJ / DataForSEO / Bright Data | **0** calls, all disabled/OFF |

## Prioritized shortlist for subsequent CJ supplier verification

Drawn from the 27 discovered products; **generic + genuinely-sourceable only** (branded and aggregate/PR items excluded per the sourcing gate). CJ verification is **not executed here** — it has no founder-facing FE action and needs a separate authorization (re-enable `cj_live_calls_enabled` + a bounded free-pool CJ budget), which stays deferred.

| Rank | Candidate | Markets (demand) | Why | Price point |
|---|---|---|---|---|
| 1 | **3D Popcorn Puffy-Paint Pens / DIY 3D art set** | **US + IT** (multi-market) | Same generic craft product surfaced in two markets — strongest cross-market demand signal; low unit price; highly sourceable on CJ | ~$10 (US) / €13.83 (IT) |
| 2 | **Heated / portable wellness-kitchen items** — Heated Neck & Shoulder Massager (GB) + Heated wireless USB meal container (IT) | GB, IT | Generic electronics, seasonal relevance, clearly sourceable | GB n/a / €26.59 (IT) |
| 3 | **Bottle-Top Wine Drinking Attachment / Magnetic Stemware** | US | Novelty generic giftware, low cost, sourceable | $20.02 |
| 4 | **Indoor Arcade Game Kit (2 motion controllers)** | US | Generic consumer electronics; sourceable but higher landed cost | $83.20 |
| 5 | **40-piece gold stainless-steel tableware set** | US | Generic homeware; sourceable but heavier shipping / higher price | $159 |

**Excluded** (branded / aggregate — not eligible under generic-only sourcing): North Face, Vera Bradley, Kinder's, Legami, P.Louise, Jacquemus, Labello, Maybelline, Bosch, Fragrance Shop; and aggregate/PR artifacts ("Bundle" $678, "Advent Calendar PR Box" $487, "Lady Christmas Box", "Christmas Present").

## PAUSE — authorization requested before Singapore

Per instruction I **pause before SG**. To continue the remaining trial, please confirm:
1. **Proceed to Singapore (SG)** as the 4th market (1 more real Kalodata call, ~0.1 credit, $0 cash; SG budget will be sized to 2 units for the double-consume = 1 real call). This keeps total ≤4 real calls, within the ≤6 cap.
2. **Then CJ supplier verification** of the shortlist above — this needs its own authorization: temporarily re-enable `cj_live_calls_enabled` + open a bounded free-pool CJ budget (≤15 requests, ≤~150 free-pool points, **$0 cash**, no image-search, closed + re-disabled after), as previously scoped.

I will not activate SG or touch any CJ control until you confirm.

## Records & status

- Records: this report + master Addendum 190 + Build Evidence row `BE389-IT-VERIFIED` + Unit 3.10 counter-discrepancy annotation. GOLD 11/22 unchanged; Built 38/49, Done 19/49; no GPD/4.06 flip.
- Controls intact: DataForSEO disabled; CJ live OFF; prepaid credits only; $0 cash; country + tenant isolation verified.
- **BE389 stays OPEN**, paused at the 50% checkpoint pending founder authorization for SG + CJ. BE390 not started.
