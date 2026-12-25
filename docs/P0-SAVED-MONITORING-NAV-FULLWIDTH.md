# P0 — Saved Products / Product Monitoring navigation correction + full-width product card

**Date:** 2026-12-25 · **Status:** fixed, deployed to strateloq.com, verified. Frontend only (no backend change): commits `7011952` (navigation + contrast) and `c903057` (full-width) on `main`, pushed + published via `deploy_project`. No paid calls, no Lovable spend, no new page/route/RPC. GOLD remains 11/22.

## Defect
Founder live retest: the Monitoring thumbnail + assessment work, but clicking a product **image or title** on Saved Products / Monitoring navigated to **Compare Countries** (`/workspace/product-markets/$productId`) — a prior over-correction. It must instead open the **product intelligence view identical to My Research** (the in-place `ExplorerDrawer` → `ProductIntelligenceDrawer`), with Compare Countries kept as a separate action. A follow-up founder note: that drawer must render **full-width** (the full product card with its expandable sections), not a half-screen side drawer. The Monitoring **Change Alerts** text was also low-contrast.

## Fix — navigation (`7011952`)
- **New shared `product-intelligence-launcher.tsx`** (`ProductIntelligenceLauncher`): resolves the exact product via the existing rights-aware `useProductExplorer` (auth.uid-scoped, tenant/country-isolated) and renders the **same `ExplorerDrawer`** My Research uses; honest "Loading…/not available" fallback with Dismiss. No new page/route, no new RPC.
- **Saved Products (`saved-products-collection.tsx`):** the product image and title are now `<button>`s that open the drawer (same handler as the existing "View Product Intelligence" button); the `product-markets` `Link`s I had put on them are removed. Inline drawer wiring replaced by the launcher. The card's separate **"Compare Countries"** button (→ `/workspace/product-markets/$productId?market=…`) is unchanged.
- **Product Monitoring (`saved-products-monitor.tsx`):** added a `detail` state + the launcher; the board-card title and thumbnail are now `<button>`s opening the same drawer; their `product-markets` `Link`s removed. Compare Countries remains available inside the drawer header.
- The drawer's own header "Compare countries" button is unchanged — Compare Countries stays a **separate** action everywhere.

## Fix — full-width (`c903057`)
- `product-intelligence.tsx`, the `ProductIntelligenceDrawer` `SheetContent` **detail** branch: `product-research-detail sm:max-w-3xl lg:max-w-6xl xl:max-w-7xl` → **`product-research-detail max-w-full sm:max-w-full`** (base class already `w-full overflow-y-auto … bg-background`; `side="right"` kept; content scrolls). The compact/non-detail branch (`sm:max-w-2xl`) is unchanged. The product card's expandable detail sections are untouched. This is the **shared** drawer, so My Research, Saved Products and Monitoring all get the consistent full-width product card.

## Fix — contrast (item 6)
Monitoring **Change Alerts** heading, per-alert evidence/confidence/date meta, early-warning summary and empty/loading states raised from `text-muted-foreground` to `text-foreground/80`.

## Verification
- **Destination-asserting tests** (not merely link presence): mocking `useProductExplorer` + stubbing `ExplorerDrawer`, clicking the image AND the title on **both** Saved Products and Monitoring asserts the drawer renders with the correct `productId` + `market`, and that image/title are **not** Compare Countries links; Compare Countries is asserted to still link to `product-markets`.
- **Full-width layout test** (`product-intelligence.layout.test.tsx`): asserts the opened detail `SheetContent` carries `max-w-full` and **no longer** the `sm:max-w-3xl`/`lg:max-w-6xl`/`xl:max-w-7xl` caps; the compact drawer stays `sm:max-w-2xl`.
- Targeted 12/12; full suite **1321 pass** (152 files); `tsc --noEmit` clean; `vite build` exit 0.
- Deployed + re-verified live: landing 200, legal render, `/workspace/saved` and `/workspace/monitoring` serve 200.

## Controls preserved
Reused the existing `ExplorerDrawer` (no new page/component/route), no new RPC, no paid calls, no Lovable spend, no duplicate build; product identity (`productId`), selected country (`market`), tenant ownership (auth-scoped), signed-image delivery (`SavedProductThumb`/drawer via the signer) and research-only restrictions + Product Asset Lock preserved; CLI.01, LEAN.08, BE674 + CJ ticket, 13 premium requirements, and the mig_570/571/572 fixes unaffected; GOLD remains 11/22.
