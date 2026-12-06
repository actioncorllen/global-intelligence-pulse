# BE388 (execution) — Controlled live CJ supplier verification (founder-authorized, ≤5 requests, $0)

**Executed:** 2026-12-06 · **Founder authorization:** option (a)+(c) — ≤5 CJ requests via the existing n8n credential + free daily quota, **max $0, no paid overage**. **Reuse-first; no new credential; no orders; no image search; no account upgrade; no Lovable credits; no rights change.** Nitro Cold Brew + ski-mask preserved. **GOLD 11/22 unchanged.**

## §1 Controlled execution — budget + per-call gate enforcement (not assumed)
Because the n8n path does **not** inherit the Supabase gate automatically, each point-consuming call was explicitly routed through `fn_cj_execute_gate` (which enforces emergency-stop → master switch → founder-only → endpoint allowlist → **budget consume** → **audit**) **before** the n8n HTTP call ran; the workflow executed only because both gate checks returned `allowed=true`.

**Demonstrated defect found + fixed (mig_405):** `fn_cj_execute_gate` (mig_404) read `v_consume->>'ok'`, but `fn_provider_budget_try_consume` returns `allowed`+`enforced` — so the chargeable branch could **never** authorize even with a valid budget. Fixed to require `allowed=true AND enforced=true` (a real consumed budget), which also keeps CJ fail-closed without a budget (CJ is non-metered, so `enforced=false` without a budget). Selftest extended to **7/7** incl. a dynamic BUDGETED_ALLOW + NO_BUDGET_AFTER_EXHAUST path.

**Audit trail (honest, complete):** `product.query` + `stock.query_by_vid` were first **refused** (`no_budget_or_exhausted`, pre-fix) then **authorized** (`authorized`, 1 point each) after the fix + a fresh 5-call GB budget. Budget consumed **2/5**.

**Points / cost (genuine, from CJ `pointsInfo`):** account daily pool **50,000 points**, `usedToday` 0 → 10 (`product/query`) → **20** (`stock/queryByVid`) = **10 points each, 20 total**. **$0 cash, no paid overage.** 4 CJ requests total (auth + setting/get free; 2 quota-metered), ≤5. Master switch was returned to **OFF** and the budget **closed** after completion (execution access disabled).

## §2 Genuine supplier verification — CJCZ1190110 / pid 1408008062874292224
Authoritative CJ `product/query` + `stock/queryByVid` (both `200 Success`), ingested via the existing pipeline `fn_ingest_cj_product_media` (`status: ok`, `variant_catalog_status: FRESH_PROBE_OK`):
- **Product:** "Small Eye Dash Cam Car DVR Recorder Camera With Wifi Full HD"; category *Automobiles & Motorcycles > Car Electronics > DVR & Dash Camera*; **supplier price $29.85** (suggest $75.23); weight 316 g; HS code 3926909090; listed 1794.
- **Exact variant (1):** vid `1408008064296161280`, variantSku `CJCZ119011001AZ`, **barcode `1598448174760`**, key "3.7V", 300×200×100 mm, 320 g, $29.85.
- **Warehouse stock:** `fn_cj_normalize_stock` + `fn_supplier_stock_state` → **OUT_OF_STOCK** (`BLOCKED_OUT_OF_STOCK`, not test-eligible): CJ warehouse **0**, factory-replenishable only (33,681). No US warehouse.
- **Official product-page link:** captured on the row (`product_url = https://cjdropshipping.com/product/1408008062874292224.html`); the **formal URL ledger** (`fn_record_supplier_product_url` / `fn_resolve_cj_product_url`) is **service-role/founder-session only** → still `UNRESOLVED` pending the founder's own authenticated recording (the resolver refuses to construct/invent — correct). CJ display rights remain `display=false` (supplier link recordable + analysable, not customer-displayable).
- **Authoritative supplier identity:** CJ exposes **no GTIN / manufacturer / model / supplier_id** (`supplierId: null`). Identity boundary holds.

**Strict resolver (no weakening):** `fn_resolve_cross_supplier_identity` / `fn_cross_supplier_exact_variant_check` require a **market-first `product_id`** to resolve an exact cross-supplier identity against. This supplier-first catalogue item has **no market-first counterpart**, and CJ provides no authoritative identifier, so a cross-supplier **EXACT** identity **cannot** be established (resemblance never establishes EXACT). The supplier-side variant evidence is genuinely **VERIFIED**; the cross-identity remains **UNRESOLVED** — honestly, not forced.

## §3 Supplier-first research — no market counterpart; preserved; market-backed candidate identified
With the verified specs, re-checked all authorized country-isolated market evidence: **no independent demand / observed-seller / local-price / saturation evidence exists for this dash cam** (0 market evaluations/competitors/opportunities; only stale eBay rows). Per directive, the dash cam's **supplier verification is preserved** (stored on its row) and it is **not** auto-qualified — opportunity remains **UNKNOWN**. CJ listing counts were **not** used as independent seller counts or demand. The genuinely **market-backed** candidate in the system remains the **ski-mask** (`56a6af36`, a market-first FastMoss opportunity with a CJ product-level match), whose only gap is exact-variant verification via the CJ merchant-portal sourcing **REVIEW** — **preserved**, not disturbed. No new discovery run was started.

## §4 Completion & security
- **Supplier state:** CJCZ1190110 = supplier-side variant **VERIFIED** + **OUT_OF_STOCK** + **no bound cross-identity** (no market counterpart). It does **not** surface as a customer opportunity (correct — no market-first product bound).
- **Frontend:** no change this cycle; the verified enrichment is on the supplier row and the existing supplier-state readers reflect it; nothing customer-facing changed.
- **Preserved:** Nitro Cold Brew `CJSPU958989970` (PENDING_EXTERNAL) + ski-mask `PREP-SKIMASK-GB-56a6af36-CJ2609290358281623700` (PREPARED) — untouched.
- **Execution access disabled:** `cj_live_calls_enabled=false`; CJ budget closed (0 active). Verification workflow archived.

## §5 Acceptance (original criteria only)
- **GPD.16 — NOT ACCEPTED.** The live chain (executor → gate/budget → CJ → ingest → stock engine) is now genuinely proven end-to-end on real data, but the **original exact-SKU-via-authoritative-identity** criterion is **not** met: no authoritative cross-supplier EXACT identity (CJ gives no GTIN/manufacturer; no market-first counterpart), and the verified variant is **OUT_OF_STOCK**.
- **GPD.19 — NOT ACCEPTED.** No verified-supplier **opportunity** (supplier-only item, no market demand, OUT_OF_STOCK) → the supplier-positive customer journey does not fire; browser sighting pending.
- **GPD.17 — NOT ACCEPTED + out of scope** (unchanged).
- **GOLD 11/22 unchanged.**

## Genuine external dependencies remaining
1. **Founder-session URL recording** for the canonical ledger (`fn_record_supplier_product_url`), if a formal CJ link is wanted for this product (optional; service-role/founder only).
2. **A market-backed candidate** for a true GPD.16/19 journey = the **ski-mask**, whose exact-variant confirmation is the founder's CJ **merchant-portal sourcing REVIEW** (prepared, not an API call).
3. The **cj-execute edge** still needs the founder-set `Strateloq_CJ_*` secret to run the same calls through the edge instead of the n8n reuse path (both are now proven controllable).

**Records:** mig_405 (gate fix, selftest 7/7) + this report + master Addendum 162 + Build Evidence BE388-EXEC + GOLD GPD.16/19 annotated. Next BE id (if needed): BE389.

---

## BE388 — Outstanding-requirements closeout (2026-12-06)

Founder acknowledged the BE388 execution and directed closing the four outstanding items. Completed reuse-first; dash cam OUT_OF_STOCK + UNKNOWN preserved; no duplicate work; no image search/orders/upgrades/rights changes; no weakened security.

**§2 Canonical supplier URL ledger — RESOLVED (authorized service-role pathway).** `fn_record_supplier_product_url` requires `request.jwt.claims.role='service_role'`; satisfied via a PostgREST `/rest/v1/rpc` call authenticated with the existing n8n Supabase service-role credential (`jMhzgwaHX9jwZ7rA`) — the same pathway existing ingest workflows use; **no auth bypass, no weakened permission.** Recorded URL `https://cjdropshipping.com/product/1408008062874292224.html` (CJ-confirmed canonical format from BE357, for the live-verified pid). `fn_resolve_cj_product_url` now returns **RESOLVED** (`validated=true`, source `stored_verified_url`), correctly associated with pid 1408008062874292224 / SKU CJCZ1190110. Workflow archived.

**§3 Supplier-first — market-backed candidate identified; no forcing.** Cross-referenced all **324** genuinely market-backed products (non-fixture country evidence in `product_market_evaluations`) against CJ supplier identity bindings: **exactly one** has an identifiable CJ supplier link — the **ski-mask** (`56a6af36 → CJ 2609290358281623700`, `SAME_PRODUCT_IDENTITY`, bound, **variant_verified=false**, GB/WATCH). Ran the strict supplier-candidate lookup over the cached catalogue for the strongest generic market-backed concepts (over-door organizer, cool-mist humidifier, red-light mask, kids nightlight projector): humidifier/mask/projector → **0 candidates**; over-door organizer → 4 **weak token-overlap** candidates (shoe rack, bathroom cabinet, cable box, pencil pouch — all `CANDIDATE_REQUIRES_VERIFICATION`, `authoritative_identity=false`, **unbound**; different products, correctly not bound). **Conclusion:** the dash cam has no market counterpart (supplier verification preserved, UNKNOWN); the single genuinely market-backed + supplier-linked candidate is the **ski-mask** — more suitable than the dash cam — and its only gap is exact-variant verification via the founder's CJ merchant-portal sourcing REVIEW. No match forced; no evidence manufactured; CJ listing counts not used as demand/sellers; country isolation preserved.

**§4 Frontend — verified visible/wired/functional; no credits.** `SupplierStatusBadge` (`src/components/business-discovery/supplier-status-badge.tsx`) is mounted in `product-explorer.tsx` (3 points), `market-explorer/product-country-explorer.tsx`, and `saved-products-monitor.tsx`; it consumes `supplier-state-contract.ts` (`get_product(s)_supplier_state`, `view_supplier_allowed`, gated `viewSupplierUrl`) with test coverage. This is exactly the surface that renders the supplier state + gated official link BE388 populated. **No genuinely-outstanding BE388-specific FE gap → 0 Lovable credits spent;** the Market/Supplier Discovery selector remains part of the broader queued 7-Dec Lovable assignment (not started, per directive).

**§5 Acceptance (original criteria).** **GPD.16/19 remain NOT ACCEPTED.** BE388-OUT raised readiness (canonical URL ledger resolved; executor/budget/stock chain proven live; market↔supplier cross-reference complete) but satisfied no original criterion: the dash cam has no market counterpart + is OUT_OF_STOCK + no authoritative cross-identity; the ski-mask is bound at product level but **variant-unverified** and no verified-supplier customer journey/browser sighting exists. **GPD.17 unchanged. GOLD 11/22 unchanged.**

**Exact remaining external dependency (single, precise):**
- **Dependency:** exact-variant verification of the ski-mask (`56a6af36` ↔ CJ `2609290358281623700`).
- **Evidence:** `commerce_cross_supplier_identity` row bound=true, `variant_verified=false`; prepared `cj_sourcing_requests` row `PREP-SKIMASK-GB-56a6af36-CJ2609290358281623700` (PREPARED_NOT_SUBMITTED).
- **Responsible party:** founder (CJ account holder).
- **Minimum action:** founder submits the prepared external listing via the CJ **merchant-portal sourcing REVIEW** (not an API call); on CJ's exact-variant confirmation, record via `fn_record_supplier_identity_confirmation` → strict resolver → EXACT, which would then let GPD.16/19 be re-assessed on genuine evidence.

Records: this closeout + master Addendum 163 + Build Evidence BE388-OUT + GOLD GPD.16/19 annotated. BE389 not started (awaiting founder approval).

---

## BE388 — Final verification (2026-12-06)

Founder directed a final verification pass (no BE389, no broader Lovable build). Completed work preserved; dash cam OUT_OF_STOCK + UNKNOWN unchanged.

**(2) Sourcing-input discrepancy corrected/confirmed.** The ski-mask opportunity `56a6af36` has **`product_url = NULL`** (identity_basis platform_id, source fastmoss) — it has **no verified external product URL**. Its only CJ URL (`https://cjdropshipping.com/product/2609290358281623700.html`) is the **supplier catalogue link** (display-gated), **not** an external sourcing input. The executor gate **rejects** that CJ catalogue URL as a sourcing input (`invalid_sourcing_input_cj_catalogue_url`, allowed=false) — so it is structurally impossible to invent an external URL or submit the CJ catalogue URL as an external sourcing request. The ski-mask path remains the founder's CJ **merchant-portal sourcing REVIEW** (external-listing submission), never an API `sourcing/create`.

**(3) CJ correspondence reconciled; awaiting authoritative variant info.** Recorded state: CJ offered (2026-11-29) to review a submitted external listing for the ski-mask (merchant-portal REVIEW; `PREP-SKIMASK-GB-56a6af36-CJ2609290358281623700`, PREPARED_NOT_SUBMITTED); the API `product/sourcing/query` does not accept the dashboard-format sourcing ID; Nitro Cold Brew `CSPU958989970` remains PENDING_EXTERNAL. **No new authoritative exact-variant information has arrived** (Gmail is de-authorized this session, so new CJ email cannot be read here). The system awaits CJ's authoritative variant confirmation — external dependency.

**(4) Signed-in browser verification — attempted; genuinely blocked (reported separately).** The app's public landing renders correctly (Strateloq marketing page). The **signed-in** workspace (supplier evidence, supplier status, gated supplier links, UNKNOWN/OUT_OF_STOCK states) is behind Supabase auth. From this session: the published app host is **blocked at the egress proxy (403)**, the preview returns **401**, there are **no in-session login credentials**, and Gmail is de-authorized (no magic-link). A login was **not** fabricated and **no** session was injected (that would weaken security). What was verified instead, authoritatively, matching exactly what the signed-in UI renders:
  - The driving RPCs: `fn_product_supplier_state(founder, ski-mask, GB)` → `SUPPLIER_UNKNOWN`, `view_supplier_allowed=false`, `supplier_url=null` (NO_VALID_CJ_MATCH, exact_verified=false, discovery_access=UNAFFECTED); cross-tenant (`get_products_supplier_state` path) → `PRODUCT_NOT_FOUND`.
  - The FE gate: `supplier-state-contract.ts` never constructs a supplier URL and exposes one only when the server returns `view_supplier_allowed=true`; `viewSupplierUrl()` returns a link only for `VERIFIED_SUPPLIER + allowed + https`; `SupplierStatusBadge` renders "View Supplier" only through that gate. Tested (`supplier-status-badge.test.tsx`).
  → The **live signed-in sighting** (the original GPD.19 criterion) is the remaining external dependency; the authenticated browser test steps already exist (prior GPD.19 authenticated test script).

**(5) Frontend defects — none demonstrated; 0 Lovable credits.** The supplier surface is present, wired and tested; the "View Supplier" link is correctly gated; UNKNOWN renders via the badge; OUT_OF_STOCK is a stock/economics state (founder economics side), not a customer supplier-badge state (by design). No BE388-specific FE defect demonstrated → no credits spent, no retest needed.

**(6) Access control verified (subscribers cannot access unauthorized supplier links or founder-only).** No supplier link is exposed to anyone (zero verified suppliers; the gate holds); cross-tenant supplier state returns `PRODUCT_NOT_FOUND` (tenant isolation); `fn_is_founder_uid` denies non-founders (false) and permits the founder (true) — founder-only functionality stays gated by that predicate (BE346/BE368, preserved).

**(7) Tracker reconciled** (Build Evidence BE388-FINAL + GPD.16/19 annotated) — no duplication of prior evidence.

**(8) Remaining external dependencies — separate from completed engineering:**
  - **D1 — Signed-in browser sighting (GPD.19).** *Dependency:* an authenticated session in the deployed app, reachable from a test runner. *Evidence:* published host 403 at the proxy; preview 401; no in-session credentials. *Responsible party:* founder. *Minimum action:* provide a subscriber + founder test login (and allow the app host) so the existing authenticated browser test can run signed-in across desktop/mobile — **or** the founder runs that test script themselves and relays the sighting.
  - **D2 — Ski-mask exact-variant verification (GPD.16).** *Dependency:* CJ's authoritative exact-variant determination. *Evidence:* `commerce_cross_supplier_identity` bound=true / variant_verified=false; `PREP-SKIMASK-GB-56a6af36-CJ2609290358281623700` PREPARED. *Responsible party:* founder (CJ account holder). *Minimum action:* submit the prepared external listing via the CJ merchant-portal sourcing REVIEW; on CJ confirmation → `fn_record_supplier_identity_confirmation` → strict resolver → EXACT.

**Acceptance: GPD.16 / GPD.19 remain NOT ACCEPTED** (no genuine new evidence satisfies the original criteria). **GPD.17 unchanged. GOLD 11/22 unchanged.** No code/migration change this pass. BE389 not started.

---

## BE388 — Ski-mask Discovery-absence root cause + founder browser verification (2026-12-06)

The founder completed genuine signed-in desktop verification on the live site (workspace access; DE→UK country switch; UK Product Discovery shows 10 products; "Supplier Not Yet Verified" badges render; no unverified supplier links on the cards) and asked why the ski-mask opportunity `56a6af36` (CJ PID `2609290358281623700`) is absent from the UK list.

**Root cause: INTENTIONAL (rights-safe exclusion), not a defect.** Traced the ski-mask from the DB through the real published query (`fn_product_explorer`, the customer Product Discovery feed). Three independent, intentional reasons:

1. **Display-image rights gate (primary).** The customer explorer shows customers **only products with a verified DISPLAY-rights-cleared image**; products whose images are REFERENCE/NONE are dropped — enforced server-side (`fn_product_explorer` v5, `hidden_pending_image`) **and** client-side (`product-explorer-contract.ts` filters to items with a DISPLAY cover / signed research asset). The ski-mask's only image (`product_image_assets`) is `rights_state = PROVIDER_DISCOVERY_REFERENCE` (source FASTMOSS), `availability = UNAVAILABLE` — a reference-only image, **not display-cleared**; its CJ media is a supplier catalog video `usage_permission = REFERENCE_ONLY`, `is_launch_safe = false` (copyright=1 → advertising/commercial rights not established). So it has **no display-cleared image** → correctly hidden from customers.
2. **No scored opportunity.** The ski-mask has **0 rows** in `commerce_product_opportunities` (`product_role = candidate`, never scored into a ranked opportunity), so it would not appear in a scored discovery feed regardless.
3. **Retired source.** FastMoss is a **retired discovery source** (quarantined from the active customer surface); the ski-mask is FastMoss-sourced (`source_store = fastmoss`).

Tenant visibility is **not** the cause: the ski-mask is `TENANT_PRIVATE` in the founder's own tenant (`user_id = 7c8ddf9d…`). Freshness/filters/pagination are not the cause (the 10 shown products carry DISPLAY-cleared covers from a rights-cleared research-display source; the founder's GB tenant image rows are all `PROVIDER_DISCOVERY_REFERENCE` (38) or `MARKETPLACE_PUBLIC_LISTING` (4) — reference-only).

**(4) Where the founder can legitimately inspect it.** The product and its supplier evidence are retained in the founder's tenant; the supplier evidence is inspectable server-side via `fn_product_supplier_state` (`SUPPLIER_UNKNOWN`; `view_supplier_allowed=false`; `supplier_url=null`; honest message + recommendation). It is deliberately **not** surfaced in any customer UI (not Discovery, not Saved — it has no scored opportunity and no display-cleared image, so it cannot be saved either). To legitimately surface it in the customer Discovery UI it would need a **display-rights-cleared image** — unavailable from the FastMoss/CJ reference-only sources, producible only through the **founder-only Creative Studio** (an original, rights-safe image) — and even then the supplier stays `SUPPLIER_UNKNOWN` until the CJ exact-variant REVIEW. No shortcut was taken.

**(5) Not defective → no fix, 0 Lovable credits.** The exclusion is the rights-safe design working correctly (display-image rights gate + retired FastMoss source + no scored opportunity). **(6) No bypass** of commercial rights, release gates or strict supplier verification was performed to make the product visible.

**(7) Founder browser verification recorded (genuine).** The founder's signed-in desktop sighting is the long-pending **GPD.19 browser evidence for the honest/unverified-candidate journey**: in production, the supplier status renders as "Supplier Not Yet Verified" and **no unverified supplier link is shown** — matching the server (`fn_product_supplier_state` → not VERIFIED → `view_supplier_allowed=false`) and the FE gate (`viewSupplierUrl` → null). This strengthens the honest journey; GPD.19's **original** criterion (the supplier-POSITIVE journey: verified supplier → View Supplier → Save → Monitor) still requires a genuinely verified supplier, which does not yet exist, so **GPD.19 remains NOT ACCEPTED**. GPD.16 unchanged. GOLD 11/22 unchanged.

**Resolution:** no change required (intentional, rights-correct). The ski-mask's two external dependencies are unchanged: a display-rights-cleared image to surface it in Discovery (founder-only Creative Studio original), and the CJ merchant-portal exact-variant REVIEW to verify the supplier. No code/migration/credits this pass. BE389 not started.
