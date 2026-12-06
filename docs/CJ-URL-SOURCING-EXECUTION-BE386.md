# BE386 — CJ API-native URL-sourcing execution (attempted; BLOCKED on genuine access + input preconditions)

**Executed:** 2026-12-06 · **Continues** BE385 (endpoint confirmation), BE357 (prepared ski-mask request). **Execution attempt + preconditions verification — no CJ API call succeeded, no new build/integration/migration, no sourcing request submitted or duplicated, no image search, no upgrade, no order, no fabricated result, no matching weakened, $0. GOLD 11/22 unchanged; no original criterion advanced.**

> **Headline:** the official CJ URL-sourcing calls (`setting/get`, `sourcing/create`, `queryList`) **cannot be executed from this cloud session**, and the reused ski-mask request **fails the step-4 input precondition**. Genuine blockers are escalated; the prepared/pending request identifiers are preserved for founder-authorized execution and resume. **This BE is NOT marked complete on a submission — no submission occurred.**

## 1. Reuse state (BE357 request + BE385 mapping) — confirmed, not duplicated
- `cj_sourcing_requests` holds the two existing rows (no new row created):
  - **`PREP-SKIMASK-GB-56a6af36-CJ2609290358281623700`** — ski-mask, GB, status `PREPARED_NOT_SUBMITTED`, `founder_authorization=null`.
  - **`CJSPU958989970`** — Nitro Cold Brew Maker, US, status `PENDING_EXTERNAL_CJ_SOURCING` (founder-submitted via CJ dashboard; still pending at CJ).
- BE385 endpoint→function mapping reused unchanged (listV2/query/stock/queryByVid/sourcing lifecycle all exist; calls are founder-authorized-external; no CJ edge).

## 2–3. `setting/get` + cost/reuse — NOT executable from this session
`GET setting/get` (and all CJ endpoints) **could not be called**. Current probe (2026-12-06): `https://developers.cjdropshipping.com/api2.0/v1/setting/get` and `https://api.cjdropshipping.com/...` both return **`CONNECT tunnel failed, 403`** at the agent proxy (HTTP 000) — the environment **blocks CJ API hosts**. There is also **no in-session CJ credential/caller** (no CJ edge function; no CJ access token available here), so even an allowed host could not be authenticated. Therefore available points / account limits / tier **could not be established this session** (and are **not assumed**). Points cost and sourcing fees likewise cannot be read from CJ here; the authoritative source is the founder's authenticated CJ account.

## 4. Sourcing-input precondition — **FAILS for the ski-mask** (critical)
The input to `sourcing/create` must be the **original externally-discovered product URL**, not a CJ catalogue URL. Verified from stored data:
- Opportunity **`56a6af36`** (GB ski-mask): **`product_url = NULL`**, `identity_basis = platform_id`, `source_store = fastmoss` → **no original external product URL exists** for it.
- The only URL on file is the **CJ catalogue URL** (`cjdropshipping.com/product/2609290358281623700.html`) — using it as the sourcing input would be **circular/invalid** (URL-sourcing exists to *find* a CJ product from an external listing; the CJ product here is already identified).
- Across the entire catalogue, **only 2 of 333 opportunities carry any external URL** — the API URL-sourcing input is essentially **unavailable** for the current platform-id/title-based discovery set.
- Moreover, the ski-mask's remaining gap is **exact-variant verification, not product discovery** (BE357: product-level SAME_PRODUCT_IDENTITY already matched; variant unverified). The BE357 prepared item is a **sourcing-REVIEW** (founder submits an external listing via the CJ merchant portal for CJ to review), **not** an API `sourcing/create` input. API URL-sourcing does not address the ski-mask's actual blocker.

## 5–6. `sourcing/create` + `queryList` — NOT executed
Not executed. Blocked by (2) the CJ API being unreachable + no in-session credential, (4) no valid external sourcing-input URL for the ski-mask, and the absence of a founder-approved points budget (step 5 is explicitly conditional on it). **No request was submitted; no API-native sourcing identifier was created; no polling occurred.** No duplicate request was made.

## 7–8. Result retrieval / ingest / strict resolver — N/A (no result)
No CJ result was returned (no call made), so there is nothing to verify (PID/SPU/variant/SKU/specs/URL/price/stock/shipping) or ingest. The strict resolver was **not** run on any new evidence, and matching criteria were **not** weakened to manufacture a result. Existing supplier/identity selftests remain green (BE385: cross_supplier_identity 13/13, exact_variant 11/11, sourcing_link_readiness 4/4, identity_confirmation 8/8, supplier_state 5/5) — unchanged, no code touched.

## 9. Frontend — nothing to verify / nothing new to pin
No new supplier evidence was produced, so there is no new FE consumption to verify this cycle and no new Lovable change to pin beyond the existing 7-Dec items. The ski-mask customer surface remains `SUPPLIER_UNKNOWN` / `view_supplier_allowed=false` (BE352/BE357), which is correct.

## 10. GOLD reconciliation — no change
- **GPD.16 — NOT ACCEPTED** (unchanged). No genuine CJ evidence obtained; the exact-variant gap is unresolved. The dependency is refined: executing the API URL-sourcing pathway requires (a) a valid **external** product URL (the ski-mask has none) and (b) a callable, authenticated, budgeted CJ path — neither available in this session.
- **GPD.19 — NOT ACCEPTED** (unchanged). No verified supplier → supplier-positive journey cannot fire; browser sighting pending.
- **GPD.17 — NOT ACCEPTED + out of current launch scope** (unchanged).
- **GOLD 11/22 unchanged; historical acceptances preserved.**

## Genuine blockers (escalated) & exact next action (founder-authorized)
**Blockers:** (1) **CJ API hosts network-blocked** from this session (403 at proxy, current) + **no in-session CJ credential/caller** (building one is a restricted new integration); (2) **no external sourcing-input URL** for the ski-mask (step-4 fail; only 2/333 opportunities have any external URL); (3) the ski-mask's real gap is **variant verification**, which the API URL-sourcing pathway does not address; (4) **no founder-approved points budget** provided.

**Exact next action (via the founder's authenticated CJ access — the established "founder-authorized external access + ingest" pattern):**
1. **`setting/get`** — founder runs it from their CJ account to establish available points / limits / account info (free); relay the result for recording (do not assume tier).
2. **Ski-mask (GPD.16 variant gap):** founder submits the **external listing via the CJ merchant portal sourcing REVIEW** (BE357 prepared ticket) — not API `sourcing/create` (no external URL; already product-matched). On CJ's exact-variant confirmation, record via `fn_record_supplier_identity_confirmation` → strict resolver → EXACT (then GPD.16 can be reconsidered on genuine evidence).
3. **API URL-sourcing (`sourcing/create`):** applicable only to an opportunity that has a **genuine external product URL** and no known CJ match — not the ski-mask. If/when such a candidate + an approved points budget exist, the founder runs one controlled `sourcing/create` from their CJ access, relays the API-native `sourceId` + `queryList` result for ingestion.
4. **Pending request `CJSPU958989970`:** preserved; when CJ completes it (dashboard), relay the result to resume/ingest the **same** request (no re-submission).

**Records:** this report + master-doc Addendum 159 + Build Evidence BE386 + GOLD GPD.16 annotated in place (status unchanged). Request identifiers preserved (`PREP-SKIMASK-GB-…`, `CJSPU958989970`). No duplicate build/integration/migration/sourcing request; isolation + founder-only controls preserved. Next BE id (if needed): BE387.
