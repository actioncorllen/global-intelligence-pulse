# BE389 — UK (GB) founder discovery run: verified genuine; US prepared next

**Executed:** 2026-12-08 · The founder ran Refresh Discovery (GB) in production (no screenshot). Verified from production records only — **no new provider call, $0.** The run is genuine and SETTLED. US prepared as the next market per the agreed sequence. BE389 stays OPEN.

## 10-point verification of the GB run

| # | Item | Result |
|---|---|---|
| 1 | Request ID / timestamp / country | `3a2f59f3-d6ce-488a-93bc-3ba29d5b21eb` · created 2026-12-08 **15:53:07Z** · dispatched 15:53:08 · completed 15:53:11 · market **GB** · operation DISCOVERY_REFRESH |
| 2 | Lifecycle status | **SETTLED** (RESERVED → EXECUTING → SETTLED), `provider_outcome=SUCCESS`, `completed_at` set |
| 3 | Genuine Kalodata API call? | **YES — exactly 1** real `tiktok/product/rank` call (one page; 8 new + 2 duplicates = 10 products). Not cached. |
| 4 | Kalodata credits consumed | **~0.1 Kalodata provider credit** (1 page, per the documented page-cost convention; exact provider-credit delta is confirmable only via a free balance read, not performed per instruction) |
| 5 | Founder discovery-credit balance before/after | **5 → 4** (ledger: GRANT +5, RESERVE −1 for `3a2f59f3`, SETTLE 0 "success new=8") |
| 6 | GB provider-budget consumption / remaining | `consumed_calls=2 / max_calls=2` → **exhausted** (now deactivated). See double-consume note. |
| 7 | Products retrieved / new / deduplicated | retrieved ~10 · **new_products=8** · **duplicates=2** · new_image_pending=0 |
| 8 | Product identities + market evidence + usefulness | 8 genuine GB TikTok-Shop candidates: Fragrance Shop Advent Calendar 2026; The Beard Struggle Carbon X beard straightener; Bosch Dry 1000 dehumidifier; women's walking shoes/flip-flop; Maybelline lip stain; "Christmas Present"; P.Louise skincare saver; Heated Neck & Shoulder Massager. All carry a **COMMERCE_PRODUCT_NATIVE** signal (market attention). **Usefulness (honest):** these are genuine GB demand/attention signals, but **mostly branded** (Bosch, Maybelline, Fragrance Shop, P.Louise, The Beard Struggle) → limited supplier-sourcing value under the generic-only sourcing gate; only the Heated Neck Massager (and arguably the beard straightener) are generic-sourceable. They are research **candidates** (TENANT_PRIVATE, role=candidate), not qualified winners — no demand/competition/economics verdict yet. |
| 9 | Available in founder Product Explorer? | **YES** — 8/8 carry the `COMMERCE_PRODUCT_NATIVE` signal `fn_product_explorer` requires (user_id=founder + market-intelligence signal); ingested under the GB discovery. Founder can confirm visually in the GB Product Explorer. |
| 10 | Errors / incomplete settlement / metering discrepancies | **No errors; settlement complete.** Two benign metering notes: (a) `provider_call_ledger` still unpopulated (known coverage gap, Addendum 184 — consumption is recorded in `provider_call_budget` + the request row); (b) **double-consume**: the GB budget shows `consumed_calls=2` for **1** real API call. |

## Root cause of `consumed_calls=2` (diagnosed) + smallest safe correction

**Root cause:** both `fn_discovery_refresh_authorize` and `fn_discovery_refresh_fire` call `fn_provider_budget_try_consume` — so one founder refresh consumes **2 provider-budget units** but makes **exactly 1 real Kalodata API call** (the 10-product page confirms a single call). It is **conservative** (over-counts budget units; never under-counts real spend or over-spends the provider), so GB completed correctly because GB had `max_calls=2`.

**Smallest safe correction (no code change; working RPCs untouched):** size each market's budget to **2 units per intended refresh** so the 2-unit consume fits. This maps the *authorized limit* to **real Kalodata API calls** (≤6), not budget units: 1 refresh = 1 real call. I did **not** modify the production RPCs (the run works; "do not rebuild working functionality").

**Authorized-limit reconciliation (on real Kalodata API calls):** GB = **1** real call done (~0.1 credit). Remaining authorized: **≤5 real calls / ≤0.5 credit**. Cash **$0** (prepaid). The 5 discovery credits also cap the founder at 5 refreshes independently.

## US prepared (next market, agreed sequence)

Single-active-window honored: **US active** (`max_calls=2`, consumed 0, not expired), GB/IT/SG inactive. Verified US quote preconditions: price 1 · balance 4 · entitlement active · **provider_authorized true → `can_refresh=true`.**

### ONE founder action now (US) — `https://www.strateloq.com`
- Sign in → Product Discovery → set country to **United States (US)**.
- Click **Refresh Discovery** (workspace header) → **Confirm** (shows "1 credit", 4 available).
- **Expected:** RESERVED → EXECUTING → SETTLED; new US products in the Product Explorer; modal "N new / duplicates" + "1 credit used".
- **Send me:** the completed-modal result (or just confirm "US done") — no screenshot required; I verify from records.

After US I reconcile it, then at the **50% real-call checkpoint** (3 of ≤6 real calls — i.e. after the next market) I report consumption and get your go-ahead before continuing to IT/SG. CJ supplier verification of the generic-sourceable candidates follows after discovery, via the authorized CJ path.

## Records & status

- Records: this report + master Addendum 187 + Build Evidence row `BE389-UK-VERIFIED`. GOLD 11/22 unchanged; Built 38/49, Done 19/49; no GPD/4.06 flip.
- Controls intact: DataForSEO disabled; CJ live OFF; only the single active KALODATA market budget is live; $0 cash; prepaid credits only.
- **BE389 stays OPEN** until the full operational trial (remaining markets + supplier verification + monitoring + comparison + commercial-usefulness/cost reconciliation) is complete and founder-reviewed. BE390 not started.
