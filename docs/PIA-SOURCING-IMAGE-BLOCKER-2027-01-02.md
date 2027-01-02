# Strateloq — CJ sourcing pilot: §1 pre-submission verification + genuine image blocker (2027-01-02)

From commit `1b6ec70`. No submission executed; no chargeable calls; no generation; image budget ~$1.27 preserved.
PIA.01–PIA.11 OPEN. Ski-mask + Nitro requests reconciled (not duplicated).

## §1 Pre-submission verification — one check FAILED (correctly blocks the pilot)
| Check | Result |
|---|---|
| Recovered TikTok URL corresponds to the exact product + country | ✅ built from the discovery's `kalodata_product_id` (authoritative product id); pattern proven on the ski-mask |
| Mandatory CJ sourcing API fields satisfied | ❌ **`productImage` is REQUIRED (Y)** — verified from the official docs (product/sourcing/create: `productName` Y, `productImage` Y); a source URL alone does **not** satisfy it, and there is **no URL-only pathway** |
| Required product imagery authorised for transfer to CJ | ❌ boxing/pig have **only restricted Kalodata discovery imagery** (`PROVIDER_DISCOVERY_REFERENCE`) — forbidden to transfer; **no authorised product image exists** |
| Sourcing allowances / API point cost / fees | ✅ CJ quota 1000/endpoint (8 used); CJ sourcing service is free; ≈1 point per call |
| No outstanding request | ✅ boxing/pig had none; ski-mask (2026-12-24) + Nitro reconciled, not duplicated |

**Verdict: DO NOT SUBMIT.** CJ's documented sourcing API mandates `productImage`, and no authorised transferable image exists
for the two products. Submitting with restricted discovery imagery, or via a signed-private-URL workaround, is explicitly
forbidden — so the pilot is correctly held.

## Orchestration corrected to match the verified requirement
`fn_pia_prepare_sourcing_request` now enforces an **authorised transferable product image** (`SUPPLIER_PROVIDED` /
`CUSTOMER_OWNED` / `EXPLICITLY_LICENSED` / `FIRST_PARTY_OWNED`); restricted discovery imagery is never acceptable. Re-run:
- `bfdb199d` (boxing) → **IMAGE_BLOCKED**
- `7090afad` (pig) → **IMAGE_BLOCKED**
Both carry the recovered public source URL + the precise reason + compliant pathways.

## Required `cj-execute` fix (specified; not deployed — no submission possible yet)
The current `cj-execute` `sourcing.create` sends only `{productUrl, remark}` — **incomplete** for CJ API v2, which requires
`productName` + `productImage` (and accepts `productUrl`, `price`, `acceptSimilar`). When an authorised image pathway is
established, update the `sourcing.create` branch to send `{productName, productImage, productUrl, price, acceptSimilar:0,
remark}` (the dispatch already carries these in `p_extra`; note the AUD nonce currently binds method+url+source, so the added
body fields should be added to the nonce-bound set for integrity). The orchestration `payload` already contains the exact
fields to send.

## Genuine blocker (escalation) — authorised product image for CJ transfer
To run the sourcing pilot for boxing + pig, one of:
1. **Founder authorises transferring the public merchant listing image to CJ** (establishes transfer permission for that image); or
2. **Founder first-party product image** (`CUSTOMER_OWNED`); or
3. **Manual CJ merchant-portal sourcing** (non-API) — the pathway used for the ski-mask on 2026-12-24 (not the autonomous API).
On any, the orchestration flips to PREPARED and the (fixed) executor submits the exact-product, non-binding request.

## §5 State — no idle work skipped
Boxing/pig sourcing is image-blocked (no CJ response to await). Ski-mask remains AWAITING CJ (prior enquiry). No My Searches
product is yet exactly resolved with authorised evidence, so **no five-image generation** (budget preserved). All engine
components (identity architecture, five-image package, four gates, evaluator, sourcing orchestration, benchmarks) remain built
+ verified; the single open dependency is authorised product evidence for an exactly-resolved product. Security, budget,
tenant isolation, PAL and commercial-rights controls preserved; 7-Jan FE list preserved (sourcing items I–L).
