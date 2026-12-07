# BE369 — Subscription Commercial Readiness & Pricing Reconciliation

**Executed:** 2026-12-07 · Read-only reconciliation + pricing presentation for founder approval. **No engineering, no frontend build, no Lovable credits, no Stripe writes, no activation, no pilot/checkout change, no provider spend, no live charge.** GOLD 11/22 unchanged; Built 38/49, Done 19/49 (per BE371 closeout). BE389 not started.

---

## 1. Reconciled billing configuration (production `nxaunmyihhjixxxljcqt`, read-only)

Four plans configured in `billing_plan`; **all `active=false`** (fail-closed — every checkout currently returns `unknown_or_inactive_plan`). All EUR, monthly, `trial_days=0`.

| plan_code | Display name | Configured price | pilot_only | active | Stripe test price | Stripe LIVE price |
|---|---|---|---|---|---|---|
| `ecommerce_monthly` | Product Discovery — Monthly | **€0.00** | false | false | — | — |
| `strateloq_starter` | Strateloq Starter | **€29.00** | true | false | — | — |
| `strateloq_growth` | Strateloq Growth | **€59.00** | true | false | `price_1UbTtvLJ…` (test) | `price_1UbVC0Pp…` (live) ✓ |
| `strateloq_pro` | Strateloq Pro | **€119.00** | true | false | — | — |

**These are CONFIGURED DRAFT prices, not founder-approved commercial prices.** They were seeded during earlier billing work (BE349/350/351); no founder pricing decision is on record. Nothing is sold until the founder approves and a plan is activated.

### Feature allowances (`plan_feature_allowance`, per month)

| Feature (label) | Provider / nature | €0 Discovery | Starter €29 | Growth €59 | Pro €119 |
|---|---|---|---|---|---|
| `research_actions` — Fresh product research actions | **DataForSEO / Bright Data / Kalodata (paid provider calls)** | 100 | 30 | 100 | 250 |
| `tracked_products` — Tracked products (concurrent) | Monitoring re-checks (recurring provider cost) | 75 | 20 | 75 | 200 |
| `problem_journeys` — Problem-to-Product journeys | Internal engine (low direct cost) | 5 | 0 | 5 | 20 |
| `product_images` — Product image requests | **⚠ Creative Studio / Gemini — FOUNDER-ONLY** | 0 | 30 | 100 | 250 |
| `video_metadata` — Video metadata requests | ⚠ TikTok/Kalodata — social data **not licensed/launched** | 0 | 10 | 40 | 120 |

### Entitlements & pilot

- `account_entitlement`: **4 COMP** on `ecommerce_monthly` (founder/test complimentary), **0 paid**.
- `billing_pilot_state.pilot_active = true` (public checkout CLOSED); `billing_pilot_allowlist` = **1** (`cleantechbusiness@gmail.com`, founder-only Growth pilot).
- Checkout gate (`fn_billing_create_checkout_intent` + `fn_billing_checkout_gate_selftest` 6/6): fail-closed layering `unauthenticated → unknown_or_inactive_plan → comp_member_no_checkout → pilot_not_open → already_active → ok`. STABLE/read-only (no Stripe call from the intent fn).

### ⚠ Three discrepancies to resolve in the pricing decision (config, not engineering)

1. **`product_images` is a founder-only capability.** Commercial Creative Studio / image generation is founder-gated (BE346/BE350/BE368) and rights-gated (no cleared references). Listing 30/100/250 "product image requests" as a **paying-subscriber benefit would be misleading** — a subscriber hits the founder-only gate and gets nothing. → Recommend **set `product_images = 0`** for all subscriber plans (exclude from marketed benefits) until a rights-cleared, subscriber-available image capability exists.
2. **`video_metadata` depends on unlicensed social data.** TikTok/Kalodata social signals are optional and **not launched** (GPD.07/09 OPEN; licensing unresolved). → Recommend **hold at 0** (or label "optional, subject to licensing") until cleared.
3. **Free/COMP tier out-allowances paid Starter.** `ecommerce_monthly` (€0) grants 100 `research_actions` + 75 `tracked_products`, while Starter (€29) grants only 30 + 20. `ecommerce_monthly` is really the **COMP tier** for founder/test accounts, not a public free plan. → Decide whether it stays COMP-only (recommended) or is retired before launch.

---

## 2. Launch pricing — consolidated table for founder approval

**Scope reminder:** Strateloq launches as a **Product Discovery & ecommerce research** SaaS. Subscriber benefits = country-isolated Product Discovery, market intelligence (demand/competition/pricing/saturation with honest UNKNOWN), supplier research references (where verified), Problem-to-Product, Save/Compare/Monitor + alerts, metered fresh research. **Store creation, campaign execution and commercial Creative Studio are FOUNDER-ONLY and are NOT subscriber benefits.**

Recommended research-only shape (founder to confirm names, prices, allowances):

| | Starter | Growth *(reuse live Stripe price)* | Pro |
|---|---|---|---|
| Suggested price (confirm) | €29 / mo | **€59 / mo** | €119 / mo |
| Fresh research actions | 30 | 100 | 250 |
| Tracked products (monitor) | 20 | 75 | 200 |
| Problem-to-Product journeys | 5 *(raise from 0)* | 10 | 20 |
| Product image requests | **0** (founder-only) | **0** (founder-only) | **0** (founder-only) |
| Video metadata | **0** until licensed | **0** until licensed | **0** until licensed |
| Store / campaigns / Creative Studio | ✗ founder-only | ✗ founder-only | ✗ founder-only |

**Evidence-limitation disclosures that must accompany any plan at launch:** sales/GMV = UNKNOWN by design; competitor/seller/price/saturation signals are observed-not-census and rights-gated per market; exact supplier economics = UNKNOWN until verified; advertising intelligence optional/not guaranteed. (These are the standing GOLD/GPD limitations, unchanged.)

*The suggested figures mirror the existing configured drafts minus the founder-only/unlicensed line items; the founder sets the final commercial prices and allowances.*

---

## 3. Stripe readiness (read-only; account `acct_1UXqxcPpGrdXlAmD` "Strateloq Technologies")

- **Growth — VALID & REUSABLE (live):** product `prod_VckhPLCZ1nrUq1` "Strateloq Growth" (active) · price `price_1UbVC0PpGrdXlAmDDL3doMLV` (active, livemode, **€59.00/mo recurring, licensed**). Already recorded in `billing_plan.provider_price_id_live`. **Reuse — do not recreate.**
- **Starter (€29), Pro (€119), Product Discovery €0:** **no Stripe product/price exists.** Each approved plan among these needs **one new Stripe product + price created once** (no duplicates). A €0 plan cannot use Stripe checkout (zero-amount) — keep it COMP-only.
- ⚠ The Growth live price has `tax_behavior = unspecified`. Set tax behavior (inclusive/exclusive) consistent with the Revenue/VAT decision **before** any live charge.
- Test-mode context is not exposed to this session; the test price ref is immaterial to live launch.

**Exactly which approved plans need new Stripe objects:** whichever of Starter / Pro (and any renamed single Discovery plan) the founder approves. Growth needs none. **No Stripe objects created in this task.**

---

## 4. Legal & tax dependencies — PRESERVED (commercial activation stays BLOCKED)

Unchanged and NOT assumed complete (units 4.09 / 4.10):
- **CRO** business-name registration (RBN1 draft 10850668; GNIB documentation alternative unresolved; enquiry sent 5 Dec).
- **Revenue** registration + VAT/OSS treatment for SaaS subscriptions; applicable self-employment/LMA5(b) obligations.
- **Legal docs:** SaaS terms, privacy, cancellation/refund, auto-renewal, Stripe processing disclosure.
- **Supplier/source permissions:** DataForSEO derived-data (GPD.01), CJ supplier/display, eBay (BE383 ambiguous — counsel), Bright Data (#764233). Source-display rights remain FALSE.
- Stripe Tax / price `tax_behavior` not yet configured.

Commercial activation remains blocked until these are verified and the founder explicitly authorizes activation.

---

## 5. Controlled pilot payment acceptance sequence (run ONLY after founder pricing approval + plan activation + legal/tax clearance + explicit charge authorization)

Non-chargeable steps are already green via selftests; the chargeable segment (4→7) must not run until the founder authorizes a live charge.

**Founder prerequisites (no code):** approve plan(s) + price(s); create live Stripe product/price for any NEW approved plan (reuse Growth's); record `provider_price_id_live`; set chosen `billing_plan.active=true` + server-set `checkout_open=true`; keep pilot allowlisted (or set `pilot_active=false` for public — not recommended at pilot); set Stripe price `tax_behavior`; legal/tax signoff.

1. **Invitation** — issue a founding-member invitation; confirm no self-provision *(non-chargeable)*.
2. **Activation** — pilot account accepts + signs in; Product Discovery OPEN *(non-chargeable)*.
3. **Plan selection** — `/workspace/plans` shows the active plan button enabled (checkout_open=true) *(non-chargeable)*.
4. **Checkout** — Subscribe → `billing-checkout` returns a validated `checkout.stripe.com` URL *(CHARGEABLE — founder authorization required)*.
5. **Payment** — complete payment on Stripe hosted checkout *(chargeable)*.
6. **Webhook** — `billing-webhook` receives `checkout.session.completed`/`invoice.paid`; `psp_webhook_event` dedup + `fn_billing_apply_event` *(chargeable-flow verify)*.
7. **Entitlement** — `account_entitlement` → ACTIVE (source PROVIDER); `/workspace/plans` shows active + renewal date.
8. **Discovery access** — paying member has full Discovery/Research/Compare/Save/Monitor *(non-chargeable)*.
9. **Founder-only denial** — same member denied every store/creative/campaign route (server `fn_founder_only_access_matrix_selftest` 10/10 + deployed FE hide) *(non-chargeable)*.
10. **Cancellation / expiry** — via `billing-portal`, cancel at period end → expiry blocks access (`fn_entitlement_active`) *(a live portal pass completes acceptance; closes unit 4.13)*.

---

## 6. Exact remaining commercial decisions (founder)

1. **Approve final plan set, names, monthly prices, and per-feature allowances** (§2) — including the three flagged config fixes (product_images→0, video_metadata→0/hold, €0 COMP-only).
2. For each NEW approved plan (Starter/Pro/any renamed Discovery plan): authorize creating **one** Stripe product+price (Growth reuses the existing live price).
3. Set Stripe price `tax_behavior` per the Revenue/VAT decision.
4. Complete + verify legal/tax (units 4.09/4.10) and record source/supplier permissions.
5. Authorize the first live charge + run §5 steps 4→7 with the pilot account (closes unit 4.13).

**After founder pricing approval,** the only backend action is a config update (set approved allowances + `provider_price_id_live` + `active`/`checkout_open`) — **no engineering or frontend build** (the engine + Plans/Subscription FE + founder-only restrictions are already deployed and founder-accepted).

---

## Records & safety

- Records: this report + master Addendum 179 + Build Evidence row `BE369-COMMERCIAL` + Launch Unit Tracker 4.07 next-action/date annotation (no DONE flip; GOLD 11/22 preserved).
- **No Lovable credits, no frontend build, no billing architecture work, no provider spend, no live charge, no activation, no checkout/pilot change, no Stripe object created.** Founder + subscriber restrictions preserved.
- **Awaiting founder pricing approval before any live Stripe configuration.** BE389 / unrelated development not started.
