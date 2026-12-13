# Strateloq — Commercial Operating-Cost Scenarios (Assignment E §8)

**Prepared:** 2026-12-13 · **Author:** Claude (Opus 4.8) · Low / Expected / High per driver, grounded in
*actual* entitlements and cache reuse. **Prepaid provider credits are distinguished from cash.** The
DataForSEO pilot ceiling is **NOT** treated as a permanent commercial cost. Genuinely-missing invoice
figures are flagged `‹NEEDS INVOICE›` — these are the only numbers not derivable from in-system evidence.

---

## 1. Cost drivers and what is actually known

| Driver | Nature | Known figure (in-system) | Missing (needs invoice) |
|---|---|---|---|
| **Kalodata discovery** | Prepaid credits | Pilot: 9 shared credits/mo baseline + **0.3 × subscriber** *(assumption, NOT measured usage)*; pilot balance 12.4, 0.3 est spent to date | ‹NEEDS INVOICE›: Kalodata **plan tier $/mo** and **credits included per cycle** |
| **PricesAPI** | Prepaid credits → plan | Trial: 168 AUTOMATION credits (prepaid), expires 2026-12-18; provider free balance 2,731. PA.12 recommended **$49/mo** plan. search 2cr/product-w-offers, snapshot 1cr, history 1cr/day, limits+schedules 0cr | ‹NEEDS INVOICE›: confirmed **paid plan $/mo + monthly credit allotment** once trial ends |
| **CJ (CJdropshipping)** | Free quota | **$0 cash** — 27 points used of 50,000 free quota; supplier evidence calls are free at current volume | — (free tier; paid only at high volume) |
| **DataForSEO** | Prepaid / pilot | Pilot experiment only: $0.63 MTD against a **temporary** $1.17 ceiling (restored to $0.526 standing, pilot disabled). **NOT a recurring commercial line.** | ‹NEEDS DECISION›: whether DataForSEO is a launch commercial line at all (currently experiment-only) |
| **Supabase** | Cash (infra) | DB + edge functions + storage + Vault in use | ‹NEEDS INVOICE›: Supabase **plan tier $/mo** |
| **Lovable** | Cash (infra) | Frontend build/host; credit-metered builds | ‹NEEDS INVOICE›: Lovable **plan $/mo** (build credits are a dev cost, not per-subscriber runtime) |
| **Domain / email** | Cash (infra) | www.strateloq.com | ‹NEEDS INVOICE›: domain + transactional-email $/mo |
| **AI (Gemini creative)** | Cash, FOUNDER-ONLY | Creative Studio generation is **founder-only**, NOT subscriber-driven | ‹NEEDS INVOICE›: founder creative usage $/mo (not a per-subscriber cost) |
| **Stripe fees** | Cash, revenue-linked | Per-transaction % + fixed; scales with paid subscribers | Standard Stripe schedule (≈2.9%+30¢); not a fixed line |

---

## 2. The Kalodata per-subscriber driver (the main variable cost) + cache reuse

The only genuinely **subscriber-variable** provider cost is Kalodata social-attention credits. The forecast
formula `9 shared + 0.3 × subscribers` credits/month is an **operating assumption, not measured usage**
(no subscriber has yet driven a Kalodata detail call). The real figure depends on two things:

- **Entitlement:** subscribers research/compare/save/monitor from the **shared** catalogue; they do **not**
  trigger their own discovery. Kalodata **Product Detail** (0.1 credit) is the only subscriber-reachable
  Kalodata spend, and only for products that have a Kalodata id.
- **Cache reuse:** social-attention observations are **shared and cached** (founder-owned, read by all
  entitled tenants). When N subscribers view the same catalogue product, the Kalodata detail is fetched
  **once** and reused — so the marginal Kalodata cost per additional subscriber falls as the catalogue
  stabilises. High overlap (everyone looks at the same ~50–200 catalogue products) → near-zero marginal.

**Scenario band for the 0.3/sub assumption** (credits/month, cache-reuse dependent):
- **Low** (high reuse, stable catalogue): ≈ **0.05 × subs** — most views hit cached observations.
- **Expected** (moderate reuse): ≈ **0.3 × subs** — the standing forecast assumption.
- **High** (low reuse, churny catalogue / fresh pulls): ≈ **0.8 × subs**.

---

## 3. Monthly credit + cash scenarios by subscriber count

**Kalodata credits/month** = `9 shared + (band × subs)`:

| Subs | Low (0.05/sub) | Expected (0.3/sub) | High (0.8/sub) |
|---|---|---|---|
| 10 | 9.5 cr | 12 cr | 17 cr |
| 50 | 11.5 cr | 24 cr | 49 cr |
| 100 | 14 cr | 39 cr | 89 cr |
| 500 | 34 cr | 159 cr | 409 cr |
| 1000 | 59 cr | 309 cr | 809 cr |

These are **prepaid credits**, not cash — their cash cost depends on the Kalodata plan ‹NEEDS INVOICE›.
At the current pilot run-rate (9–12 cr/mo for the 3-market founder pilot, balance 12.4) the shared baseline
dominates until subscriber counts are in the hundreds.

**Fixed monthly cash (infrastructure + provider plans)** — the band here is dominated by missing invoice
figures, so it is expressed as a structure, not invented totals:

| Line | Low | Expected | High | Basis |
|---|---|---|---|---|
| Supabase | ‹INV› | ‹INV› | ‹INV› | one plan tier; scales with DB/storage/egress, not linearly with subs |
| Lovable | ‹INV› | ‹INV› | ‹INV› | dev build credits (one-off-ish), not per-subscriber runtime |
| PricesAPI | $0 (trial) | ~$49/mo | ~$49/mo+ | trial free until 2026-12-18; then PA.12 plan; monitoring + ≤targeted research within allotment |
| Domain/email | ‹INV› | ‹INV› | ‹INV› | fixed |
| AI (Gemini) | ‹INV› founder-only | ‹INV› | ‹INV› | founder creative; NOT subscriber-scaled |
| Stripe | ~2.9%+30¢ × paid txns | same | same | revenue-linked, not fixed |
| CJ | $0 | $0 | $0 (free quota) | supplier evidence within 50k free points |
| DataForSEO | $0 (experiment) | $0 | $0 | pilot only; NOT a committed commercial line |

---

## 4. Honest conclusions

1. **The only subscriber-variable provider cost is Kalodata detail credits**, and cache reuse keeps its
   marginal cost low until subscriber counts reach the hundreds. The `0.3/sub` figure is an assumption;
   the Low/Expected/High band (0.05 / 0.3 / 0.8) brackets it honestly.
2. **CJ and the DataForSEO pilot carry no recurring commercial cash cost** at launch scale (CJ free quota;
   DataForSEO is an experiment, not a committed line — its temporary pilot ceiling must not be read as a
   permanent cost).
3. **PricesAPI** moves from prepaid trial to a ~$49/mo plan (PA.12); monitoring + at most the targeted
   research dispatch (E§4) run **within** that allotment.
4. **The cash total cannot be finalised without the flagged invoice figures** (Supabase, Lovable, domain/
   email, Kalodata plan $/credit, founder AI). These are the *only* genuinely-missing numbers; everything
   else is derived from in-system evidence. Prepaid credits (Kalodata, PricesAPI, CJ points) are tracked
   separately from cash and should not be summed into a cash P&L.
5. **Launch-scale (10–100 subs)** is dominated by the fixed infrastructure plans, not by per-subscriber
   provider credits — so the business's early unit economics hinge on the fixed invoice figures above,
   not on discovery-credit scaling.
