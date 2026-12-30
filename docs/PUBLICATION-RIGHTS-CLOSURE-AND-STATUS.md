# Publication Rights Gap Closure (P0.1) + Assignment Status

**Date:** 2026-12-30 · Branch `claude/sharp-archimedes-n0l0tl`. Preserves `946802f`, the preview endpoint, artifact v2, migrations 584–591.

## §1 P0.1 — Storefront publication rights gap: CLOSED + verified
**Defect:** `fn_storefront_publish` and `fn_storefront_transition_state` admitted bare `SUPPLIER_PROVIDED` images, more permissive than the canonical per-image `storefront_display` gate — an unauthorized supplier image was publishable.

**Fix (mig_592/593/594), reusing the canonical PAL engine `fn_asset_use_eligibility`:**
- **mig_592** — `fn_storefront_publish` now requires ≥1 image that is `storefront_display`-authorized for the merchant; otherwise `BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED` (fail-closed). The published spec's gallery + primary image are **filtered to authorized images only** (customer-facing delivery consistency).
- **mig_593** — `fn_storefront_publish_context` separates **content readiness** (generated + assets resolved) from **commercial publication readiness** (≥1 merchant-authorized display image); `publish_ready` now requires the latter; adds `CONTENT_ASSET_RESOLVED` + authorized-count on `PUBLISHABLE_COMMERCIAL_ASSET` + `IMAGE_RIGHTS_NOT_AUTHORIZED` blocker. Plus `fn_storefront_publish_rights_selftest` (pos/neg, rolled back).
- **mig_594** — `fn_storefront_transition_state` APPROVED→PUBLISHED path gated identically (closes the transition bypass), all destinations.

**Verified (founder, real dash cam):** `fn_storefront_publish` → `BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED`; `fn_storefront_transition_state(...,'PUBLISHED')` → `BLOCKED_IMAGE_RIGHTS_NOT_AUTHORIZED`; page remained `UNPUBLISHED/APPROVED` (no mutation); `fn_storefront_publish_context` → `content_ready=true`, `publish_ready=false`, `authorized_display_images=0`; `fn_storefront_publish_rights_selftest` → **pass** (negative 0, positive 1 via a rolled-back synthetic clearance); `commerce_supplier_image_rights` still **0 rows** (no fabricated clearance). Preserves merchant ownership, product identity, provenance, usage-context independence, tenant isolation.

## Status of the remaining assignment (honest — not claimed complete)
- **§2 P0.2 — repair existing storefront selftests:** diagnosed — the runtime/publish/lifecycle selftests build fixtures under a random `gen_random_uuid()` tenant and never impersonate it, so owner-isolated/founder-only calls correctly return `DENIED_CROSS_TENANT` (isolation working, not a product defect); pure-logic cases + branding (8/8) + publish_ux (8/8) pass. **Repair plan (next):** rewrite each to own positive-path fixtures under `auth.uid()` (founder) with a second tenant for cross-tenant negatives, all rolled back via a sentinel; re-run the full regression and reconcile counts. Fixture creation is tractable (`commerce_product_pages` requires only `market`, `page_model`, `user_id`). **Not yet done.**
- **§3 P1 — Shopify sync backend:** verified absent (product/variant mapping, inventory/price sync, publication controls, dedup, idempotency, retry, revocation, audit). **To build** (fixture + mocked-response tested; no OAuth/subscription). **Not yet done.**
- **§4 P1 — multi-page premium store generation:** homepage/collection/product reconciliation + multi-product support. **Not yet done.**
- **§5 — Creative Ad Studio video-rendering completion:** static composition available now; video assembly needs the self-hosted render-worker pathway (deferred). Investigate + complete feasible independent engineering. **Not yet done.**
- **§6 — final demonstration readiness; §7 — 7 Jan FE reconciliation.** Pending the above + imagery authorization.

## Controls
No paid generation, purchases, subscriptions, live publishing/checkout, production release, or unauthorized spend. 2,423 PricesAPI credits, PAYG restrictions, CJ closure + ticket `T202612241211272061`, PAL + usage-context permissions, tenant/country isolation, founder-only controls, GOLD 11/22 — all preserved.
