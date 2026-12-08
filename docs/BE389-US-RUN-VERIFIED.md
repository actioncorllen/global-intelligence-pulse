# BE389 — US founder discovery run: verified genuine; Italy prepared next

**Executed:** 2026-12-08 · The founder ran Refresh Discovery (US) in production. Verified from production records only — **no new provider call, $0.** The run is genuine and SETTLED. Italy prepared as the next market. BE389 stays OPEN.

## 10-point verification of the US run

| # | Item | Result |
|---|---|---|
| 1 | Request ID / timestamp / country | `201ed730-acad-4bc8-90ef-b1a623897e54` · created 2026-12-08 **16:14:59Z** · dispatched 16:15:00 · completed 16:15:04 · market **US** · operation DISCOVERY_REFRESH |
| 2 | Lifecycle status | **SETTLED** (RESERVED → EXECUTING → SETTLED), `provider_outcome=SUCCESS`, `completed_at` set |
| 3 | Genuine Kalodata API call? | **YES — exactly 1** real `tiktok/product/rank` call (page 2; 10 products returned). Not cached. |
| 4 | Kalodata credits consumed | **~0.1 Kalodata provider credit** (1 page, per the documented page-cost convention; exact provider-credit delta is confirmable only via a free balance read — not performed, per the no-extra-provider-call instruction) |
| 5 | Founder discovery-credit balance before/after | **4 → 3** (ledger: RESERVE −1 for `201ed730`, SETTLE 0 "success new=10"). Trial grant was +5; after GB (−1) and US (−1), balance = **3**. |
| 6 | US provider-budget consumption / remaining | `consumed_calls=2 / max_calls=2` → **exhausted** (now deactivated). Same verified double-consume as GB: 2 budget units for 1 real call. |
| 7 | Products retrieved / new / deduplicated | retrieved **10** · **new_products=10** · **duplicates=0** · new_image_pending=0 |
| 8 | Product identities + market evidence + usefulness | 10 genuine US TikTok-Shop candidates (each market=US, source=kalodata, identity_basis=platform_id, role=candidate, TENANT_PRIVATE): The North Face Men's Yumiori ¼ Zip ($70); Satin Pillowcase in Kittens ($19.48); Bundle: Mask + FacialPro Glow ($678.03); Indoor Arcade Game Kit w/ 2 Motion Controllers ($83.20); Kinder's The Essentials Seasoning Gift Set ($55.99); Vera Bradley XL Travel Duffel ($43.10); 40-piece gold stainless steel tableware set ($159); 3D Popcorn Puffy Paint Pens DIY Art Set ($10.12); Bottle-Top Wine Drinking Attachment / Magnetic Stemware ($20.02); Advent Calendar PR Box ($487.49). **Usefulness (honest):** genuine US demand/attention signals, but a mix — **branded** (The North Face, Kinder's, Vera Bradley) have limited supplier-sourcing value under the generic-only sourcing gate; two entries read as aggregate/PR artifacts rather than unit-priced retail SKUs (the $678 "Bundle" and the $487 "Advent Calendar PR Box"). **Genuinely generic-sourceable candidates:** Indoor Arcade Game Kit, gold tableware set, 3D Puffy Paint Pens, Bottle-Top Wine Attachment, Satin Pillowcase. All are research **candidates**, not qualified winners — no demand/competition/economics verdict yet. |
| 9 | Available in founder Product Explorer? | **YES — 10/10** carry exactly one `COMMERCE_PRODUCT_NATIVE` signal (user_id=founder) that `fn_product_explorer` requires. Founder can confirm visually in the US Product Explorer. |
| 10 | Errors / incomplete settlement / metering discrepancies | **No errors; settlement complete.** Same two benign metering notes as GB (already recorded under Unit 3.10): (a) `provider_call_ledger` coverage gap; (b) double-consume (budget shows 2 units for 1 real call). Both conservative; no over-spend. |

## Actual-call reconciliation (on REAL Kalodata API calls, per founder clarification)

The 50% checkpoint is measured in **actual Kalodata calls**, not internal budget units.

- **GB = 1 real call** (~0.1 credit) · **US = 1 real call** (~0.1 credit) → **2 of ≤6 real calls done (~0.2 credit)**. Cash **$0** (prepaid).
- **Italy is the 3rd real call** — it reaches the **50% checkpoint**. After IT completes I pause, reconcile consumption, and report before SG.
- Discovery-credit balance (independent cap): **3** remaining (caps the founder at 3 further refreshes).

## Italy prepared (next market, agreed sequence)

Single-active-window honored: **IT active** (`max_calls=2`, consumed 0, not expired), GB/US/SG inactive. IT's cap was raised 1 → 2 budget units — the documented smallest-safe correction for the verified double-consume, so one real call completes (still exactly **1 real IT call**, not two). No RPC/code change; the working production flow is untouched. Verified IT quote preconditions: price 1 · balance 3 · entitlement COMP active · **provider_authorized true → `can_refresh=true`.**

### ONE founder action now (Italy) — `https://www.strateloq.com`
- Sign in → Product Discovery → set country to **Italy (IT)**.
- Click **Refresh Discovery** (workspace header) → **Confirm** (shows "1 credit", 3 available).
- **Expected:** RESERVED → EXECUTING → SETTLED; new IT products in the Product Explorer; modal "N new / duplicates" + "1 credit used".
- **Send me:** the completed-modal result (or just confirm "IT done") — no screenshot required; I verify from records.

After IT I reconcile it and, because IT is the **3rd real call = 50% checkpoint**, I report consumption and get your go-ahead before SG. CJ supplier verification of the generic-sourceable candidates follows after discovery, via the authorized CJ path.

## Records & status

- Records: this report + master Addendum 189 + Build Evidence row `BE389-US-VERIFIED`. GOLD 11/22 unchanged; Built 38/49, Done 19/49; no GPD/4.06 flip.
- Controls intact: DataForSEO disabled; CJ live OFF; only the single active KALODATA market budget (IT) is live; $0 cash; prepaid credits only.
- **BE389 stays OPEN** until the full operational trial (remaining market + supplier verification + monitoring + comparison + commercial-usefulness/cost reconciliation) is complete and founder-reviewed. BE390 not started.
