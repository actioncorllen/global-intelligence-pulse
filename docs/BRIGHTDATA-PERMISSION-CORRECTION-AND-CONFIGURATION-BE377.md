# BE377 — Correct BE375/BE376 permission interpretation & complete Bright Data configuration

**Executed:** 2026-12-02 · **Continues** BE375 (`cc6cc2c`) + BE376 (`0c69853`). **This is the single consolidated corrective record** for BE375/BE376, preserving those reports and adding this correction (no deletion). **GOLD 11/22 unchanged; no GPD gate marked DONE.** No Lovable credits; no paid subscription; 7 Dec FE package + 18 Dec target preserved.

---

## §1 — Corrected permission interpretation (the founder's correction, accepted)
BE375/BE376 over-extended Bright Data's Order-Form requirement into a blanket "legally blocked" conclusion. That was wrong. Per ticket #764233 (Alp Baruch, 2026-12-01), the described derived-intelligence SaaS use case — internal processing to produce country-specific product intelligence; derived research (aggregated seller counts, competitive price ranges, market observations, trends) shown to authenticated paying subscribers across 18 markets; no raw-dataset resale/bulk/redistribution; no unauthorized media reuse — is **"generally permissible."** The Order-Form requirement attaches **only** to displaying/commercialising **raw or near-raw** outputs, snippets, excerpts, search results, datasets or source content to end users. **Strateloq does not do that**, so the requirement does not extend to its independently-derived intelligence. **A third-party-rights disclaimer is not itself proof an activity is prohibited. Equally, this is not an unrestricted grant of Google rights.**

**Separately recorded status:**
| Item | Status |
|---|---|
| Provider permission for the derived-intelligence use case | **Received in principle** (#764233) |
| Raw / near-raw redistribution | **Prohibited** under Strateloq's current scope (and not done) |
| Independently-derived data retention | **Conditionally permitted** |
| Third-party source restrictions | **Applicable**, subject to source-specific assessment |
| Google-Shopping-specific permission | **Not expressly established** by the provider response |

## §2 — Corrections applied to the records (history preserved)
- **Rights evidence** (`catalogue_source_rights.BRIGHTDATA.note`): appended the BE377 reconciliation; flags unchanged and correct — `analyse_cleared=true`, `display_derived_cleared=true` (derived display permitted in principle), `display_cleared=false` (customer publication gated).
- **Readiness** (`fn_brightdata_integration_readiness` v3, mig_400): `source_specific_restrictions` now states `third_party_content_rights = not_granted_by_brightdata_disclaimer_is_not_itself_a_prohibition` and `google_shopping_specific_permission = not_expressly_established … internal_use_not_thereby_prohibited`.
- **Master doc** Addendum 149 and **tracker** 1.10/1.12/1.13: corrected from "legally blocked / requires counsel determination" to the §1 position. BE375 ("pilot blocked") and BE376 ("DataForSEO Merchant retraction") reports are retained unchanged as history; this record supersedes their over-broad conclusion. The BE376 finding that **DataForSEO Merchant is not independently Google-cleared** stands and is honoured (not treated as Google-cleared).

## §3 — Unnecessary redirection stopped (honoured)
Did **not**: replace Google Shopping with Amazon/Walmart; purchase a licensed dataset; request an enterprise agreement merely because of paying subscribers; repeat the original commercial-use enquiry; reopen BE372–BE374 engineering; treat DataForSEO Merchant as independently Google-cleared; or commission another broad provider assessment. Completed the **existing** Bright Data integration within its permitted scope.

## §4 — Technical configuration completed (reused mig_399 + the prepared edge)
- **mig_400** (prod version `20261202160000`): `fn_brightdata_integration_readiness` → **v3, data-driven**. `live_calls_permitted = discovery_orchestration_control.brightdata_live_calls_enabled AND NOT emergency_stop` (previously hard-coded false, so no live call was ever possible). Added the `brightdata_live_calls_enabled` flag (default false; armed/disarmed deliberately; emergency_stop overrides). **Live-call gate (internal acquisition) is separated from customer publication** (`display_cleared=false` keeps publication gated). Fail-closed by default. `fn_brightdata_integration_selftest` **10/10, provider_calls=0** (no regression).
- **Edge `brightdata-mi`** (deployed, v2): (a) `limit_per_input` now honours the acquisition's approved `record_limit` (was hard-coded 50) so a ≤5-record cap is enforceable; (b) **root-caused the credential gap** — the API key is saved under the **Strateloq-branded name `Strateloq_BRIGHTDATA_API_KEY`** (the rebrand), not `PULSE_BRIGHTDATA_API_KEY`; the edge now reads `Strateloq_*` with the `PULSE_*` name as fallback. Verified via a names-only diagnostic (no secret value exposed; diagnostic then retired).
- **No credential value was ever read or exposed.**

## §5 — Permission determination for the limited internal test + no-overage + execution
**Determination (source-specific, not a generic disclaimer):** the limited internal technical test (Over Door Shoe Organizer, GB, ≤5 records, free credits, not published) is **permitted**. (a) Bright Data (the provider supplying the data and the free credits) permits it — it is the Scraper API's intended internal-processing use, not raw end-user display. (b) No concrete Google provision prohibits **this specific internal activity** by Strateloq (which receives vendor-collected data and processes it internally; the disclaimer shifts risk, it does not prohibit). (c) Google-Shopping-specific permission for **customer publication** remains not expressly established → publication stays gated. **No concrete restriction prevents the internal test; no #764233 re-enquiry is warranted** (it would repeat an answered question).

**No paid overage possible:** `record_limit=5` → `limit_per_input=5`; one input; `provider_call_budget` GB `max_calls=1`; free tier (5,000 credits, card not required). Technical cap ⇒ ≤5 records ⇒ ≤5 free credits ⇒ **$0**.

**Execution (actual):** armed the flag + opened a GB budget (max 1) → dispatched via the backend. First attempt correctly **fail-closed** (`no_credentials_fail_closed`) on the old secret name — **0 provider calls, 0 credits, $0** — which surfaced the Strateloq-name mismatch (fixed, §4). Re-dispatched (idempotency key `be377-gb-test-5b`): **live Bright Data call succeeded**, snapshot `sd_mx5ifgi71b05e9drb0`, status **TRIGGERED**; poll path verified (`running`). The dataset is async (~64 min). **Ingest (exact-product match + seller dedup + local price range, derived-only, not published) + verification via `fn_product_competitor_evidence` + final record/credit counts are completed on the next poll and appended below. Expected ≤5 records / ≤5 free credits / $0.** No duplicate dispatch (idempotency enforced); no automatic retries.

## §6 — Safeguards preserved
Country/tenant isolation; exact-product identity matching; distinct-seller dedup; local competitor price ranges; UNKNOWN-not-fabricated-zero; reviews≠sales; no individual seller records to subscribers; no raw downloads/redistribution; no unauthorized media; emergency-stop + atomic budget intact; **customer publication blocked** (`display_cleared=false`). Only independently-derived intelligence is eligible for eventual subscriber display, subject to applicable source permissions.

## §7 — Completion & remaining
GOLD 11/22 unchanged; **GPD.08/10/11 remain OPEN** (acceptance needs the live evidence + verification now in flight; a successful pilot proves operational function, not full commercial acceptance). **Records:** this consolidated report + master-doc Addendum 149 + rights-evidence note + tracker 1.10/1.12/1.13 + Build Evidence row BE377 (Build Evidence + final counts written after ingest). **Remaining activation for customer-facing use:** Google-Shopping-specific publication permission (unchanged; not pursued now per directive) before `display_cleared` could ever flip; raw/near-raw display would additionally need an Order Form (not intended). Next BE id: BE378. 18 Dec 2026 target preserved.

**Live-test completion (appended after ingest):** _pending next poll of snapshot `sd_mx5ifgi71b05e9drb0`._
