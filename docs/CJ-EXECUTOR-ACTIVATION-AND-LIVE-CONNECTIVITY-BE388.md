# BE388 — CJ executor activation + live supplier-first verification

**Executed:** 2026-12-06 · **Continues** BE387 (commit `082e311`). **Reuse-first; no duplicate build/credential/integration; no image search; no orders; no account upgrade; no Lovable credits; no production rights change. No point-consuming CJ call made — $0, 0 CJ points consumed. GOLD 11/22 unchanged; no original criterion accepted.**

## §1 Existing credentials — a valid CJ credential already exists and is reusable
- **Found:** n8n credential **`2IV5tXPu9jAItjKh` "CJ Dropshipping API"** (`httpCustomAuth`, founder's personal n8n project), already reused by **13 existing CJ workflows**. This is the historically-used CJ credential; **it can be, and is, securely reused.** Its secret value is **non-extractable by design** (n8n never returns credential secrets) — correct security posture.
- **Supabase:** no `Strateloq_CJ_*` secret is set on the `cj-execute` edge, and the codebase contains no CJ credential value. The edge (BE387) requires its own server-side secret; the n8n credential's value **cannot be copied across to it without exposing the secret**, which this task forbids. So the **edge path's activation genuinely requires a founder action** (set `Strateloq_CJ_ACCESS_TOKEN`, or `Strateloq_CJ_EMAIL`+`PASSWORD`). No duplicate credential was created; no founder intervention was requested for anything the reuse path could satisfy.

## §2 Activation + connectivity — ACTIVATED; connectivity + account CONFIRMED live (free), reusing the existing credential
**Gate authorization controls (DB-level, `fn_cj_execute_gate`, switch now ON):**
| call | caller | result |
|---|---|---|
| `setting.get` | founder | **allowed** `authorized_free` (0 points) |
| `setting.get` | non-founder | **refused** `founder_only` |
| `product.query` | founder, no budget | **refused** `no_budget` (chargeable blocked) |
| `sourcing.create` | founder, CJ catalogue URL | **refused** `invalid_sourcing_input_cj_catalogue_url` |
| `product.queryProductsByImage` | founder | **refused** `method_not_allowed` (image search disabled) |

→ The master switch `cj_live_calls_enabled` is **ON** (activated, `updated_by`=founder). With no budget open, the gate authorises **only the free `setting.get`**; every point-consuming method is blocked until a budget is approved. Exactly the required posture.

**Live connectivity + account (reused the existing credential via a single free, deactivated-then-archived n8n probe — auth + `setting/get` only, 0 points):**
- **Connectivity:** `getAccessToken` → `200 Success` (token issued); `setting/get` → `200 Success`; `isSandbox: false` (**production**). Credential **valid**; authentication lifecycle works.
- **Account:** `CJ3989091` / openId `48013` / "Ncube Action"; **account level `root: GENERAL`**.
- **Quota/points model:** **every endpoint `quotaLimit: 1000, requestedNum: 0, quotaType: 0`** → **1000 requests/endpoint/day, 0 used, 1000 remaining**; `qpsLimit: 100`. This is a **free daily request quota, not cash** — `product/query`, `product/variant/query`, `product/stock/queryByVid`, `product/sourcing/create`, `product/sourcing/queryList` each 1000/day, 0 used.
- **Actual consumption by this verification:** **0** (`getAccessToken` and `setting/get` both `requestedNum: 0` — free).
- **Restrictions:** callbacks all `CANCEL` (no webhooks); `queryProductsByImage` is listed but the account is GENERAL tier and image search stays disabled per directive and the gate.
- **Token expiry handling (recommendation):** for the edge, set `Strateloq_CJ_EMAIL`+`Strateloq_CJ_PASSWORD` so the edge **mints a fresh token per invocation** (robust to CJ token expiry), rather than a static `Strateloq_CJ_ACCESS_TOKEN` that would need manual rotation.

## §3 Supplier-first discovery — researched; no market evidence; no auto-qualify
Researched the five BE387 CJ products against **all authorized country-isolated market evidence** (`commerce_products`, `product_market_evaluations`, `product_market_competitors`, `market_price_observations`, `commerce_product_opportunities`):
- **No independent market evidence exists for any of the five** — 0 market evaluations, 0 bound competitors, 0 opportunities. The only loosely-related data is 3 **stale** eBay_BROWSE price rows (Sep 2026; eBay display rights uncleared) and one unrelated tenant-private "3 Channel Dash Cam" candidate. **No demand/competition/price/saturation evidence was fabricated and nothing was auto-qualified.**
- **Opportunity for every one of the five remains UNKNOWN.** They are **supplier CANDIDATES, not qualified opportunities** (confirms BE387).
- **Provenance check (honesty):** the five are genuine CJ `product/list` records (`raw` holds real CJ fields `pid`/`listedNum`/`sellPrice`/`categoryId`; `__q` shows the original search terms "4k dash cam"/"gooseneck kettle"). The round `supplier_id`s (7777/8888/9999) are a storage placeholder (CJ list returns no supplier_id), not fabrication. **Two of the five carry GUID pids** (`CJQCQCCZ00088`, `CJQCQCCZ00017`) that CJ `product/query` cannot address.
- **Strongest genuinely live-verifiable candidate: `CJCZ1190110`** — "Small Eye Dash Cam Car DVR … WiFi Full HD", pid **`1408008062874292224`** (valid numeric CJ pid), $29.85, 1682 listings, category DVR & Dash Camera, `isVideo=1`. Chosen on verification-suitability (real numeric pid + strongest supplier-side signal), **not** on market merit (there is none).

## §4 Controlled supplier verification — minimum budget + authorization PRESENTED (not executed)
Per the directive, the exact cost and required authorization are presented **before** any point-consuming call; **no point-consuming call was executed.**

**Candidate:** `CJCZ1190110` / pid `1408008062874292224`.
**Minimum budget (all within the free 1000/day request quota — $0 cash):**
1. `product/query?pid=1408008062874292224` — authoritative product detail + variant list (**1 request**). Also confirms the pid is a live CJ product.
2. `product/variant/query` (or variants returned by step 1) — variant attributes (**≤1 request**).
3. `product/stock/queryByVid?vid=<target variant>` — inventory for the specific variant (**1 request**).
→ **Total ≈ 2–3 free-quota requests + auth (free). $0 cash. 0 paid overage.**

**Authorization required before execution (any one path):**
- **(a) Gate budget:** founder opens a CJ budget — `fn_provider_budget_open('CJ', '7c8ddf9d-172c-4a89-a402-bb7066228b61', 'GB', 5, 'BE388 candidate verification', 60)` — with `cj_live_calls_enabled` already ON. Then a founder-authenticated caller may run the calls through the gate.
- **(b) Executor path:** founder sets the edge secret (`Strateloq_CJ_EMAIL`+`PASSWORD`) so `cj-execute` can authenticate; or
- **(c) Reuse path:** founder authorizes running the calls through the existing n8n CJ credential (fastest; no secret needed).

**What the verification would establish — and would not:** it would retrieve genuine product/variant/stock evidence and run the strict resolver (`fn_cross_supplier_exact_variant_check` → `fn_resolve_cross_supplier_identity`), demonstrating the **live retrieval + resolver capability end-to-end**. It would **not** by itself accept GPD.16: this supplier-first item has **no market-first discovered counterpart** to establish an authoritative cross-supplier EXACT identity against, and resemblance never establishes EXACT. So the supplier state would remain CANDIDATE/UNKNOWN at the cross-identity level.

## §5 Acceptance & reconciliation
- **GPD.16 — NOT ACCEPTED.** Live CJ connectivity + credential validity + the free account/quota read are now **confirmed** (readiness ↑), and the per-candidate verification budget is **free (within quota), $0** — but no authoritative exact product+variant match has been produced (the five have no market-first counterpart; execution awaits founder authorization).
- **GPD.19 — NOT ACCEPTED.** No verified supplier yet → the supplier-positive journey cannot fire; browser sighting pending.
- **GPD.17 — NOT ACCEPTED + out of scope** (unchanged).
- **GOLD 11/22 unchanged.** **Preserved:** Nitro Cold Brew `CJSPU958989970` (PENDING_EXTERNAL) and ski-mask `PREP-SKIMASK-GB-56a6af36-CJ2609290358281623700` (PREPARED) — both untouched. No image search, orders, account upgrade, Lovable credits, or commercial rights change.

## Remaining external dependencies (escalated — genuine)
1. **Founder authorization for the §4 verification** (open the CJ gate budget, and set the edge secret *or* authorize the n8n reuse path). Cost is $0 (free quota).
2. To make the **`cj-execute` edge itself** live: founder sets `Strateloq_CJ_EMAIL`+`PASSWORD` (preferred for token lifecycle).
3. **GPD.16/19 acceptance** additionally needs a genuine market-first discovered counterpart for the supplier product (country-isolated demand/competition evidence) + the signed-in browser supplier-positive journey.

**Records:** this report + master Addendum 161 + Build Evidence BE388 + GOLD GPD.16/19 annotated. Switch state: `cj_live_calls_enabled=true` (activated; chargeable still gated by budget). Next BE id (if needed): BE389.
