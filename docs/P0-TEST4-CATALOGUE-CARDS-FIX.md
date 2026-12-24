# P0 — Founder Acceptance Test 4: Catalogue Navigation & Compact Cards — fix + deploy

**Date:** 2026-12-24 · **Status:** implemented, tested, deployed to strateloq.com. Frontend commit `b34762a` on `main` (pushed); Lovable editor synced; published via `deploy_project` (0 Lovable credits); live site verified healthy. No paid provider calls, no duplicate components, no new dependency. 13 premium requirements, Product Asset Lock, country/tenant isolation and source permissions preserved.

## What changed (`src/components/business-discovery/shared-catalogue.tsx` `CatalogueCard`, + test, i18n, sidebar)
1. **Clickable without adoption (item 1):** the product image and title (and a new "View details" control) open the product's authorized detailed intelligence **inline from the card's own already-cleared `fn_catalogue_browse` data** — no adoption into My Research, no private product copy, no paid research, no tenant-scoped reader widened. (A non-adopted shared product cannot populate the owned-research drawer's tenant-scoped panels, so inline disclosure of the catalogue intelligence is the correct, isolation-safe reading of "detailed intelligence view".)
2. **Compact expandable cards (item 2):** extensive revenue metrics, compliance detail and aging notes are **collapsed by default** behind a clearly-labelled **"View details" dropdown with a rotating chevron** (controlled disclosure, unmounted when closed). Compact state keeps title/image, **opportunity score + confidence (evidence status)** and **source + evidence date**.
3. **Add to My research stays separate (item 3):** distinct button; the View-details toggle and the adopt button both `stopPropagation` so neither triggers product navigation (test-asserted).
4. **Redundant warnings (item 4):** the simultaneously-displayed wall of warnings is collapsed, but **no mandatory disclosure was removed** — REFERENCE_ONLY caption, PROVIDER_ESTIMATE label, "not cleared for store or advertising", "Compliance not established…", the research-compliance-restriction disclaimer and aging/stale notices are all preserved (compact chips + inside the expander).
5. **A11y/responsive/isolation (item 5):** image/title/View-details are real keyboard-operable `<button>`s with `aria-expanded`/`aria-controls`; responsive grid unchanged; shared detail uses only the item's own cleared catalogue fields — no cross-tenant exposure, no reader/RPC widened.
6. **Item 6:** (a) "Netlify — Intelligence heading mismatch" — **not a code defect** (no literal "Netlify" in `src`; workspace header consistently "Intelligence Workspace"); no change. (b) "Problem to Product" sidebar label uses `truncate` by design — added `title={label}` (`app-sidebar.tsx`) so the full label is available on hover/to assistive tech, without changing the layout.

## Verification
- **Tests:** full suite `vitest run` → 149 files / **1308 pass, 0 fail** (1301 baseline + 3 new CatalogueCard behaviour tests: collapsed-by-default+expand, open-from-title-without-adopting, Add-is-separate-and-doesn't-open-detail; + 4 i18n keys). Targeted re-run (shared-catalogue + layout) 58/58 pass; `tsc --noEmit` clean; `vite build` exit 0.
- **Deploy:** `git push origin main` (039cc6f→b34762a); editor synced (last_edited 22:56Z); `deploy_project` published; live re-verified — landing 200, `/copyright` + `/terms` render (December 2026), auth gate intact.

## Browser evidence + founder retest (authenticated)
This session cannot log in as the subscriber test account (no credentials; anon/publishable keys only), so the **authenticated** card behaviour is proven by the passing behaviour tests above, and the founder should retest in the live workspace:
1. Open the shared catalogue (all tabs). Each card is **compact**: image, title, opportunity score + confidence, source + date; the heavy metrics/compliance are hidden.
2. Click the **image or title** → the card expands to show the detailed intelligence **without** adding to My Research (no "added" toast, no new My-Research row).
3. Click **"View details"** (chevron) → expands/collapses; keyboard Enter/Space works; focus ring visible.
4. Click **Add to My research** → only then is it adopted; clicking it (or the dropdown) does **not** navigate/expand unexpectedly.
5. Confirm every mandatory disclosure is still present (inside the expander): REFERENCE_ONLY, compliance-not-established, provider-estimate, aging.
6. Check desktop / tablet / mobile widths and that no other tenant's data appears.

## Controls
CLI.01, LEAN.08, BE674 (+ CJ ticket `T202612241211272061`), the 13 premium requirements, Product Asset Lock, country/tenant isolation and source permissions all preserved; GOLD 11/22 unchanged (this is a UX defect fix, not a GOLD acceptance). No billing activation, no new integrations, no Lovable expenditure.
