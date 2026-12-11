# Package B — Premium Research Workspace Redesign + PricesAPI Label Correction (EXECUTED)

**Date:** 2026-12-11 · **Branch:** `claude/sharp-archimedes-n0l0tl` · **Supabase prod:** `nxaunmyihhjixxxljcqt`
**Backend:** `mig_442` (applied via migration history; committed `4268713`)
**FE (Lovable "Pulse Implementation"):** preview commits **`fcec7a4`** + **`02cef03`** — NOT deployed to production.
**Continues:** Package A (`PACKAGE-A-ACCEPTANCE-AND-PRICESAPI-FE.md`, FE `f0129d2`, Build Evidence 521).
**Spend:** $0 cash; **~2 Lovable credits** (plan + build) of the **8-credit Package B ceiling**. **GOLD DONE 11/22 preserved — no unit flipped.**

Founder authorization: Package B ≤8 Lovable credits; one cohesive build; reuse Package A's PricesAPI integration; no production deploy; preserve Packages C/D/6, AWD.01, PIA.01–11 and the monitoring trial.

---

## §1 — Package A acceptance closeout: PricesAPI metric reconciliation (data-contract defect fixed)

**The founder's flag was correct.** Earlier evidence recorded **US 2 comparable products / 7 sellers** and **GB 3 / 6 sellers**, while the reader returned 2 and 3. Root cause (verified on the live humidifier `cda3f71a`): every `product_market_competitors` PRICESAPI row is a **comparable PRODUCT** (`competitor_kind=MARKETPLACE_LISTING`, `competitor_identity` = a product title e.g. "Vicks Personal Cool Mist Ultrasonic Humidifier", `price_source_class=COMPARABLE_PRODUCT_PRICE`, `provenance.pricesapi_class=COMPARABLE_PRODUCT`). The reader's `distinct_sellers = count(*)` was therefore the **comparable-product count mislabeled**. The true distinct sellers (7/6) and offers are computed transiently by `fn_pricesapi_normalize` (`distinct_seller_count`, `offer_count`) at ingest but **never persisted** (`product_market_evaluation_id` NULL, `match_evidence` empty).

**Established definitions (now enforced):**
- **Comparable products** = stored row count — GB **3** / US **2** ✓
- **Distinct sellers** (GB 6 / US 7) and **offers** = not persisted → **UNKNOWN**; never equated to the product count
- **Comparable price range** = min/median/max of comparable-product prices, local currency (correct)

**`mig_442`** rewrites `fn_pricesapi_research_read`: returns `comparable_products` (the count), `distinct_sellers`/`offers` = `null` (UNKNOWN), `comparable_products_list[].product_identity`, and a `metric_basis` string ("…the comparable-product count must never be presented as a seller count or an offer count"). Verbatim not-exact-variant label, entitlement gate, tenant+product+country isolation, fixture exclusion and rights unchanged. **Verified** (JWT-simulated founder read): US `comparable_products:2, distinct_sellers:null, offers:null, $39.99–$49.99`; GB `comparable_products:3, …, £37.93–£59.99`; DE (uncovered) `has_pricesapi_evidence:false`. The FE labels were corrected in the Package B build (Part 1).

Other Package A acceptance items preserved: the Product Intelligence drawer (4 gradient tiles / evidence tabs / profitability) is untouched; PricesAPI FE still reads only the permitted reader; the dedicated Monitoring page deployment + browser acceptance remain outstanding until a founder-authorised production publish.

---

## §2–§4 — The three redesigns (preview commits `fcec7a4` + `02cef03`)

Additive/restyle only; **no backend, RPC, route or permission change**; reuse MetricTile, GradientSectionHeader, GlassCard, Tag, StatusIndicator, premium-empty-state, responsive primitives, and the Package A comparable-pricing block. Accepted pages (Product Intelligence, Compare Countries, Saved Products, Monitoring, Products & Discovery, Overview) keep their design.

**Part 1 — PricesAPI labels (full):** decoder reads `comparable_products`; `distinct_sellers`/`offers` decode as UNKNOWN (null, never 0, never the product count); list uses `product_identity`. The block's tile is now **"Comparable products"**; honest lines **"Distinct sellers: UNKNOWN (not observed)"** and **"Offers: UNKNOWN"**; coverage note when present; verbatim label, country-echo isolation and no-`<img>` kept. The Products & Discovery chip keys off `comparable_products`.

**Part 2 — Problem-to-Product** (`/workspace/problems`): a 4-tile gradient summary (Problem cases / Observed problem signals / Cases with a candidate product / Markets), candidate tile captioned **"Research-stage concepts only — not verified products"**, cluster cards restyled to the premium standard on an adaptive grid; insufficient-evidence states honest (UNKNOWN). Inner evidence panels and the case-detail view left as-is (the authorised budget trim, step b). No candidate is promoted to a product. German strings added for the new labels.

**Part 3 — Competitors** (`/workspace?view=competitors`): `CompetitorsBody` moved into `competitors-view.tsx` (one import-line change in `ecommerce-workspace.tsx`; **Overview visually unchanged**). Viewed-country rows only. Four tiles: exact-product competitor observations / distinct observed sellers / observations-with-an-offer / overall market saturation (**UNKNOWN** — never inferred from counts). Tags "Partial observation — not full market coverage" and "Advertising competition: UNKNOWN". Each card labels seller, marketplace, local price + currency, offer, observed date separately; comparable pricing appears only via the reused PricesAPI block, for the viewed country, keyed to a valid product id. Comparable products are never shown as exact-product sellers.

**Part 4 — Suppliers** (`supplier-research-products.tsx`, `supplier-candidate-section.tsx`, `supplier-status-badge.tsx`): five distinct display states — **Verified exact variant / Comparable supplier candidate / Unverified supplier / No confirmed match / UNKNOWN** — mapped 1:1 from the server's four states + an UNKNOWN fallback. **Mapping verified honest against the backend:** `fn_product_supplier_state` sets `VERIFIED_SUPPLIER` only when the authoritative exact-product + applicable-variant check passes AND a working official supplier URL resolves, so "Verified exact variant" is accurate; the other mappings are conservative (no overclaim). Stock / supplier price / ship-to / delivery render UNKNOWN (the list does not provide them). "Not verified landed cost · not net profit" on research cards and the economics panel. **Supplier imagery removed** (placeholder + "Get imagery directly from the authorised supplier"). Supplier link shown only when the server marks it verified-and-permitted (`viewSupplierUrl` gate unchanged).

**Honest build notes:** no seller/offer naming existed in the Product Intelligence evidence sections, so that accepted file was left untouched; supplier economics remained labelled lines rather than gradient tiles (a minor cosmetic miss, within §4's "sourcing economics presented clearly" with the not-verified caption).

---

## §6 — QA, verification & the preview-vs-production distinction (honest)

- **No authentication records modified this time** (honouring §6: "do not create persistent password-hash backups or modify authentication records unnecessarily"). No throwaway password, no backup schema, no session mint. The QA account is untouched; nothing to tear down.
- **Signed-in screenshots of the redesigned areas were not capturable this session.** The redesigns live in the Lovable **preview**, no production deploy is authorised, and the preview is gated by Lovable editor auth this session does not hold — the same structural limit recorded for Package A's Monitoring page. **Production verification is therefore distinguished from preview implementation; nothing untested is marked visually accepted.**
- **Functional verification (read-only, founder tenant, no writes):** country isolation + evidence integrity hold on all three surfaces' readers — `fn_product_competitor_evidence` GB `count:3, authority:REFERENCE_ONLY` with invariants `unknown_not_zero`, `tenant_market_scoped`, `offers_not_equated_to_sellers`, `placeholder_sellers_excluded`; FR (uncovered) `count:0` (no leakage); `fn_problem_clusters_read` returns a real tenant-scoped cluster with an explicit corroboration rule; `fn_supplier_research_products` returns a tenant-scoped candidate with the caveat "NOT market-validated or commercially-verified"; `fn_product_commercial_readiness_badge` = `CUSTOMER_ASSET_REQUIRED` ("Image access is not republishing rights").
- **Automated regression:** **1,228 FE tests pass** (incl. new assertions: comparable-products label; sellers UNKNOWN even when a product count exists; no `<img>`; empty→UNKNOWN; cross-market reply rejected; five distinct supplier states with unknown→UNKNOWN; competitor rows limited to the viewed country) + typecheck. Backend `mig_442` verified. No backend/route/permission change.

---

## §9 — 13-area acceptance matrix (post-Package-B)

| # | Area | Built | Signed-in visual | Functional | Note |
|---|---|---|---|---|---|
| 1 | Product Intelligence | ✅ | ✅ (Pkg A) | ✅ | PricesAPI labels corrected (Part 1) |
| 2 | Products & Discovery | ✅ | ✅ (Pkg A) | ✅ | comparable_products chip |
| 3 | Compare Countries | ✅ | ✅ (Pkg A) | ✅ | — |
| 4 | Competitors | ✅ **(B-redesign, preview)** | ⏳ preview | ✅ (read-only) | exact vs comparable vs sellers vs offers vs saturation separated; country-isolated |
| 5 | Saved Products | ✅ | ✅ (Pkg A) | ✅ | comparable snapshot label corrected |
| 6 | Monitoring | ✅ (source) | ⚠️ 404 on prod publish | ✅ | awaits founder prod deploy |
| 7 | Profitability | ✅ | ✅ (Pkg A) | ✅ | comparator-input-only label |
| 8 | Problem→Product | ✅ **(B-redesign, preview)** | ⏳ preview | ✅ (read-only) | summary tiles + premium cards; concepts research-only |
| 9 | Suppliers | ✅ **(B-redesign, preview)** | ⏳ preview | ✅ (read-only) | five honest states; no supplier imagery |
| 10 | My Store | ✅ (founder-only) | ⏳ | ✅ | **Package C** |
| 11 | Campaigns & Creative Studio | ✅ (founder-only) | ⏳ | ✅ | **Package C** (quality = PIA, separate) |
| 12 | Account & Subscription | ✅ | ⏳ | ⚠️ live charge pending | **Package C** |
| 13 | Workspace Overview / Nav | ✅ | ✅ | ✅ | unchanged by B |

---

## Remaining Package A acceptance dependencies & Package C readiness

- **Outstanding (founder-gated, not a blocker):** a founder-authorised **production deploy** would surface to subscribers — the PricesAPI FE (Package A), the §1 label correction, the three Package B redesigns, and the dedicated Monitoring page — all currently preview-only and ahead of the production publish. Founder signed-in visual sighting of the preview remains the acceptance step this session cannot perform.
- **Package C** (My Store distinctive storefronts + Campaigns/Creative-Studio shell + Account/Subscription) is ready; it reuses the same foundation, preserves founder-only gating, and keeps creative-generation quality (PIA.01–11) separate. Est. 4–8 credits. **Package B is complete; Package C not started (awaiting authorization).**

**Controls honoured:** no Lovable overspend (~2 of 8); no provider spend; $0 cash. No production deploy. No auth records modified. Monitoring trial unchanged; Packages C/D/6, AWD.01 and PIA.01–11 preserved. GOLD DONE 11/22 preserved; launch units 49/38/19 unchanged; no GPD unit flipped.
