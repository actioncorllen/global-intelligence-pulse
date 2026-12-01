# BE373 — Bright Data Permission Reconciliation & Operational Readiness

**Executed:** 2026-12-01 · **Builds on** BE372 (commit `0f45e51`, `mig_397`, Addendum 144, Build Evidence row 383 — all preserved). **Migration:** `mig_398` (prod version `20261201190000`). **Scope:** reconcile the BRIGHTDATA permission against the actual ticket #764233 wording + complete non-chargeable operational readiness + prepare the minimum genuine-evidence pilot. **No chargeable request, no subscription/upgrade, no Lovable credits, no live Bright Data call.** **GOLD 11/22 unchanged.** 18 Dec 2026 target preserved.

---

## §1 — Permission reconciliation (primary source)

**The original Bright Data email (ticket #764233, Alp Baruch, 2026-12-01) was independently retrieved by ChatGPT and supplied verbatim by the founder. Claude did NOT access Gmail** (the connector required re-authentication, which Claude cannot initiate). The extracts are recorded as founder-supplied primary-source evidence on the `BRIGHTDATA` `catalogue_source_rights.rights_evidence` (mig_398):
1. *"The described use case is generally permissible, however if you intend to display or otherwise commercialize raw or near-raw Bright Data outputs, snippets, excerpts, search results, datasets, or source content to end users, we should review the exact product and use case and document the permitted scope in a specific Order Form or enterprise agreement."*
2. *"Bright Data does not grant rights in third-party websites, search engines, data providers, or third-party content beyond the rights expressly provided under our agreement."*
3. *"Bright Data's standard terms do not generally require deletion of independently created derived structured data solely because the Bright Data subscription ends."* (retention subject to applicable law, third-party rights, Order Forms, product-specific restrictions).

**Reconciliation outcome — the BE372 flags were already consistent with this wording; no flag permitted a bypass of the upstream restriction.** Confirmed + strengthened:

| Flag | Value | Reconciled basis |
|---|---|---|
| analyse_cleared | **true** | "the described use case is generally permissible" — derived AGGREGATE intelligence |
| display_derived_cleared | **true** | derived aggregates displayed to paying members = the permitted described use case |
| display_cleared | **false** | raw/near-raw outputs, snippets, excerpts, **search results**, datasets, source content → end users REQUIRE a signed Order Form. **Hard gate**: flipping it requires an Order Form, NOT mere founder authorization (recorded on the row) |
| redistribute_raw_cleared / commercial_redistribution_cleared | **false** | no raw resale |
| display_cache_images_cleared / reuse_creative_cleared | **false** | "no rights in third-party websites/search engines/content" |
| candidate_source_enabled | **false** | not a supplier source |

**Defect check (directive §1):** verified no flag could bypass the Order-Form restriction. The customer-display path (`fn_product_competitor_evidence`) only emits derived aggregates (distinct-seller counts, price ranges, competition/saturation) and withholds the verbatim seller list for all sources; the Bright Data ingest stores no displayable raw snippets/URLs; the SERP density function emits only counts (never result items) and is marked **internal-reference** (`provider_capability_registry` coverage_type=REFERENCE). Added `source_specific_restrictions` to `fn_brightdata_integration_readiness` (v2) so activation surfaces the Order-Form gate, third-party-content exclusion, retention terms, and SERP-internal-reference rule. **`fn_brightdata_integration_selftest` re-run: 12/12** (flags unchanged → still green). Retention of derived structured data is permitted (subject to law/third-party rights/Order Forms/product restrictions).

## §2 — Operational readiness (non-chargeable; completed/documented)

| Requirement | Status | Detail |
|---|---|---|
| Secure API credential | **Ready — pending founder account** | Secret `PULSE_BRIGHTDATA_API_KEY` consumed by the edge via `Deno.env`; set at live-enablement (the key does not exist until the founder creates + funds a Bright Data account). Never committed. |
| API product + zone selection | **Selected** | Ecommerce = Web Scraper API dataset (`PULSE_BRIGHTDATA_ECOMMERCE_DATASET_ID`); density = SERP API zone (`PULSE_BRIGHTDATA_SERP_ZONE`). Verified endpoints: `POST /request`+Bearer+zone; `/datasets/v3/trigger|progress|snapshot`. |
| Edge adapter deploy readiness | **Ready — not deployed** | `supabase/functions/brightdata-mi/index.ts` fail-closed (gate chain readiness→credential→atomic budget→allowed-method). Deploy only after credentials + readiness flip. |
| Provider capability + country config | **Configured (fail-closed)** | `provider_capability_registry` BRIGHTDATA/BRIGHTDATA_SERP rows (TEMPORARILY_UNAVAILABLE); 18-market country/currency via `fn_market_provider_config` (reused). |
| Pay-as-you-go pricing + min funding | **Documented** | Official pricing: Web Scraper API ~$0.75–$1 / 1K records (down to $0.2/1K at volume); SERP API ~$1–$2.5 / 1K requests; committed tiers $250/$1500/$2000 (**not** required for pay-as-you-go). Pay-as-you-go + free trial available; the **minimum account deposit** is set at signup on the Bright Data dashboard (confirm there) — the committed tiers are not the minimum. |
| Atomic provider-budget config | **Prepared (reused)** | `BRIGHTDATA_ECOMMERCE`/`BRIGHTDATA_SERP` already in the `fn_provider_budget_try_consume` metered allowlist. At authorisation: enable `research_budget_config` (per-run/monthly cap ≥ pilot cost; set `authorized_market`/`authorized_product_id`) + `fn_provider_budget_open('BRIGHTDATA_ECOMMERCE', <founder_tenant>, <market>, p_max_calls:=1, ...)` per pilot market. |
| Source-specific permission + publication gates | **Enforced** | `display_cleared=false` (Order-Form gate), third-party exclusion, SERP internal-reference; `fn_brightdata_ecommerce_ingest`/`fn_brightdata_serp_density_signal` fail-closed until readiness. |

Used existing Supabase + provider infrastructure only; no new provider framework.

## §3 — Minimum genuine-evidence pilot (prepared; GPD.08/10/11)

**Selected genuine Strateloq products with real demand evidence but ZERO cleared seller/price/competition evidence** (existing identities reused — not acquired to demo):
- **Primary — "over door shoe organizer"** (`efca8b59-d814-404b-be1b-65e833fab9b8`): 6 SEARCH_DEMAND signals, evaluated in 7 markets (AT/CA/DE/GB/IE/IT/NL), **0 cleared distinct sellers**.
- **Secondary (optional) — "cool mist humidifier"** (`cda3f71a`): demand 5, markets BE/GB/IT/NL, 0 cleared sellers. (Also available: "kids nightlight projector" `e453eed4`.)

**Smallest meaningful pilot:** primary product × **3 markets GB (GBP) / DE (EUR) / IE (EUR)** — demonstrates exact-product matching, deduplicated observed seller counts, country-local competitive price ranges (two currencies), market coverage + limitations (UNKNOWN-not-zero where no offers), and canonical competition/saturation via the unchanged BE363/364/365 engine. Executes through `fn_brightdata_ecommerce_ingest` (Web Scraper Ecommerce dataset) + optional `fn_brightdata_serp_density_signal` (internal-reference).

**Exact expected API cost:** Ecommerce = 3 observations (1/product·market); worst-case ~100 offer records/market → ~300 records → **≈ $0.30** at ~$1/1K. Optional SERP density = 3 requests → **≈ $0.01**. **Total pilot usage ≈ $0.30–$0.35.** **Required account funding:** Bright Data's minimum pay-as-you-go deposit (confirm at signup; covers the pilot many times over). No chargeable request will be dispatched and no subscription purchased without founder spending authorisation.

## §4 — Complete & verify — BLOCKED (escalation)

The live pilot cannot execute yet. It requires, in order (founder actions):
1. **Create + fund a Bright Data account** (minimum pay-as-you-go deposit) and obtain the API key.
2. **Set secrets:** `PULSE_BRIGHTDATA_API_KEY`, `PULSE_BRIGHTDATA_SERP_ZONE`, `PULSE_BRIGHTDATA_ECOMMERCE_DATASET_ID`.
3. **Authorise spend:** enable `research_budget_config` (cap ≥ ~$1; set authorized market/product) + open the per-market `provider_call_budget` (3 budgets, max_calls=1 each).
4. **Flip** `fn_brightdata_integration_readiness` `live_calls_permitted` (code change) once 1–3 are in place.
5. **Deploy** the `brightdata-mi` edge.
Then BE-next executes the prepared pilot and verifies the results through the existing Product Discovery evidence readers (`fn_product_competitor_evidence`), fixes any demonstrated integration defect, and retests. **No synthetic fixture will be presented as genuine market evidence; incomplete seller observations will not be treated as proof of low national competition; SERP density will never be used as verified search demand.**

## §5 — Restrictions & tracking
No Lovable credit spent (BE371 package stays pinned to 7 Dec). No DataForSEO/Kalodata/CJ/AliExpress engineering reopened. **Launch-tracker 1.10/1.12/1.13** updated with actual status (permission reconciled; genuine pilot prepared on real products; no live data; pending founder funding + credential + spend authorisation). **GPD.08/10/11 NOT closed** (no live evidence; acceptance requirements unmet). **GPD.01** (rights registry reconciled with primary-source wording) and **GPD.22** (benchmark breadth) contributions recorded without closing either gate. GOLD 11/22 unchanged.

**Records:** this report + master-doc Addendum 145 + launch-tracker 1.10/1.12/1.13 + Build Evidence row BE373. **Applied to prod DB:** `mig_398` (rights-row reconciliation + readiness v2). **Escalations (genuine external/financial):** Bright Data account creation + minimum funding; API credentials; founder spend authorisation; (and the pre-existing Gmail re-auth to let Claude read the thread directly — now worked around via the founder-supplied primary source). Next BE id: BE374. 18 Dec 2026 target preserved.
