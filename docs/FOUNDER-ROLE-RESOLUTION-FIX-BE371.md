# BE371 — Canonical founder-role resolution fix (My Store / My Campaigns / Creative Studio restored)

**Executed:** 2026-12-07 · Founder live sighting showed Supplier research + the leather-patch card + 20-variant count, but Creative Studio, the individual variant rows, My Store and My Campaigns were all absent. Branch `claude/sharp-archimedes-n0l0tl`. Production `https://pulse-implementation.lovable.app`, FE commit `5f01aa5` (deployed, `is_published=true`), **2.5 Lovable credits**. **No backend/config/secret changes, no provider calls, no generation, $0 spend.** GOLD grid unchanged (11/22). **Unit 3.09 stays OPEN** until the founder's signed-in browser sighting. BE369/BE389 not started.

---

## 1. Root cause (shared founder-role resolution defect — frontend)

All four missing surfaces share a single frontend signal: `useIsFounder()` from `src/hooks/use-founder-status.ts`. `CreativeStudioPanel` returns `null` when `!isFounder` (so its heading **and** the variant rows disappear), and the sidebar + mobile-nav hide **My Store** and **My Campaigns** on the same boolean. The Supplier research card itself is entitlement-gated (not founder-gated), which is why it rendered.

`useIsFounder` derived founder status from the **invitation-issuance** edge `list-issuable-applications`, which enforces an exact-match CORS origin allowlist (`ISSUANCE_ALLOWED_ORIGINS`). Production edge logs show **every** call to it is an `OPTIONS` preflight returning **403** (incl. the founder's 15:12 live session) — the browser's Origin (`https://pulse-implementation.lovable.app`) is not in that issuance allowlist, so the preflight is rejected and the GET never runs → the hook's query fails → `data` undefined → `useIsFounder()=false`.

Meanwhile the **canonical** founder authority is correct and unchanged: `fn_is_founder_uid('7c8ddf9d-…')=true`; `founder_principals` holds exactly that one active row; `fn_is_founder()` exists, uses `auth.uid()`, is granted to `authenticated`, returns **true** for the founder, and is the same authority the server-side Creative Studio gates (BE346/BE350) enforce. So this was **not** entitlement, **not** the founder role, **not** the variant pipeline (backend returns 20 for the founder), and **not** `FOUNDER_ISSUER_AUTH_USER_IDS`.

## 2. Fix (one file; canonical authority; non-weakening)

`src/hooks/use-founder-status.ts` now resolves founder status from the canonical RPC `supabase.rpc("fn_is_founder")`:
- **Fail-closed:** RPC error, missing session, or loading → `false`.
- **Scoped per authenticated user:** the react-query key includes the current `auth.uid()` (`[...FOUNDER_STATUS_QUERY_KEY, userId]`) and the query is `enabled` only with a user id — so founder status cannot carry across logout/login/account changes (a switched account reads a different cache entry; a logged-out session returns false).
- **Interface unchanged:** `useIsFounder(): boolean` and the `FOUNDER_STATUS_QUERY_KEY` export are preserved; all consumers and mocks keep working. No other component changed.

**Security preserved (per the founder's restrictions):** `ISSUANCE_ALLOWED_ORIGINS` and `FOUNDER_ISSUER_AUTH_USER_IDS` were **not** touched; invitation-issuance security is unchanged; no new founder privileges; the authoritative server-side founder gates remain the security boundary (this hook is presentation only); tenant isolation, country isolation and Product Asset Lock untouched. Invitation issuance from this production origin remains a **separate** security-config decision, intentionally left to the founder.

## 3. Verification

- **Targeted real-hook tests (new `src/hooks/use-founder-status.test.tsx`): 8/8** — authenticated founder → true; approved founding member / active paying subscriber / expired-unpaid subscriber / unapproved account → false (four named cases); unauthenticated → false and RPC not called; RPC error → false (fail-closed); founder→subscriber account change → false with no stale `true` (per-user key proven).
- **Full FE suite 1,178/1,178 (132 files), typecheck + production build pass.**
- **Backend re-confirmed:** `fn_is_founder_uid('7c8ddf9d-…')=true`; `founder_principals` = 1 active row.
- **Deploy confirmed:** `is_published=true`, `latest_commit_sha=5f01aa5`.
- **Not done (honest):** the signed-in browser sighting is the founder's acceptance (no impersonation); I did not exercise the live hook under a founder browser session.

## 4. Founder browser verification (desktop + mobile), signed in at `https://pulse-implementation.lovable.app`

1. Hard-refresh once (the previous founder status may be cached for a few minutes). Confirm the sidebar now shows **My Store** and **My Campaigns**.
2. **Products → source switch → Supplier research →** open the **Leather Patch** card → confirm **Creative Studio** now renders with the **20 individual variant rows** (each with SKU, supplier, "Rights pending/Pending" badge); generation stays gated ("a customer-owned or licensed product image is required").
3. Confirm **FounderGuard** routes work: open `/workspace_/creative` (Create an ad) and any founder-only route — no "not authorised" redirect.
4. Confirm **Supplier research**, **My research** and **Shared Catalogue** all still work (no regression).
5. **Mobile width:** confirm My Store / My Campaigns appear in the mobile nav and the Creative Studio variant rows render.
6. Negative check (optional): as a **non-founder subscriber**, confirm My Store / My Campaigns / Creative Studio generation remain hidden.

**Acceptance = true** when My Store, My Campaigns, Creative Studio, the individual variant rows, FounderGuard routes, and desktop+mobile nav are all restored for the founder, with non-founders still blocked.

## 5. Records & safety

- **2.5 Lovable credits** (one coordinated one-file build + tests + deploy). No backend migration, no edge/secret/config change, no provider calls, no generation, $0 provider spend. mig_411–414 not touched; BE351/BE370/BE371/EXT2/EXT2v/UNIFIED-FE not repeated.
- Records: this report + master Addendum 177 + Build Evidence row BE371-FOUNDER-HOOK. GOLD 11/22 unchanged. **Unit 3.09 OPEN** pending the founder sighting. BE369/BE389 not started.
