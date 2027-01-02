# PIA — live CJ supplier-resolution pilot (2027-01-02)

From commit `2592aff`. Reused the existing supplier-resolution engine (`cj-execute` + `fn_cj_execute_dispatch` +
`fn_cj_execute_gate` + provider-budget controls); **no new integration built**. Bounded, founder-approved. Image budget
untouched (~$1.27 of $3). PIA.01–PIA.11 OPEN.

## §1 Resources established (free operations first)
- **CJdropshipping: LIVE / AVAILABLE.** `setting.get` (free) → account `CJ3989091` ("Ncube Action"), per-endpoint quota 1000,
  0 used. CJ product queries are free within that quota.
- **AliExpress: DORMANT** — `access_state = EXTERNAL_APPROVAL_REQUIRED` (AliExpress Open Platform access + multi-tenant SaaS
  rights + any paid tier must be approved first). Not usable in this pilot.
- **Internal controls:** master switch `discovery_orchestration_control.cj_live_calls_enabled` (default OFF), founder-only,
  per-call provider budget (`fn_provider_budget_open` / `fn_provider_budget_try_consume`), emergency-stop, dedup, audit
  (`cj_execution_audit`). The bounded budget = the "consolidated spending authorisation" mechanism.

## §2 `bfdb199d` resolution attempt — live CJ, bounded
Opened a bounded CJ budget (8 calls, GB, 30-min TTL); enabled the master switch for the pilot; **restored it to OFF after**.
Ran 5 chargeable CJ operations (5 points; CJ quota 5/1000) + 1 free `setting.get`:
| # | op | query / target | result |
|---|---|---|---|
| 1 | setting.get | — | account healthy, quota ok (free) |
| 2 | product.list | "music boxing machine wall mounted" | 677 matches, keyword-noisy; 1 boxing machine |
| 3 | product.query | `1793187062074576896` (SKU CJJT2042607) | **P03 / 5-spoke pads / uniform blue LED rings** |
| 4 | product.list | "music boxing machine" | same single variant + non-machines |
| 5 | product.list | "music boxing machine" p2 / "smart boxing trainer" | no further music-boxing variants |

**Exact-match verdict: NO MATCH.** CJ's searchable catalogue carries the P03/5-spoke/blue-ring variant and (from the existing
catalogue) a red-shield-pad variant. `bfdb199d`'s actual design is distinct — **gunmetal segmented housing, six grey pads each
split into three pie-slice sections, central rectangular "500" LCD, multicolour radial LED spokes**. Per "reject similar-looking
products that do not match the exact model and variant," all candidates were **rejected**; no binding was written (no fabricated
match). `bfdb199d`'s exact variant is not present in CJ's readily-searchable catalogue.

## §3 Reusable supplier matching — confirmed operational
The existing engine (`cj-execute`: setting.get / product.list / product.query / stock / sourcing / freight / logistics) is now
**proven working live end-to-end** via `fn_cj_execute_dispatch` (founder-gated nonce) → pg_net → CJ API → `net._http_response`.
This same engine serves Discovery, supplier availability/delivery, profitability, PIA, Creative Studio, Store Building and
Shopify fulfilment — no PIA-specific supplier integration was added.

## §4 Commercial permissions
Not reached — no exact supplier match to clear. The four-gate model stands: an exact match would still require independent
image-provenance + commercial/AI-use-scope verification before eligibility (PAL preserved).

## §5 Five-image package
Not generated — no My Searches product is currently eligible (no exact supplier match; restricted Kalodata imagery is not a
lawful input). Image budget untouched. The engine runs automatically once a product passes all four gates.

## §6 Budget & discipline
Bounded: 5 of 8 authorised CJ calls used (5 CJ points of 1000 quota); switch restored OFF; provider budget deactivated; no
unbounded search; **no image generation** (~$1.27 preserved). No duplicate integration; no fabricated match.

### Genuine blocker (escalation) — founder decision
`bfdb199d`'s exact variant is not in CJ's searchable catalogue, and AliExpress (the secondary source likely to carry other OEM
variants) is DORMANT pending external approval. No other My Searches discovery currently has strong existing supplier-match
evidence. To produce the five-image package, one of:
1. **Activate AliExpress** (AliExpress Open Platform access + SaaS rights approval) and search the secondary source for
   `bfdb199d`'s exact variant; or
2. **Confirm a specific exact CJ/AliExpress PID** for `bfdb199d`'s variant (the "500"/three-section/multicolour model); or
3. **Name another My Searches product** with a cleaner, distinctive design for me to resolve exactly on CJ and generate; or
4. **First-party capture** for `bfdb199d`.
On any, the proven engine resolves + verifies rights + generates the five-image package within the remaining budget.
