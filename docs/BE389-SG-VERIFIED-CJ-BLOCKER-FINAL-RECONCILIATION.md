# BE389 — Singapore verified; cross-market comparison; CJ live-execution access blocker; final trial reconciliation

**Executed:** 2026-12-08 · Singapore verified from production records (no new provider call, $0). Cross-market comparison + commercial cost/value reconciled from stored records. **The authorized CJ supplier-verification trial could NOT be executed from this automation session** — a genuine, code-proven access/permission blocker (escalated, not worked around; nothing fabricated). CJ master switch left OFF (fail-closed); no CJ budget opened; $0. BE389 stays OPEN.

## 1. Singapore run — verified genuine

| # | Item | Result |
|---|---|---|
| 1 | Request / timestamps / country | `115d9662-f404-46eb-90b1-be20db6ae48f` · created 16:51:41Z · completed 16:51:43Z · market **SG** |
| 2 | Lifecycle / outcome | **SETTLED**, `provider_outcome=SUCCESS` |
| 3 | Genuine Kalodata call | **YES — 1 real** `tiktok/product/rank` (page 2, 10 items) |
| 4 | Retrieved / new / dup | 10 / **10 new** / 0 dup (counter matches persistence) |
| 5 | Discovery credit | **2 → 1** (RESERVE −1, SETTLE "success new=10") |
| 6 | SG provider budget | 2/2 (same double-consume = 1 real call) |
| 7 | Persistence + Explorer | **10/10 persisted + Explorer-visible** (each 1 `COMMERCE_PRODUCT_NATIVE` signal) |
| 8 | Country isolation | **Clean** — the SG run added 10 rows to SG only, 0 to GB/US/IT; all SG rows market=SG, currency=SGD |
| 9 | Usefulness (honest) | SG skews **branded electronics/beauty**: Samsung Z Fold 8 (SGD 2251), Lenovo IdeaPad (1185), Sony WH-1000XM6 (349), branded beauty/jewellery/supplements. Only **Fu Embroidery Shorts** (SGD 36) is generic-sourceable. Weakest market for dropship sourcing. |
| 10 | Errors | None; settlement complete |

## 2. Cumulative reconciliation — UK + US + Italy + Singapore (corrected)

| Market | Request | Real Kalodata calls | Retrieved | New | Duplicates | Credit |
|---|---|---|---|---|---|---|
| GB | `3a2f59f3` | 1 | 10 | 8 | 2 | −1 |
| US | `201ed730` | 1 | 10 | 10 | 0 | −1 |
| IT | `09759852` | 1 | 10 | 9 | 1 | −1 |
| SG | `115d9662` | 1 | 10 | 10 | 0 | −1 |
| **Total** | 4 SETTLED | **4** | **40** | **37** | **3** | **−4** |

All 37 new products persisted under the founder tenant, Explorer-visible, country-isolated. Discovery-credit balance **5 → 1**.

## 3. Actual provider consumption at trial close

| Provider | Real calls | Est. / confirmed consumption | Cash |
|---|---|---|---|
| **Kalodata** | **4 real** (GB/US/IT/SG, 1 page each) | **~0.4 credit** estimated (4 × ~0.1/page); confirmed from authoritative records = 4 page-calls; exact provider-credit delta is server-owned (free balance reader is service_role/nonce-gated, unreachable from this session; **no chargeable call made**) | **$0** (prepaid) |
| **CJ** | **0** | master switch OFF; budget not opened | **$0** |
| DataForSEO | 0 | disabled | $0 |
| Bright Data | 0 | disabled | $0 |
| Lovable | 0 | — | $0 |

Authorized Kalodata limit ≤6 real calls / ≤0.6 credit → **4 used, ≤2 remaining (~0.2 credit)**. **Total trial cash: $0.** Founder discovery-credit balance = 1.

## 4. Cross-market comparison (country-isolated; evidence NOT combined)

Computed from the 37 discovered products. Per-market generic-sourceable fraction (branded + aggregate/PR items excluded):

| Market | New | Generic-sourceable | % sourceable | Character | Price band (unit, excl. aggregate artifacts) |
|---|---|---|---|---|---|
| **US** | 10 | **5** | **50%** | crafts / home / novelty + branded apparel | lowest-cost generics ($10–$159) |
| **IT** | 9 | 3 | 33% | branded fashion/beauty + some generic homeware | €2.84–€89.78 |
| **GB** | 8 | 2 | 25% | seasonal gifting + appliances | £6–£119 |
| **SG** | 10 | 1 | 10% | branded consumer electronics + beauty + jewellery | SGD 36–2251 (mostly branded) |

**Honest cross-market findings (each market stands alone):**
- **US is materially the richest market for generic-sourceable dropship candidates** (50% vs 10% for SG). SG's TikTok-Shop demand is dominated by branded electronics/beauty that fail the generic-only sourcing gate.
- **Price artifacts:** several high "prices" are aggregate/GMV or PR/bundle listings, not unit retail prices (US "Bundle" $678, US "Advent PR Box" $487, SG "Angeline" SGD 975, SG "Super Surprise Bundle" SGD 289, IT "Lady Christmas Box"). These are excluded from unit-price reasoning.
- **Multi-market presence is NOT treated as combined demand:** the 3D puffy-paint-pen product appears in both US ($10.12) and IT (€13.83); these remain **two separate country observations**. Multi-market presence alone is recorded as a lead, not as elevated demand or profitability.

## 5. CJ supplier verification — GENUINE ACCESS BLOCKER (code-proven; nothing fabricated)

**The authorized CJ trial (≤15 requests / ≤150 points / $0) could not be executed from this automation session.** This is not a re-authorization request (the trial is approved) — it is the genuine access/permission blocker the directive says to escalate. Evidence from the deployed code (not inference):

1. **The only sanctioned CJ execution path is the `cj-execute` edge** (BE387). The DataForSEO credential is decommissioned and the architecture moved to budget-enforced edge executors; an n8n search for CJ/supplier/sourcing workflows returns **0** — there is no n8n CJ path.
2. **`cj-execute` requires a founder-authenticated USER JWT.** The edge derives `callerUid` from the caller's `Authorization` header via `auth.getUser()` and returns **401 `unauthenticated`** when there is no user; `fn_cj_execute_gate` then enforces **founder-only** (`fn_is_founder_uid(p_caller)`). A service-role key resolves to **no user** → 401, so service-role does not work either.
3. **This session cannot obtain a founder user JWT** (no founder password/session; the JWT secret is not exposed; the Supabase MCP provides a management token + the publishable/anon key only, not a user token).
4. **There is no server-side CJ dispatch RPC** (unlike Kalodata's `fn_discovery_refresh_fire`, which mints a nonce and calls its edge server-side). The CJ HTTP call exists only inside the founder-JWT-gated edge.
5. **There is no founder-facing CJ action in the workspace** (0 FE references to `cj-execute`) — so, unlike Kalodata, the founder cannot trigger it from the production UI either.

The historical Dec-6 CJ calls (`cj_execution_audit`, caller = founder uid) were made from a **founder-authenticated context**, which this automation session does not have.

**Within-authority resolution attempts (all correctly refused / unavailable):** reuse n8n (none); reuse a dispatch RPC (none); reuse cached CJ evidence for the candidates (none — they are brand-new today). I did **not** weaken the gate, build a new executor, expose any secret, or fabricate supplier data.

**CJ controls after this step:** `cj_live_calls_enabled` remains **OFF** (fail-closed); **no CJ `provider_call_budget` opened**; 0 CJ points; $0. Opening the budget/switch would be meaningless without an executable caller, so nothing was opened.

### Prepared CJ shortlist (ready the moment a founder-authenticated path exists)

3 strongest genuinely-sourceable candidates, **per-market, evidence isolated**:

| # | Candidate | Market | CJ plan (≤5 calls each) |
|---|---|---|---|
| 1 | 3D Popcorn Puffy-Paint Pens / DIY 3D art set | **US** ($10.12) | `product.query` (identity) → `stock.query_by_vid` (variant/stock) → `freight.calculate` (US shipping/time); official URL via `fn_resolve_cj_product_url` |
| 2 | Bottle-Top Wine Drinking Attachment / Magnetic Stemware | **US** ($20.02) | same 3-call sequence (US) |
| 3 | Heated Wireless USB Meal Container 7200mAh | **IT** (€26.59) | same 3-call sequence (IT) |

(No image-search. Exact identity required before any economics — similar ≠ exact; profitability only if evidence sufficient. ~9 calls total, well within ≤15 / ≤150 points.)

## 6. Remaining acceptance activities (within authority)

- **Country comparison** — ✅ delivered above (country-isolated).
- **Problem-to-Product research & monitoring cycle** — engines present (`fn_market_comparison` / `fn_own_market_comparison`, `fn_monitor_saved_products`, `fn_reliability_monitor`, `fn_problem_cluster_link_product`) and reachable without provider calls, but they operate on **saved** products / problem clusters; the trial's 37 items are unsaved research candidates. A meaningful P2P journey + monitoring cycle needs the founder to Save ≥1 candidate (then the monitor + comparison run evidence-based, no new provider call). Recorded as reachable-pending-save, not blocked.
- **Commercial cost/value** — ✅ §3 + below.

## 7. Commercial cost / value assessment (honest)

- **Cost:** $0 cash; ~0.4 prepaid Kalodata credit; 4 real provider calls; 4 discovery credits. No CJ/DataForSEO/Bright Data/Lovable spend.
- **Value produced:** the founder-initiated discovery pipeline works **end-to-end in 4 markets** (reserve→authorize→fire→settle→ingest→Explorer), producing **37 genuine, country-isolated product-attention candidates**, and a real commercial insight — **generic-sourceable yield varies 50% (US) → 10% (SG)**, so US is the priority sourcing market and SG is weak for dropship.
- **Value NOT yet produced:** **no supplier verification** (CJ blocked) → no landed cost, no margin, **PROFITABILITY_UNKNOWN for all 37**. The trial has validated the **discovery** half and the **cost metering** (with the Unit 3.10 caveats); it has **not** yet produced a commercially-validated sourced winner or a pricing input. That depends on the CJ access blocker being resolved.

## 8. Remaining acceptance gaps

1. **CJ supplier verification** — blocked on founder-authenticated execution path (§5). This is the pivotal gap.
2. **Profitability / pricing inputs** — depend on (1).
3. **P2P journey + monitoring cycle** — need ≥1 saved candidate (founder action), then runnable evidence-based.

## 9. Controls & status

- CJ live **OFF**; no CJ budget opened; DataForSEO/Bright Data disabled; Kalodata single-active budget (SG, now exhausted); prepaid only; **$0 cash**; country + tenant isolation verified; nothing fabricated; no gate weakened; no new build; no Lovable spend.
- Unit 3.10 keeps the three corrections (double budget-consume; unified metering coverage; IT ingestion counter). AWD.01 remains pinned. No duplicate tracker units.
- Records: this report + master Addendum 192 + Build Evidence row `BE389-SG-CJ-FINAL`.
- **BE389 stays OPEN** pending the CJ access-blocker resolution + founder review of the complete trial. BE390 not started.
