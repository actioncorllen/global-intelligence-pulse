# BE359 — Kalodata five-market evidence completion (GPD.07)

**Executed:** 2026-11-30 · **Start:** BE358, commit `216022e` · **Authority:** founder "complete the remaining Kalodata social-attention evidence gaps using the existing integration, without duplicating engineering or making unauthorized paid calls." **Free diagnostics only — NO chargeable call made; no rebuild; CJ supplier matching NOT reopened; no new providers; no DataForSEO rights-flag change.**

---

## 1. mig_387 confirmed
`mig_387_be358_gpd07_social_attention_identity_confidence` is recorded in the production migration history (`version 20261130100000`), and `fn_gpd07_social_attention_display` returns the intended `product_identity_confidence='EXACT_NATIVE_KALODATA_ID'` field (verified live).

## 2–3. GB / IE / IT Kalodata identifiers + Product Detail market support
- **Kalodata product IDs for the GB/IE/IT pilot products: NONE.** Every GB (89) and IE (19) product has `kalodata_product_id = null`; they are sourced from `dataforseo_merchant` / `fastmoss` / `reddit` / `dataforseo` (Google-Shopping / TikTok-discovery-via-FastMoss / Reddit), **not** Kalodata/TikTok-Shop. **IT has 0 products at all.** Kalodata-native products exist **only in DE (23) and US (10)**.
- **Product Detail market support** (`discovery_provider_market_config`, confirmed live via `fn_kalodata_detail_request`): **DE ✓, GB ✓, IT ✓, US ✓; IE = UNSUPPORTED_MARKET** (Kalodata/TikTok-Shop does not cover Ireland).

So the GB/IE/IT gap is **structural (identity / market coverage), not a spending question**:
- **IE** — hard external blocker: Kalodata does not support Ireland. No spend can fix it.
- **GB** — market supported, but the GB pilot products are not Kalodata-native (no Kalodata id), so Product Detail cannot be called on them. Obtaining GB social-attention would require Kalodata **discovery** for GB (chargeable) surfacing **different** TikTok-Shop products.
- **IT** — market supported, but no IT products exist (the Kalodata IT discovery cursor shows discovery ran but persisted nothing). Same as GB: would require Kalodata IT discovery first.

## 4. Reuse before new
All existing valid observations were reused. The 3 products with genuine Product Detail counts (DE caa240db + US 7ec7ad53 fresh 2026-11-26; DE ca4a79b0 aged) are the complete existing coverage; nothing new was requested.

## 5. Credit balance + spending authorization (free endpoints)
- **Internal approved allowance (`discovery_credit_allowance`): EMPTY → no approved spending allowance exists.** The `discovery_credit_ledger` contains only 2026-11-13 PHASE-D bounded-test grants, all reconciled back to zero ("restore pre-test balance"); the `discovery_credit_price` row is inactive.
- **External Kalodata credit balance** is read via the free balance edge (`kalodata-credit-balance`); that edge is **not reachable from this container** (the outbound proxy blocks `supabase.co/functions/*`, HTTP 000), so the live external balance is a founder/edge check — reported as the path, not fabricated.

## 6. Exact minimum additional Product Detail calls
For the **existing** GB/IE/IT pilot products: **0 Product Detail calls are possible** (GB/IT have no Kalodata id; IE unsupported; IT has no products). To obtain any GB/IT social-attention would require, **upstream**, Kalodata **discovery** calls (chargeable, separate from Product Detail) to surface Kalodata-native products, then **1 Product Detail call (0.1 credit) per product found**; IE is impossible regardless. There is no simple "N Product Detail calls" that completes the current pilots.

## 7. No chargeable calls
No chargeable call was executed. None is authorized (`discovery_credit_allowance` empty).

## 8–9. Frontend verification + preserved controls
**No interactive browser tool is available in this cloud session** (the tool surface offers none), the authenticated Lovable app is **proxy-blocked** (`pulse-implementation.lovable.app` → HTTP 000), and there is no founder login — so the on-screen social-attention display **cannot be sighted here** (consistent with BE352/355). The **backend contract** the FE consumes is fully verified: attribution (`Kalodata`), country/region isolation (cross-market → UNAVAILABLE), tenant isolation (cross-tenant → NOT_OWNED), rights gate (RIGHTS_BLOCKED when `display_derived_cleared=false`), social-attention-vs-demand label, honest missing-evidence (NULL≠zero), no media download / no video URL, `kalodata_video_research` empty, PAL intact.

## 10. GOLD + acceptance
**GPD.07 — STILL OPEN / NOT ACCEPTED (`ACCEPTED=FALSE`).** Original criteria are not met: social **attention ≠ demand**; the **search leg** is GPD.06/GPD.01-blocked; and five-market coverage is **DE+US only** (GB/IT need an approved allowance to run Kalodata discovery+detail on different products; IE is not satisfiable via Kalodata). GOLD row 8 evidence updated; **GOLD 11/22 unchanged**.

## Completion summary
- **Genuine five-market data coverage:** DE ✓ (2 products), US ✓ (1 product) — genuine Kalodata social-attention counts, fresh for 1 each. **GB ✗** (no Kalodata-native products), **IE ✗** (Kalodata unsupported — Ireland not covered), **IT ✗** (no products).
- **Exact outstanding spending need:** for GB/IT, an approved spending allowance to run Kalodata **discovery** (to surface Kalodata-native GB/IT products) then **0.1 credit per Product Detail** call; quantity depends on how many Kalodata-native products the founder wants per market. **IE: none possible** (unsupported). No standing allowance exists today.
- **Frontend verification:** not sightable from this session (no browser tool; Lovable proxy-blocked; no founder login); backend contract verified.
- **External blockers:** IE market not covered by Kalodata (permanent); GB/IT require a founder-approved Kalodata discovery spend; and GPD.07 acceptance additionally needs genuine demand + the search leg (GPD.06/GPD.01). Next BE id: **BE360**.
