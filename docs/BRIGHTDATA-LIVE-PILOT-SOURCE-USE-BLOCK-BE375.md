# BE375 — Bright Data Controlled Live Pilot: source-use determination (pilot NOT dispatched)

**Executed:** 2026-12-02 · **Continues** BE374 (`585fdb6`, mig_399, Addendum 146 — all preserved). **Outcome:** all permissible preparation complete; **the live pilot was NOT dispatched** because the Google Shopping upstream source-use is **not cleared by authoritative evidence** and the directive bars proceeding while source permissions are unresolved. **0 records, 0 free credits, $0 cash. No DB change, no edge deploy, no readiness flip, no budget opened. GOLD 11/22 unchanged; GPD.08/10/11/01 remain OPEN.** 18 Dec 2026 target preserved.

---

## §1 — No duplicate work (state verified)
Reused the existing Bright Data integration; repeated no BE372/373/374 engineering or synthetic tests. Verified current deployment/config (read-only): `fn_brightdata_integration_readiness.live_calls_permitted = false`; `api_contract_confirmed = true`; **0** rows in `brightdata_acquisition`; **0** active `BRIGHTDATA*` `provider_call_budget`; **0** `product_market_competitors` rows with `source LIKE 'BRIGHTDATA%'`; the `brightdata-mi` edge is **not deployed** (absent from the live edge-function list). Everything is intact and fail-closed.

## §2 — Activation & permissions
- **API secret (verified, not exposed):** the founder confirms `PULSE_BRIGHTDATA_API_KEY` is saved in Supabase Edge Function Secrets. Claude did **not** read the value; the edge verifies its presence at runtime (`Deno.env`) inside the fail-closed gate chain. No secret value appears in any conversation, file, tracker, or doc.
- **Google Shopping upstream source-use (resolved against authoritative evidence):**
  - *Bright Data contract (ticket #764233):* "Bright Data does not grant rights in third-party websites, search engines, data providers, or third-party content beyond the rights expressly provided under our agreement." → Bright Data does **not** clear Google.
  - *Google Terms of Service / policy:* restrict automated access to Google services other than through Google's provided interfaces; Google Shopping is a Google service. → Google's own terms do **not** grant automated-collection/derived-use permission here.
  - *Determination:* **No authoritative source grants Strateloq the right to acquire/derive from Bright-Data-collected Google Shopping data.** Bright Data's "generally permissible" statement is about Bright Data's own service, not Google's upstream rights (which it disclaims). Whether internal, derived-only, non-republished aggregates are nonetheless defensible is a genuinely unsettled legal question that requires **Strateloq's own counsel** — it is **not** resolved to "permitted" by the authoritative evidence. Founder approval and Bright Data's general permission are **not** treated as granting third-party rights (directive §2).
  - *Consequence:* customer-facing publication stays **BLOCKED** (`display_cleared=false`); and because internal acquisition is **not** affirmatively permitted by authoritative evidence, per §5 ("do not proceed if source permissions … remain unresolved") the pilot is **not** dispatched. Readiness stays `live_calls_permitted=false`; the edge is not deployed; no market budget is opened.

## §3 / §4 — Controlled pilot (prepared, NOT executed)
The pilot is fully prepared from BE374 (exact contract, async two-phase edge, ≤50/market + ≤150-total record cap, idempotent no-duplicate-dispatch, atomic market budget, ingest v2 with exact-product matching + buying_options dedup + product-count≠seller-count + reviews≠sales + UNKNOWN-not-zero + country/tenant isolation, selftest 10/10). It was **not run**: dispatch requires the source-use to be cleared (§2/§5), which it is not. **Records acquired: 0 (GB/DE/IE). Free credits consumed: 0. Cash: $0.** No genuine exact-product matches / distinct sellers / prices were produced because no live acquisition occurred — stated honestly, not simulated.

## §5 — Completion, tracking & escalation
No GOLD gate closed: **GPD.08 / GPD.10 / GPD.11 / GPD.01 remain OPEN** (acceptance criteria unmet; no live evidence). Launch-tracker 1.10/1.12/1.13 updated with the source-use determination (no duplicate rows; no DONE flip). No Lovable credits; BE371 7-Dec package preserved; no DataForSEO/Kalodata/CJ/AliExpress integration reopened.

**Genuine external blocker (escalation):** the Google Shopping upstream source-use is a **legal determination for Strateloq's counsel**, not an engineering task. To unblock the Bright Data Google Shopping pilot, one of:
1. **Strateloq counsel's documented determination** that internal, derived-only, non-republished use of Bright-Data-collected Google Shopping data is permissible for Strateloq (then the five BE374 activation steps run and the pilot executes), **and** confirmation that the Bright Data account cannot incur automatic paid overage/upgrade (zero-cost safeguard, §3); **or**
2. **Re-point Bright Data** at a source whose collection/derived use is clearly defensible (a founder choice of Bright Data dataset), reusing the same backend unchanged; **or**
3. **Use the already-cleared route for Google Shopping evidence:** the existing **DataForSEO Merchant/Sellers** integration already supplies Google Shopping seller/price data *with* its own upstream clearance (`DATAFORSEO_MERCHANT`/`DATAFORSEO` `analyse_cleared=true`) — Bright Data on Google Shopping adds the unresolved upstream risk for the **same** evidence, so for GPD.08/10/11 the cleared path is DataForSEO, and Bright Data is best reserved for sources DataForSEO does not cover.

**Records:** this report + master-doc Addendum 147 + launch-tracker 1.10/1.12/1.13 + Build Evidence row BE375. Next BE id: BE376. 18 Dec 2026 target preserved.
