# BE367 §4 — Cross-source multi-supplier comparison (FE) — SOURCE PATCH PREPARED, NOT DEPLOYED

**Status:** NOT BUILT in the live FE. This is the exact, smallest source-level extension, prepared **without spending Lovable credits**. All AliExpress customer-facing data stays disabled until commercial permissions + live evidence exist; the comparison renders only providers/candidates the backend returns, with truthful unknown/unavailable states.

## What exists today (accepted reusable infrastructure — do NOT duplicate)
- `src/lib/business-discovery/product-supplier-candidate-contract.ts` → `fetchSupplierCandidate(productId, market, tenant)` decodes **one** `SupplierCandidate` from RPC `fn_product_supplier_candidate` (fields: `source`, `verificationTier`, `exactVariantVerified`, `variants[]` with `priceUsd`/`exactSkuConfirmed`, `economics` {priceUsd, landedUsd, shippingCostUsd, stockState, agingDays}, `media`, `missingEvidence`).
- `src/components/business-discovery/supplier-candidate-section.tsx` renders that single candidate.
- `src/components/business-discovery/supplier-status-badge.tsx` + `supplier-state-contract.ts` (4-state, provider-neutral), `src/lib/business-discovery/supplier-economics-contract.ts` (`landedCost`, variant prices, `excludes`), `profitability-panel.tsx`. **Reuse these; add no new economics/profitability engine and no separate dashboard.**

## The gap
No component shows **multiple candidates across sources (CJ vs AliExpress) side-by-side**. The backend already produces multi-provider candidates via `fn_supplier_candidate_lookup_stored` (BE366/367, now enablement-gated), but it is not FE-wired.

## Prepared patch (smallest necessary)
1. **Backend read (no new engine):** add a thin ownership-gated RPC `fn_product_supplier_candidates(p_product uuid, p_market text)` that returns an **array** by calling the existing `fn_supplier_candidate_lookup_stored` (already candidate-only, enablement-gated, tenant-owned) and, per returned `candidate_pid`, attaches the existing per-candidate economics (`fn_resolve_supplier_economics`) and `fn_cross_supplier_exact_variant_check` verification status. No new economics math. (Prepared SQL to live in a future `mig_395`; not applied here because it only serves FE that is not built.)
2. **FE contract:** new `product-supplier-candidates-contract.ts` exporting `decodeSupplierCandidateList(raw): SupplierCandidateRow[]` reusing the existing `SupplierVariant`/economics decoders. Each row: `{ provider (canon: 'CJ'|'ALIEXPRESS'), supplierProductId, classification ('CANDIDATE_REQUIRES_VERIFICATION'|…), exactVariantVerified, variantPriceUsd|null, shippingCostUsd|null, landedUsd|null, stockState|null, observedAt|null (freshness), verifiedSupplierUrl|null }`. Nulls → render "—"/"Unknown"; never 0, never a constructed URL as a verified link.
3. **FE component:** extend `supplier-candidate-section.tsx` with an optional `candidates?: SupplierCandidateRow[]` prop that, when length > 1, renders a compact comparison table (columns: Provider · Verified-variant · Variant price · Shipping (per destination market) · Landed cost · Stock · Freshness · View Supplier). Reuse `SupplierStatusBadge` tone tokens, `FxSecondary` and the `supplier-economics-contract` formatters. Single-candidate path unchanged. **No new route, no new dashboard.**
4. **Truthful states:** a provider row shows a verified `View Supplier` link only when the backend marks that candidate VERIFIED + `view_supplier_allowed` (same gate as `viewSupplierUrl`); AliExpress rows (no live data today) simply do not appear, or appear as CANDIDATE_REQUIRES_VERIFICATION with "—" economics. Constructed AliExpress URLs are never shown as verified links.

## Tests (prepared, run under Vitest with synthetic fixtures; no credits)
- `product-supplier-candidates-contract.test.ts`: decodes a 2-row CJ+AliExpress fixture; asserts provider labels, nulls render as unknown, no constructed URL promoted to verified, classification preserved.
- `supplier-candidate-section.comparison.test.tsx`: renders the table for 2 candidates; asserts columns, that an un-verified row has no View-Supplier link, and that a single-candidate input keeps the existing layout.

## Why not built now
AliExpress produces no live candidate/economics data (fail-closed, no API), so the comparison would compare a single CJ column today. Building it needs a founder-authorised Lovable build (credits) and is only meaningful once AliExpress live evidence exists. Classified **NOT BUILT / SOURCE PATCH PREPARED**. Trigger: founder authorises the Lovable build **and** AliExpress live candidate data is available.
