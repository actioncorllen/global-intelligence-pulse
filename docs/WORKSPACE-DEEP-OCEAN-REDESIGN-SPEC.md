# Strateloq Workspace — Deep Ocean Digital Wave redesign (consolidated source-level build spec)

**Date:** 2026-12-14 · **Branch:** `claude/sharp-archimedes-n0l0tl` · **FE:** Lovable "Pulse Implementation" `12db6c84-161b-4c23-aac4-e19e8cd24ab1` @ `cd2de115` · preview `https://id-preview--12db6c84-161b-4c23-aac4-e19e8cd24ab1.lovable.app`
**Status:** Source-level spec COMPLETE. **The Lovable build is PENDING founder credit authorization** (see §11). This continues the existing pinned workspace-redesign workstream (B2-R/B3/B4) — it is NOT a duplicate workstream.

**Why this is a spec, not an applied change:** the authenticated frontend lives entirely in the Lovable project (this git repo holds only Supabase migrations + docs). The only way to change Lovable source is `send_message`, which **consumes Lovable credits**. Per the founder's standing rule ("Do not spend Lovable credits without explicit expenditure authorization… consolidate the complete frontend deployment package and report the exact estimated credit requirement"), all read-only inspection + the complete source-level design below are done at **$0**, and the one cohesive build awaits authorization.

---

## 1. Honest current-state finding (read before approving the direction)

The brief says this "replaces the existing plain white workspace background." **The authenticated workspace is NOT plain white today — it is already a dark-first premium theme.** `src/styles.css` defines a deep neutral navy canvas (`--background: oklch(0.15 0.01 250)`), electric-cyan primary (`--primary: oklch(0.78 0.14 200)`, "the Pulse signal"), **dark glass cards** (`--card: oklch(0.19 0.012 250)` with light text), a dark sidebar, gradient glow and premium shadows. The "plain white" surface is the **public landing / marketing page**, which is explicitly **out of scope** (§8).

**Implication for product cards.** The brief specifies **light** product cards (`#F5FAFF` surface, `#10243A` text) and repeatedly says "light product cards and readable information panels." The current cards are **dark glass**, not light. So "preserve the existing light product cards" cannot be taken literally — the cards are not light today. This spec implements the **literal brief: light, blue-tinted content cards with dark text on the deep-ocean dark background** (the classic Deep Ocean dashboard look — immersive dark canvas, crisp light content). This is a deliberate change to the existing dark-glass foundation, not a preservation. **If the founder actually wants to keep the current dark-glass cards and only deepen the background to ocean + wave, say so before the build** — it is a smaller, lower-risk variant (noted as Option B in §5).

Nothing else in the brief conflicts with the current system; everything below reuses the existing token architecture and foundation components.

---

## 2. Reuse map (exact files — no new design system, no per-page duplication)

| Concern | File (reused) | Change |
|---|---|---|
| **Design tokens** | `src/styles.css` (base `:root`, OKLCH; `@theme inline`) | Re-skin token *values* to the Deep Ocean palette (§3). Because every component consumes tokens, the re-skin cascades workspace-wide. |
| **Single workspace shell** | `src/components/layout/dashboard-shell.tsx` (`DashboardShell`, root `.workspace-canvas .workspace-design-3`) | Wire the shared background here, once, behind content (`main` is already `relative z-10`). Covers all 14 authenticated routes; never touches `__root.tsx` (which also wraps the public landing page). |
| **Shared background** | NEW `src/components/layout/workspace-background.tsx` + a `.workspace-canvas` rule in `styles.css` | Deep-ocean digital-wave layer (CSS/SVG, §4). |
| **Sidebar / header / mobile nav / footer** | `app-sidebar.tsx`, `top-nav.tsx`, `mobile-nav.tsx`, `app-footer.tsx` | Consume new tokens; cyan active states (sidebar-primary already cyan). No route/visibility change. |
| **Cards & panels foundation** | `metric-tile.tsx`, `GlassCard`, `GradientSectionHeader`, `premium-empty-state.tsx`, `premium-error-state`, `StatusIndicator`, `SupplierStatusBadge`, `FilterBar`/`WidgetGrid`/`PageHeader` (in `dashboard-shell.tsx`) | Light-card treatment via tokens (§5). Preserve every evidence field + research/copyright notices. |
| **Layout primitives** | `FilterBar`, `WidgetGrid`, `PageHeader` | Token-only restyle (already token-driven). |

**Route inventory (authenticated, in scope):** `/workspace` (+ `?view=opportunities|competitors|…`), `/workspace_/discovery`, `/workspace_/recommendations`, `/workspace_/problems`, `/workspace_/product-markets/$productId` (Country Comparison), `/workspace_/saved`, `/workspace_/my-products`, `/workspace_/monitoring`, `/workspace_/store` (founder), `/workspace_/creative` (founder), `/workspace_/my-campaigns` (founder), `/workspace_/plans`, `/workspace_/billing`, `/workspace_/invitations`. **Out of scope (do not touch):** `/` landing, `/auth`, `/onboarding`, `/invite`, `/launch`, `/terms`, `/privacy`, `/cookies`, `/security`, `/data-deletion`, `/store/$slug` (public storefront), `/dev/*`, `/api/*`, `/.mcp/*`, `/.well-known/*`, `/mcp`, `/sitemap.xml`, `/billing/return`.

---

## 3. Design tokens (edit the base `:root` in `src/styles.css`; keep OKLCH, semantic names)

Set the following. Hex values are the founder-approved **authoritative targets**; OKLCH equivalents are given for the token file (the agent may recompute precisely from the hex). Preserve all token *names* and the `.dark`/`@theme inline` wiring.

**Canvas / chrome (dark deep-ocean):**
- `--background: oklch(0.19 0.045 245)` (deep navy `#041C32`)
- `--sidebar: oklch(0.16 0.04 243)` (a touch darker than canvas)
- `--surface: oklch(0.27 0.055 232)` (ocean blue `#063B52`, for chrome panels/toolbars)
- `--surface-elevated: oklch(0.31 0.055 230)`
- `--foreground: oklch(0.97 0.01 220)` (near-white on dark chrome)
- `--muted-foreground: oklch(0.72 0.02 225)`

**Accents (cyan/teal/blue/violet):**
- `--primary: oklch(0.82 0.13 200)` (electric cyan `#00DDEB`); `--primary-glow: oklch(0.88 0.12 198)`; `--ring: oklch(0.82 0.13 200 / 55%)`
- `--teal: oklch(0.52 0.08 195)` (deep teal `#006D77`)
- `--accent: oklch(0.52 0.21 265)` (royal blue `#2457E8`) for secondary emphasis
- a violet highlight token `--research-purple`/highlight: `oklch(0.53 0.25 290)` (`#713BE8`) — use sparingly for subtle highlights only
- charts: `--chart-1` cyan, `--chart-2` teal, `--chart-3` royal blue, `--chart-4` violet, `--chart-5` success-green (keep `--success/--warning/--destructive/--info` as-is for status legibility)

**Light content cards & panels (the key change — blue-tinted light surfaces with dark text):**
- `--card: oklch(0.98 0.006 240)` (light card `#F5FAFF`); `--card-foreground: oklch(0.26 0.04 250)` (`#10243A`)
- `--popover: oklch(0.98 0.006 240)`; `--popover-foreground: oklch(0.26 0.04 250)` (keep popovers/menus light for readability, or a dark variant if a menu sits over the sidebar — agent's call, must pass contrast)
- card-internal border/muted: derive light-on-light tokens (`--border` within a light card must be a subtle slate, e.g. `oklch(0.90 0.01 240)`, NOT the global translucent-white border which is for dark chrome). If the system has one global `--border`, introduce a `--card-border` token (or a `.card-surface` utility) so light cards get a visible slate border and dark chrome keeps the translucent-white border.
- Gradients: `--gradient-primary` cyan→teal; `--gradient-glow` radial cyan at low alpha; `--gradient-surface` for chrome panels only.

**Guardrail:** keep "components consume tokens, never hard-coded hexes." Every change is a token value; do not sprinkle hexes in components. Text contrast ≥ 4.5:1 for body, ≥ 3:1 for large text, on BOTH the dark chrome and the light cards (§7).

---

## 4. Shared digital-wave background

New `WorkspaceBackground` component rendered as the **first child of `DashboardShell`'s root**, `position: fixed; inset: 0; z-index: 0; pointer-events: none;` (content stays `z-10`). Implementation:
- **Base:** a fixed deep-ocean vertical gradient (navy `#041C32` → ocean `#063B52`), covering the viewport so long scrolling pages never show a seam (fixed attachment, not per-page).
- **Digital wave:** illuminated particle/wave lines rendered as **inline SVG or pure CSS** (layered radial/linear gradients + a subtle SVG path "wave" with cyan/teal strokes at low opacity, plus a few electric-blue/violet highlight glows). **No third-party product images, no external image/API dependency, no large raster** — SVG/CSS only, or ONE small locally-hosted optimized SVG asset in the project.
- **Motion:** very subtle (slow drift ≤ 20s, low amplitude) or static; **honor `@media (prefers-reduced-motion: reduce)` → freeze all motion**. No distracting flicker. Reuse the existing `--ease-*` tokens.
- **Performance:** GPU-friendly (transform/opacity only), no layout thrash; the existing `body::before` ambient glow should be scoped so it does not double up on the workspace (keep it for the landing page only, or fold it into the workspace background).
- **Responsive:** looks correct at phone / tablet / desktop widths; never causes horizontal overflow.

---

## 5. Product cards & research panels (light, readable — preserve ALL evidence)

**Option A (default, literal brief):** content cards and research panels use the light card tokens (`#F5FAFF` surface, `#10243A` text), subtle blue tint, refined slate border, soft shadow (`--shadow-sm/md`), consistent spacing (reuse `stack-compact`/`panel-compact`). `MetricTile` gradient tiles are re-tuned to read on light cards (cyan/teal gradient chips with dark labels, or a light tile with a cyan accent bar). `GlassCard` becomes a light "frosted" card over the dark canvas. Chrome (sidebar, top nav, filter bars) stays dark ocean.

**Option B (smaller, if founder prefers):** keep the existing dark-glass cards; only deepen the background to ocean + add the wave + apply the cyan/teal accent tokens. Lower risk, fewer credits, but does not match the `#F5FAFF` light-card palette.

**Non-negotiable in both:** do not obscure or reduce visibility of — product images, provider attribution, product titles, country-specific prices, estimated revenue/sales evidence, revenue growth, supplier verification status (`SupplierStatusBadge` 4-state), opportunity classifications, evidence confidence, freshness indicators, **estimated profitability** (the BE575 `estimated_net_profit` + disclaimer / `net_profit_input_provenance`), and research-only + copyright notices. The mockup is a visual reference only — **no hardcoded example product data, stats, nav items or commercial claims**; all displayed data continues to originate from the existing authorized RPC pipelines.

---

## 6. Navigation & header
Sidebar (`app-sidebar`), top nav (`top-nav`), mobile nav (`mobile-nav`): dark deep-ocean surfaces; **cyan (`--primary`) active/hover states** (sidebar-primary is already cyan); subtle teal hover on items; preserve the Strateloq logo and all nav routes, order and **role-based visibility**. Founder-only Store / Campaigns / Creative Studio remain founder-only (gated by `FounderGuard` + server `fn_is_founder()` — do not weaken). Do not expose restricted nav or commercial actions to subscribers.

---

## 7. Accessibility & usability
Strong text contrast (verify ≥4.5:1 body on both dark chrome and light cards); visible keyboard focus rings (reuse `--ring` cyan); readable charts/tables (chart tokens have adequate contrast on their surface); accessible status indicators (keep `--success/--warning/--destructive` legible); responsive product grids (`WidgetGrid` already `grid-cols-1 md:grid-cols-2 xl:grid-cols-3`); **no horizontal overflow** at phone width (16px gutters); correct dialog/dropdown layering (dialogs/overlays above the z-0 background and z-10 content); readable mobile nav; **`prefers-reduced-motion` freezes the wave**; consistent scrolling. **Never place important text directly over the brightest wave highlights** — keep text on cards/panels, not on the raw background.

---

## 8. Functional & security preservation (visual redesign only)
Preserve all existing: product discovery functionality; country + tenant isolation; auth/authorization; founding-member restrictions; supplier qualification gates; Product Asset Lock; copyright/provider permissions; estimated-profitability calculations (BE575 engine); monitoring/notifications; subscription entitlements; billing/payment safeguards; founder-only commercial operations. **No backend/RPC change. Do not modify commercial-intelligence logic to match the mockup. Do not alter the public landing, auth, or public legal pages.**

---

## 9. Verification plan (runs IN the authorized build, reported back before completion)
1. `npm run` source tests + typecheck + production build (all $0 Lovable; must pass).
2. Source-level checks: background wired only in `DashboardShell` (not `__root`); no hardcoded hex in components; all evidence fields still rendered; founder-only routes still `FounderGuard`-wrapped; no provider `<img>` added as decoration.
3. Founder visual sighting (authenticated — cannot be done from this cloud session; founder signs in at the preview URL) on **desktop + tablet + mobile** for: Opportunities, Product Intelligence detail, Country Comparison, Saved Products, Monitoring, Founder Creative Studio, Founder Store, Plans & Subscription, Mobile workspace. Compare against the approved Deep Ocean reference; correct visual inconsistencies, a11y failures, broken layouts, functional regressions before completion.
> This session has no authenticated browser access, so **no authenticated browser verification is claimed here** — it is a post-build founder sighting (consistent with how B2-R acceptance is handled).

---

## 10. What is reused vs new
- **Reused ($0 design work):** the entire token architecture, `DashboardShell`, all chrome components, the whole premium foundation (MetricTile/GlassCard/headers/empty+error states/badges), layout primitives, every route and RPC contract.
- **New:** the Deep-Ocean token *values*, one `WorkspaceBackground` component + `.workspace-canvas` rule, and the light-card token/utility. One cohesive build.

---

## 11. Lovable credit estimate + exact authorization ask
One cohesive, reuse-first build (token re-skin + background component + light-card treatment across the shared foundation + a11y/responsive pass + the §9 verification). Calibrated to this project's corrected per-build norms (the handoff §7 established single cohesive redesign builds are low single-to-double digits, not the account-wide 40-day totals):

| | Scope | Est. Lovable credits |
|---|---|---|
| Deep Ocean one-build | tokens + background + light cards + chrome + a11y/responsive + build/typecheck/tests + corrections | **~10–18** |

**Maximum proposed expenditure: 25 credits** (hard ceiling for authorization; realistic ~10–18). If Option B (keep dark-glass cards, background+accents only) is chosen instead: **~6–10**. Backend/tests/inspection/docs are not Lovable-billable. **No Lovable credits are spent until the founder explicitly authorizes this build**, and confirms the card direction (Option A light cards — default — vs Option B dark-glass preserved).
