# PricesAPI Evidence Validation & Free Monitoring Pilot

**Date:** 2026-12-25 · **Outcome:** AU catalogue candidate validated from its retained snapshot (no chargeable live refresh); identity correctly held at **COMPARABLE**; the free monitoring pilot could **not** be established because the provider blocks manual schedule creation on the current **personal tier** (`cap_reached / personal_pool`) — the schedule integration is now correctly wired (market-aware, edge v22) and the recovery config is ready, but entitlement to create is not met on this tier. **0 credits consumed this turn** (the 1 authorized Snapshot credit was already spent; retrieval was served from the 24h cache). Balance **2,423**. No purchases/subscriptions/top-ups. Licensing, PAL, country/tenant isolation, 13 premium requirements preserved. GOLD remains **11/22**.

## 1–2. Retained Snapshot retrieval + verification (0 credits this turn)
Retrieved the AU candidate `126226726`'s **retained** merchant offers from the durable cache (no chargeable live refresh; `max_age` not set). Verified evidence:
- **Model/title:** "Provecta Astronaut Galaxy Starry Sky Projector LED Night Light White" (brand token "Provecta").
- **Identifiers:** PricesAPI id `126226726`, catalog_id `9947366760539635690`, cluster_id `2714629177237350973`. **No GTIN/ASIN** present.
- **Seller evidence:** 1 retained offer — **Bunnings Warehouse** (bunnings.com.au, seller_id 47, position 1); catalogue coverage window shows 2 sellers (Bunnings, eBay), 14 offers across 9 days.
- **Local price:** **AUD 35.99**; shipping 0 (free delivery).
- **Availability:** `in_stock`.
- **Observation date / freshness:** observed **2026-12-01T12:02:01Z**; provider flag **`stale:true`** (age ~24 days; stale-after ~26h). A retained historical observation, **not a fresh live price**.

## 3. Exact-product identity determination → COMPARABLE preserved
The title is an exact string match, but with **no shared identifier** the identity engine (`fn_pricesapi_identity_bind` / `fn_resolve_supplier_identity`) cannot assert exact identity. **Classification held at COMPARABLE_PRODUCT** (`bind_allowed=false`). A catalogue/snapshot id never confers exact identity; exact binding still requires a GTIN/ASIN from an identity-bound source (not activated).

## 4. Retail availability vs verified supplier inventory (distinct)
The Bunnings `in_stock` signal is **retail availability** (a consumer retail listing), **not verified supplier inventory**. The AU projector has **no verified CJ (or other) dropship supplier**, so cq06 (supplier stock/shipping) remains unmet. Retail presence ≠ a sourcing/supply guarantee — kept explicitly separate in the evidence.

## 5–6. Provider-managed monitoring pilot — wired & verified, but blocked by personal-tier pool
- **Integration fix (edge v22):** the `schedules create` path now builds each term as the documented object `{term, market, frequency_minutes}` (personal tier: daily 1440 / weekly 10080, slot_cost 1). Previously it sent bare strings → the provider rejected with `missing_market`; that defect is fixed.
- **Entitlement verified:** monthly refresh allowance **600, 0 used** (resets 2027-01-01); 0 existing schedules (no duplicate risk).
- **Refresh cost verified:** schedule management and background refreshes are **0 credits** (count against the refresh allowance, not the credit balance).
- **Termination control verified:** `DELETE /api/v1/schedules/{id}` (id from create/list) — wired as `op=remove`.
- **BLOCKER:** creating the schedule is refused by the provider with **`status=cap_reached, reason=personal_pool`** (confirmed twice — daily and weekly cadence, two different terms, market `au` accepted). The free/**personal tier does not permit creating persistent manual schedules** despite the 600-refresh allowance showing available (`slots_used=0`). This is a provider entitlement gate, not a code issue. **Pilot NOT established.** Recovery config is fully prepared and will activate unchanged on a tier that permits manual schedules.
- Existing local monitoring (`fn_monitor_saved_products`) remains the fallback; no chargeable Snapshot/History auto-retrieval was enabled.

## 7. Premium-requirement recalculation (AU projector, genuine cleared evidence only)
`fn_be674_premium_qualify` → **3/13, premium_qualified=false** (unchanged): PASS cq04 country_isolated, cq05 competition_saturation, cq12 commercial_rights. The retained observation is **stale + COMPARABLE + category-context**, so it correctly does **not** satisfy cq07 (fresh local price) or cq01 (exact identity). No gate flipped; nothing fabricated.

## 8. Budget closure & reconciliation
Temporary budget `11175095` (ceiling 1, 2-hour expiry) — **CLOSED (`active=false`), `consumed_calls=0` this turn**. The single authorized Snapshot credit was consumed in the prior validation; today's retrieval + schedule ops were all 0 credits. **Balance 2,423.** Only the no-spend `ZEROCREDIT_READS` authorization (max_calls=0) remains active — **no chargeable budget is live.**

## Consolidated result
- **Validation results:** AU projector `126226726` — Bunnings AUD 35.99, in_stock, free delivery, observed 2026-12-01 (stale); COMPARABLE identity (no GTIN); retail availability only (no verified supplier).
- **Monitoring configuration:** market-aware schedule create fixed (v22); entitlement/refresh-cost/termination verified; **creation blocked on the personal tier (`personal_pool`)** → pilot not established; config ready for a permitting tier.
- **Credits consumed:** **0 this turn** (1 credit total for the AU Snapshot, spent previously). Balance **2,423**; 600 monthly refreshes still available.
- **Remaining blockers:** exact-identity binding (GTIN/ASIN via an identity-bound source — not activated), a fresh (non-stale) cleared local price, a verified supplier (cq06), and the **personal-tier schedule-pool limitation** that prevents the free provider-managed monitoring pilot.
- **GOLD reconciliation:** **11/22, unchanged.**

**Controls honoured:** ≤1 credit (0 used this turn); temporary budget closed; no top-ups/subscriptions/cash; no eBay Browse / DataForSEO Amazon / CJ freight / restricted sources activated; no chargeable Snapshot/History auto-retrieval; completed builds and founder-accepted frontend tests untouched; licensing, PAL, country/tenant isolation and the 13 premium requirements preserved.
