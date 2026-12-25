# PricesAPI Zero-Credit Catalogue Integration & Monitoring Recovery — Completion

**Date:** 2026-12-25 · **Outcome:** the genuinely-missing zero-credit catalogue capability is **implemented, deployed and live-validated**; the zero-credit governance defect is **fixed**; a bounded five-market validation ran at **0 credits (balance unchanged at 2,424)**; the provider-managed schedule allowance is quantified and a recovery configuration prepared. No chargeable calls, no new providers, no Lovable spend, no unauthorised activation. 13 premium requirements, GOLD integrity, Product Asset Lock, country/tenant isolation preserved. GOLD remains 11/22.

Artefacts: edge `pricesapi-execute` **v21**; `supabase/functions/pricesapi-execute/index.ts`; `mig_573` + `mig_574`; `fn_pricesapi_catalog_resolve`; `fn_pricesapi_catalog_governance_selftest` (4/4 pass).

## Task 1 — Catalogue integration (DELIVERED)
Added the documented `catalog` action to the adapter: `GET /api/v1/products/catalog?q=&market=[&seller=][&page=]` (**0 credits**), plus the founder-gated resolver `fn_pricesapi_catalog_resolve`.
- **Reuses the identity-resolution engine** (`fn_pricesapi_identity_bind` → `fn_resolve_supplier_identity`): each returned catalogue product is classified EXACT_PRODUCT_MATCH / COMPARABLE_PRODUCT / AMBIGUOUS_MATCH / NO_MATCH.
- **Market-specific** product/seller searches (ISO-2 market param; optional `seller`, `page` 1–20).
- **Retains stable catalogue identifiers + evidence-coverage metadata**: persists `pricesapi_id`, per-candidate seller list + count, and `retained` coverage (offer_count, days_with_offers, first/last date-with-offers) + `market_catalog` sizing onto `commerce_products.extended->'pricesapi_catalog'`.
- **Exact / comparable / category distinction preserved** and **a catalogue id never proves exact identity**: `fn_pricesapi_identity_bind` only returns EXACT with a *shared identifier*, which a catalogue id does not supply, so catalogue matches are COMPARABLE/CATEGORY candidates (`bind_allowed=false`). Verified by the governance selftest.
- **Rate limit**: local guard refuses above 30 catalogue calls/min (provider documents 60/min lookups — guard is conservative). image_url is never surfaced (PAL).

## Task 2 — Zero-credit governance (FIXED + VERIFIED)
**Root cause:** Gate 3 required the server secret to match an `active=true` budget row; the free `limits`/`catalog` handlers run *after* Gate 3, so when every chargeable/AUTOMATION budget is `active=false` even the 0-credit probes were refused.
**Fix:** a third, narrowly-scoped **ZERO-CREDIT-READ** authorization — resolved **only** when no chargeable principal matched **and** the action is a verified zero-credit read (`limits`|`catalog`). It matches a server-held secret against a founder-owned, active, non-expired, explicitly-tagged `market='ZEROCREDIT_READS'` row (`max_calls=0` → can authorise **no spend**), reusing the AUTOMATION secret hash. It can never reach a billable branch.
- **Chargeable fail-closed preserved** — live regression: a `search` with the same secret returns `unauthorized_token` with **no charge** (billable still requires an active chargeable budget). Emergency-stop, founder-only, tenant isolation, rate limits all retained; selftest **4/4 pass**.
- **Balance (live, 0-credit):** **2,424 free credits** remaining (576/3,000 used, `resets_at=null` one-time allowance, top-up 0).
- **Schedule entitlement (live):** **600 refreshes/month, 0 used this month, resets 2027-01-01** (free). Catalogue/lookup 60/min; live-search 6/min; history 60/min; products-per-search 3.

## Task 3 — Five-market validation (EXECUTED, 0 credits)
Ran the catalogue lookup across US/GB/DE/AU/SG on existing priority candidates (incl. the ski-mask; the footwear is subscriber-owned and correctly outside founder acquisition). Ledger confirms **10 catalogue + 1 limits calls, all cost_credits=0, http 200, zero billable calls; balance unchanged**.

| Candidate | Market | Candidates | Strongest identity |
|---|---|---|---|
| Provecta Astronaut Galaxy Projector `eec98431` | AU | **10** | **COMPARABLE_PRODUCT** |
| 6-Lights Dog Fetch Toy `f6dcb8f9` | US | 0 | NO_MATCH |
| Old Man Ski Mask `56a6af36` | GB | 0 | NO_MATCH |
| Jesus Projection Light `c1199541` | GB | 0 | NO_MATCH |
| Shark CryoGlow face mask `65918358` | GB | 0 | NO_MATCH |
| Beleuchtete Krippen `5bc29d0a` | DE | 0 | NO_MATCH |
| reisenthel carrybag XS `38e0f116` | DE | 0 | NO_MATCH |
| Marilyn bias-cut skirt `e1eb04e8` | SG | 0 | NO_MATCH |

**Identity-matching outcome:** the **AU projector** resolved 10 genuine comparables — the top one an exact-title match ("Provecta Astronaut Galaxy Starry Sky Projector LED Night Light White") at **Bunnings + eBay AU**, stable PricesAPI id **126226726**, coverage 14 offers / 9 days (to 2026-12-01), MEDIUM confidence — classified COMPARABLE (not EXACT: no shared identifier). The other seven returned honest **NO_MATCH**: PricesAPI indexes retail (Amazon/Google-Shopping-class) sellers, so TikTok-native generics and these specific queried titles are largely absent from its catalogue (query-sensitive — a shorter branded query may surface some). **No chargeable Snapshot/Live-Search/History was run** (none justified yet).

## Task 4 — Dormant monitoring recovery (INVESTIGATED + CONFIGURED, not activated)
The provider-managed scheduled-refresh allowance is **600 refreshes/month, free (0 credits), 0 used this month** — it **can support monitoring without consuming API credits**, as an economical alternative/complement to the chargeable local census.
**Prepared recovery configuration (NOT executed — no recurring external schedule initiated, no chargeable budget reactivated):**
- **Channel:** the wired `schedules` edge action (op `create`/`list`/`update`/`remove`, 0-credit). It is deliberately **excluded** from the zero-credit-read allowlist (so the always-on zero-credit authorization can never initiate recurring external schedules); creating schedules therefore requires a founder-activated AUTOMATION budget.
- **Terms:** the saved/monitored products' canonical search terms (reuse existing monitoring enrolments; **no duplicates** — run op `list` first to reconcile against any existing schedule; the edge caps a bounded trial at 25 terms/schedule).
- **Prefer schedulable identity:** enrol products with a resolved stable PricesAPI id (e.g. the AU projector `126226726`) so refreshes are exact; keep the local census only for products with no catalogue identity.
- **Governance:** founder activates one AUTOMATION budget to authorise the `schedules` action; the refreshes themselves remain 0-credit and draw on the 600/month allowance.

## Task 5 — Remaining approved work (RECONCILED)
- **Kalodata social-attention release:** **complete and live** (prior turn — flag released, narrowly scoped to the 5 AVAILABLE products, promotional-attention labels, no premium auto-award, detail-layout duplicate fixed; frontend `22a911f`, full suite 1323 pass, deployed). No further action.
- **DataForSEO rights (EUIP-26680):** **complete** (prior turn, committed): provider permission ≠ upstream rights (§33) → Clickstream = permitted own-panel derived-display route gated on provenance + calibration; Google/Merchant withheld; the 150/50 zero-volume signals are **insufficient/missing-history, not genuine-zero** → engine renders UNKNOWN; threshold not lowered; GPD.06 stays FALSE. **No eBay Browse / DataForSEO Amazon commercial display activated** (no provider authorization).

## Deliverable summary
- **Catalogue results:** live, 0-credit; AU projector → 10 comparables incl. a Bunnings/eBay exact-title match (stable id 126226726 + coverage); seven others honest NO_MATCH.
- **Current credit balance:** **2,424 free credits** (unchanged; live-verified). Schedule allowance **600/month, 0 used**.
- **Identity-matching outcomes:** one strong COMPARABLE retail-identity candidate (AU projector); no EXACT without a shared identifier (correct); TikTok-native generics largely absent from the retail catalogue.
- **Monitoring recovery options:** (1) free provider schedules (600/mo) replace the chargeable census for products with a resolved stable id; (2) hybrid — schedules for identity-resolved products, local census only where no catalogue id exists. Both require a founder-activated AUTOMATION budget to authorise the `schedules` action; refreshes stay 0-credit.
- **Remaining commercial blockers:** exact-identity binding (cq01 — still needs a shared GTIN/ASIN; catalogue gives COMPARABLE, not EXACT), verified supplier/stock (cq06), cleared local price (cq07), conservative profit/landed cost (cq08), compliance/fulfilment (cq09), commercial-prediction snapshot (cq11), lifecycle window (cq13). cq12 (rights) passes.
- **Smallest next commercial validation test:** a **1-credit Snapshot** on the AU projector's resolved id **126226726** (market `au`) to confirm the live local AU price + seller — advancing cq06/cq07 for a single candidate. Prerequisite: founder activates a chargeable AUTOMATION budget (zero-credit catalogue + governance are already live).

**Controls honoured:** no new providers/subscriptions/duplicate integrations; no chargeable API calls (0-credit verified in the ledger); no Lovable spend; no unauthorised activation; chargeable fail-closed, founder-only, tenant isolation, emergency-stop, PAL preserved; 13 premium requirements + GOLD (11/22) intact.
