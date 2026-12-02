# BE374 — Bright Data Activation, Live Market Evidence & GOLD Acceptance

**Executed:** 2026-12-02 · **Continues** BE372 (`0f45e51`, mig_397) + BE373 (`c786453`, mig_398) — all preserved. **Migration:** `mig_399` (prod version `20261202100000`). **Scope:** activation engineering to completion, reconciled to the exact dashboard contract; free-tier only, zero cash; **fail-closed — no live Bright Data call dispatched.** **GOLD 11/22 unchanged; no GPD gate closed.** 18 Dec 2026 target preserved.

---

## Headline (honest)
All **feasible authorized engineering is complete and synthetically verified**; the Bright Data integration is reconciled to the exact dashboard-generated Google Shopping async contract and is **one founder step + one source-use confirmation from a live pilot**. **No live acquisition was dispatched** because two genuine conditions remain unmet: (a) the API key is not yet a backend secret (and must never be pasted into chat), and (b) §8 — Bright Data does not grant Google Shopping upstream rights, so the Google source-use must be confirmed before enabling. Nothing was charged; no free credits consumed.

## §2/§3/§4 — Contract reconciliation + credential + no-zone (applied, `mig_399`)
- **Exact contract:** dataset `gd_ltppk50q18kdw67omz`, `POST /datasets/v3/trigger` with `custom_output_fields=url,product_id,title,rating,reviews_count,delivery_price,item_price,total_price,currency,product_specifications,country,buying_options,brand`, `type=discover_new&discover_by=keyword&limit_per_input=50&notify=false&include_errors=true`, body `{"input":[{"keyword","country"}],"limit_per_input":50}`, Bearer auth; async `progress`→`snapshot?format=json`. Edge `brightdata-mi` reconciled to this exactly (two-phase `ecommerce.discover`→`ecommerce.poll`), deploy-ready, **not deployed**.
- **§4 no-zone resolved:** the datasets endpoint uses **no zone** (zone is only for the SERP `/request` endpoint). The edge's ecommerce path requires only `PULSE_BRIGHTDATA_API_KEY` + `PULSE_BRIGHTDATA_ECOMMERCE_DATASET_ID` (default `gd_ltppk50q18kdw67omz`).
- **Credential:** set **`PULSE_BRIGHTDATA_API_KEY`** as a **Supabase Edge Function secret** (Dashboard → Edge Functions → Secrets, or `supabase secrets set`). **Never paste it into chat, source, tracker, or docs.** Reused existing secret mechanism; no key received or stored by Claude.

## §5 — Credit protection & activation controls (applied)
`brightdata_acquisition` table (idempotency PK; `record_limit` CHECK ≤ 50; RLS on) + `fn_brightdata_acquisition_begin` enforce: emergency-stop (`fn_discovery_is_stopped`) → readiness (`live_calls_permitted`, fail-closed, checked **before** budget) → atomic market-scoped approved budget (`fn_provider_budget_try_consume 'BRIGHTDATA_ECOMMERCE'`) → idempotent claim (**no duplicate dispatch**; resumes existing). `limit_per_input=50` is hard-coded in the trigger (the budget meters calls; the record-credit cap is enforced at the provider via `limit_per_input` + ≤3 inputs ⇒ ≤150 records ⇒ ≤150 free credits). Poll path never re-triggers a still-processing snapshot. Not dispatched (readiness false + no budget opened + no credential).

## §6/§7 — Ingest reconciliation + evidence validation (`fn_brightdata_ecommerce_ingest` v2; selftest 10/10)
Reconciled to the Google Shopping `custom_output_fields` shape with the §7 safeguards, all synthetically verified (`fn_brightdata_integration_selftest` **10/10**, `provider_calls=0`, zero residue):
- **Exact-product matching** via required title tokens — different shoe-organizer designs/sizes/materials (e.g. a "shoe rack") are **excluded** as CLOSE_COMPARABLE, not counted as the product's sellers; no tokens ⇒ nothing exact ⇒ UNKNOWN (fail-safe).
- **Deduplicated observed seller counts** from `buying_options` (dedup on `lower(seller)`); **product count ≠ seller count**; **offers ≠ sellers**; **no double-counting** between top-level price and buying_options.
- **Local competitor price ranges** (local-currency offers only; GB=GBP/DE=EUR) + **observed delivery cost** where present.
- **reviews_count/rating = context only** — never sales, never standalone saturation proof.
- Incomplete/keyword-discover results → observed **FLOOR**, never proof of < 5 national sellers; **missing evidence = UNKNOWN, never zero competition**; unresolved variants never counted as exact matches.
- **Country/tenant isolation** preserved (persist path uses the unchanged `fn_pmc_evaluate`/`fn_evaluate_product_market` engine, `source='BRIGHTDATA_ECOMMERCE'`); **seller names/URLs are internal matching/dedup inputs, not customer-facing**.

## §8 — Commercial rights (the pivotal blocker)
Bright Data's derived-intelligence permission (ticket #764233) **does not grant Google Shopping upstream rights** ("Bright Data does not grant rights in third-party websites, search engines, data providers, or third-party content"). Google Shopping is a Google search surface. Therefore: **customer-facing display stays BLOCKED** (`display_cleared=false`), and **live acquisition is NOT enabled** until the founder confirms the Google Shopping source-use is permissible for the intended internal derived use. Bright Data must not be used to circumvent Google upstream restrictions. This is a founder/legal determination, not an engineering one — surfaced, not silently proceeded on.

## §9 — GOLD acceptance
Acceptance criteria inspected; **a successful three-market pilot would prove operational functionality but not the full original commercial acceptance of any gate.** **No GOLD checkbox changed.** GPD.08/10/11 remain **OPEN** (zero live evidence; the pilot was not dispatched). Bright Data's prepared contribution to **GPD.01** (rights reconciled vs primary source) and **GPD.22** (benchmark breadth) is recorded; neither closed.

## §10 — Completion report
| Item | Result |
|---|---|
| Records acquired per country (GB/DE/IE) | **0 / 0 / 0** — not dispatched (fail-closed) |
| Free credits consumed | **0** (of 5,000) |
| Cash expenditure | **$0** |
| Exact-product matches | none live (matching logic verified synthetically) |
| Distinct observed sellers | none live (dedup verified synthetically) |
| Local price ranges | none live (GBP/EUR mapping verified synthetically) |
| Evidence limitations | no live data; keyword-discover floor; UNKNOWN-not-zero; reviews≠sales; display blocked |
| Deployment & test results | `mig_399` applied; `fn_brightdata_integration_selftest` 10/10; edge reconciled to exact contract (deploy-ready, **not deployed**) |
| GOLD gates genuinely closed | **none** (GPD.08/10/11 OPEN; GPD.01/22 contribution noted) |
| Remaining external blockers | (1) set `PULSE_BRIGHTDATA_API_KEY` Supabase edge secret; (2) **confirm Google Shopping source-use** (§8); (3) authorise `provider_call_budget` (`fn_provider_budget_open 'BRIGHTDATA_ECOMMERCE'` per GB/DE/IE); (4) flip `fn_brightdata_integration_readiness` `live_calls_permitted`; (5) deploy `brightdata-mi` edge |

**Once (1)–(5) are satisfied**, the GB/DE/IE pilot on product `efca8b59` ("over door shoe organizer") runs through the backend — `ecommerce.discover` per market (one async trigger, ≤50 records each), then `ecommerce.poll` (≤64 min) → `fn_brightdata_ecommerce_ingest` (exact tokens e.g. `{shoe,organizer,door}`) → verify via `fn_product_competitor_evidence`. ≤150 records ⇒ ≤150 free credits ⇒ $0 cash. Country/tenant isolation and UNKNOWN-not-zero preserved.

**Restrictions honoured:** no Lovable credits (BE371 package stays pinned to 7 Dec); no DataForSEO/Kalodata/CJ/AliExpress engineering reopened; no subscription/upgrade/deposit; no chargeable request. **Records:** this report + Addendum 146 + launch-tracker 1.10/1.12/1.13 + Build Evidence row BE374. Next BE id: BE375.
