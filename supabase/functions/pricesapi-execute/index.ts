// STRATELOQ — PricesAPI OPERATIONAL adapter (Addendum 231 / PA.01–PA.12, PA-I.*, PA-R.*).
//
// ISOLATED, FAIL-CLOSED by construction. NOT customer-facing acquisition for subscribers. Reuses existing
// provider governance (provider_call_budget + provider_call_ledger + discovery_orchestration_control emergency
// stop). Credentials stay server-side (PRICESAPI_API_KEY env) and are NEVER returned or logged.
//
// ─── AUTHORIZATION (PA-R.01) ───────────────────────────────────────────────────────────────────────────
// Acquisition (any billable or management provider call) requires a SERVER-HELD authorization secret. Two
// SEPARATE, server-controlled authorization principals, each bound to an ACTIVE PRICESAPI budget row:
//   • FOUNDER-EVAL   — header x-pulse-eval; sha256 == approval_key of an ACTIVE, non-expired, FOUNDER-OWNED
//                      PRICESAPI budget row (fn_is_founder_uid). Founder-initiated research/eval.
//   • AUTOMATED-RSCH — header x-pulse-automation; sha256 == approval_key of an ACTIVE, non-expired PRICESAPI
//                      budget row whose market tag is 'AUTOMATION' (a DISTINCT server authorization, NOT the
//                      founder's personal eval token). Used by scheduled-monitoring automation (completion
//                      checks) with its own bounded sub-ceiling, counted within the cumulative 1,500 ceiling.
// A caller with neither secret is refused. If an authenticated END-USER JWT (role=authenticated, i.e. a
// subscriber) is presented WITHOUT a server secret, the refusal is the explicit subscriber_acquisition_forbidden
// — subscribers CANNOT invoke provider acquisition directly; they read persisted derived evidence through the
// rights-gated reader RPCs (fn_own_product_country_explorer / fn_pricesapi_research_read) only. The actual
// incoming caller principal (decoded JWT sub, recorded as UNVERIFIED for audit) is written to the ledger so
// authorization is not attributed to budget ownership alone. verify_jwt stays false (server-to-server design);
// positive authorization is via server-held secrets only, never an unverified JWT.
//
//   • ZERO-CREDIT-READ (governance correction) — a THIRD, narrowly-scoped authorization that works even when
//     NO chargeable/automation budget is active. It is resolved ONLY when (a) no chargeable principal matched
//     AND (b) the requested action is a verified zero-credit READ (limits | catalog). It matches a server-held
//     secret (x-pulse-eval OR x-pulse-automation) against a FOUNDER-OWNED, ACTIVE, non-expired PRICESAPI budget
//     row EXPLICITLY tagged market='ZEROCREDIT_READS' (max_calls=0 — it can authorize NO spend). It can NEVER
//     reach a billable branch (limits/catalog return before any reserve). This fixes the defect where inactive
//     CHARGEABLE budgets blocked the free /account/limits + /products/catalog probes, WITHOUT weakening the
//     fail-closed, founder-only, active-budget gate on every chargeable operation. Emergency-stop, tenant
//     isolation, rate limits and the action allowlist still apply.
//
// ─── GATE ORDER (before any PricesAPI HTTP call) ───────────────────────────────────────────────────────
//   1. server config present (SUPABASE_URL + SERVICE_ROLE_KEY)                 -> else 500
//   2. PRICESAPI_API_KEY present                                               -> else refuse secret_missing
//   3. authorization principal resolved (founder-eval OR automated-research,   -> else refuse (subscriber_
//      OR zero-credit-read for limits|catalog)                                    acquisition_forbidden if an
//      authenticated-user JWT was presented, else unauthorized/missing)
//   4. discovery_orchestration_control.emergency_stop == false                 -> else refuse
//   5. action in {limits, catalog, search, snapshot, history, schedules}       -> else refuse action_not_allowed
//      (a zero-credit-read principal is restricted to {limits, catalog})
//
// ─── CREDITS ───────────────────────────────────────────────────────────────────────────────────────────
// Per PricesAPI docs: limits + catalog (identity lookup) + ALL schedule management (list/get/create/update/
// pause/remove/settings) + the background scheduled refreshes themselves = 0 credits. Billable: search
// 2cr/product-with-offers; snapshot 1cr; history 1cr/day-with-offers. Billable calls charge the provider-reported
// credits_used (concurrency-safe; /account/limits delta recorded for transparency only — never charges),
// reserved-then-reconciled atomically (mig_433/436 fn_pricesapi_budget_reserve / fn_pricesapi_budget_reconcile,
// FOR UPDATE row lock). Billable calls REQUIRE a single-use x-pulse-nonce (replay protection). Schedule
// management + limits + catalog never reserve/charge.
//
// Auth discrepancy (dashboard x-api-key vs docs Authorization: Bearer) RESOLVED on the free limits endpoint:
// try x-api-key first, fall back to Bearer; the working mode is reused for the paired call.

import { createClient } from "jsr:@supabase/supabase-js@2";

const BASE = "https://api.pricesapi.io/api/v1";
const ALLOWED = ["limits", "catalog", "search", "snapshot", "history", "schedules"] as const;
type Action = (typeof ALLOWED)[number];
const SCHEDULE_OPS = ["list", "get", "create", "update", "remove", "settings_get", "settings_set"] as const;
const ZERO_CREDIT_READ_ACTIONS: readonly string[] = ["limits", "catalog"];

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

async function sha256Hex(s: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

// Decode a JWT payload WITHOUT verifying the signature. Used ONLY to label the apparent caller for audit and to
// detect an authenticated end-user (role=authenticated) for the explicit subscriber refusal — never to GRANT.
function decodeJwtClaims(bearer: string): { sub?: string; role?: string } | null {
  try {
    const t = bearer.replace(/^Bearer\s+/i, "").trim();
    const parts = t.split(".");
    if (parts.length !== 3) return null;
    const payload = JSON.parse(atob(parts[1].replace(/-/g, "+").replace(/_/g, "/")));
    return { sub: payload?.sub, role: payload?.role };
  } catch { return null; }
}

// Defensive normalization of the catalogue identity response. We do not assume the exact provider envelope
// (the live 0-credit call reveals it); we extract identity fields ONLY. image_url is intentionally NOT surfaced
// for display (Product Asset Lock) — identity/coverage fields only. A catalogue entry is an identity CANDIDATE;
// it never, by itself, proves exact product or variant identity.
function normalizeCatalog(raw: unknown): Array<Record<string, unknown>> {
  if (!raw || typeof raw !== "object") return [];
  const r = raw as Record<string, any>;
  const arr: any[] = Array.isArray(r) ? r
    : Array.isArray(r.data) ? r.data
    : Array.isArray(r.products) ? r.products
    : Array.isArray(r.results) ? r.results
    : Array.isArray(r.items) ? r.items
    : Array.isArray(r?.data?.products) ? r.data.products
    : [];
  return arr.slice(0, 20).map((it) => ({
    id: it?.id ?? it?.pricesapi_id ?? it?.pricesapiId ?? null,
    id_type: it?.id_type ?? it?.idType ?? (it?.id ? "pricesapi" : null),
    catalog_id: it?.catalog_id ?? it?.catalogId ?? it?.catalog ?? null,
    title: it?.title ?? it?.name ?? it?.product_name ?? null,
    brand: it?.brand ?? it?.manufacturer ?? null,
    category_id: it?.category_id ?? it?.categoryId ?? null,
    category: it?.category ?? it?.category_name ?? null,
    status: it?.status ?? null,
    seller: it?.seller ?? it?.retailer ?? it?.store ?? null,
    coverage: it?.coverage ?? it?.summary ?? it?.data_summary ?? it?.dataSummary ?? null,
    has_offers_hint: it?.has_offers ?? it?.offers_count ?? (Array.isArray(it?.offers) ? it.offers.length : null) ?? null,
  }));
}

async function readLimits(key: string, preferMode?: "x-api-key" | "bearer"): Promise<{
  ok: boolean; mode?: "x-api-key" | "bearer"; remaining?: number; resets_at?: string | null;
  raw?: unknown; statuses?: Record<string, number>; reason?: string;
}> {
  const modes: Array<"x-api-key" | "bearer"> = preferMode ? [preferMode] : ["x-api-key", "bearer"];
  const statuses: Record<string, number> = {};
  for (const mode of modes) {
    const headers: Record<string, string> = { "accept": "application/json" };
    if (mode === "x-api-key") headers["x-api-key"] = key; else headers["authorization"] = `Bearer ${key}`;
    try {
      const r = await fetch(`${BASE}/account/limits`, { headers });
      statuses[mode] = r.status;
      if (r.ok) {
        const j = await r.json().catch(() => ({})) as Record<string, any>;
        const credits = (j?.credits ?? j?.data?.credits ?? {}) as Record<string, any>;
        const remaining = Number(credits?.remaining ?? credits?.available ?? j?.remaining);
        const resets_at = credits?.resets_at ?? credits?.reset_at ?? j?.resets_at ?? null;
        return { ok: true, mode, remaining: Number.isFinite(remaining) ? remaining : undefined, resets_at: resets_at ?? null, raw: j, statuses };
      }
    } catch (_e) { statuses[mode] = -1; }
  }
  return { ok: false, statuses, reason: "auth_failed_or_unreachable" };
}

// Provider request with the resolved auth mode. Returns status + parsed json.
async function providerFetch(key: string, mode: "x-api-key" | "bearer", method: string, path: string, body?: unknown) {
  const headers: Record<string, string> = { "accept": "application/json" };
  if (mode === "x-api-key") headers["x-api-key"] = key; else headers["authorization"] = `Bearer ${key}`;
  const init: RequestInit = { method, headers };
  if (body !== undefined) { headers["content-type"] = "application/json"; init.body = JSON.stringify(body); }
  const r = await fetch(`${BASE}${path}`, init);
  const j = await r.json().catch(() => null);
  return { status: r.status, json: j };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ ok: false, reason: "method_not_allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) return json({ ok: false, reason: "server_misconfigured" }, 500);
  const db = createClient(url, serviceKey);

  const key = Deno.env.get("PRICESAPI_API_KEY") ?? "";
  const secretPresent = key.length > 0;

  let p: Record<string, unknown>;
  try { p = await req.json(); } catch { return json({ ok: false, reason: "bad_json" }, 400); }
  const action = String(p.action ?? "") as Action;

  // --- Caller identity (audit) + subscriber detection (never used to GRANT) ---
  const authzHdr = req.headers.get("authorization") ?? "";
  const claims = authzHdr ? decodeJwtClaims(authzHdr) : null;
  const callerSub = claims?.sub ?? null;               // UNVERIFIED — audit only
  const callerIsAuthenticatedUser = claims?.role === "authenticated";

  // --- Gate 3: resolve a SERVER-HELD authorization principal (founder-eval OR automated-research) ---
  const evalHdr = (req.headers.get("x-pulse-eval") ?? "").trim();
  const autoHdr = (req.headers.get("x-pulse-automation") ?? "").trim();
  let budget: Record<string, any> | undefined;
  let principal: "founder_eval" | "automated_research" | "zero_credit_read" | null = null;
  let zeroCreditOnly = false;

  if (evalHdr) {
    const evalHash = await sha256Hex(evalHdr);
    const { data: budgets, error: bErr } = await db.from("provider_call_budget")
      .select("id,provider,user_id,market,max_calls,consumed_calls,active,expires_at,approval_key")
      .eq("provider", "PRICESAPI").eq("active", true).eq("approval_key", evalHash)
      .neq("market", "ZEROCREDIT_READS").limit(1);
    if (bErr) return json({ ok: false, reason: "gate_error", detail: bErr.message }, 200);
    const b = budgets && budgets[0];
    if (b) {
      if (b.expires_at && new Date(b.expires_at).getTime() <= Date.now()) return json({ ok: false, reason: "budget_expired" }, 200);
      if (!b.user_id) return json({ ok: false, reason: "budget_not_founder_owned" }, 401);
      const { data: isFounder, error: fErr } = await db.rpc("fn_is_founder_uid", { p_auth_user_id: b.user_id });
      if (fErr) return json({ ok: false, reason: "founder_check_error", detail: fErr.message }, 200);
      if (isFounder !== true) return json({ ok: false, reason: "budget_not_founder_owned" }, 401);
      budget = b; principal = "founder_eval";
    }
  }
  if (!principal && autoHdr) {
    const autoHash = await sha256Hex(autoHdr);
    const { data: budgets, error: aErr } = await db.from("provider_call_budget")
      .select("id,provider,user_id,market,max_calls,consumed_calls,active,expires_at,approval_key")
      .eq("provider", "PRICESAPI").eq("active", true).eq("market", "AUTOMATION").eq("approval_key", autoHash).limit(1);
    if (aErr) return json({ ok: false, reason: "gate_error", detail: aErr.message }, 200);
    const b = budgets && budgets[0];
    if (b) {
      if (b.expires_at && new Date(b.expires_at).getTime() <= Date.now()) return json({ ok: false, reason: "automation_authorization_expired" }, 200);
      budget = b; principal = "automated_research";
    }
  }
  // --- Gate 3 (governance correction): ZERO-CREDIT-READ authorization. Resolved ONLY when no chargeable
  //     principal matched AND the action is a verified zero-credit read. Matches a server-held secret against
  //     a FOUNDER-OWNED, ACTIVE, non-expired, EXPLICITLY-TAGGED market='ZEROCREDIT_READS' row (max_calls=0).
  //     Authorizes ONLY limits|catalog — it can never reach a billable branch. Does NOT weaken the chargeable
  //     fail-closed gate (billable ops still require an active chargeable/automation budget above). ---
  if (!principal && ZERO_CREDIT_READ_ACTIONS.includes(action)) {
    const z = evalHdr || autoHdr;
    if (z) {
      const zHash = await sha256Hex(z);
      const { data: zb, error: zErr } = await db.from("provider_call_budget")
        .select("id,provider,user_id,market,max_calls,consumed_calls,active,expires_at,approval_key")
        .eq("provider", "PRICESAPI").eq("active", true).eq("market", "ZEROCREDIT_READS").eq("approval_key", zHash).limit(1);
      if (zErr) return json({ ok: false, reason: "gate_error", detail: zErr.message }, 200);
      const b = zb && zb[0];
      if (b && (!b.expires_at || new Date(b.expires_at).getTime() > Date.now()) && b.user_id) {
        const { data: isFounder, error: fErr } = await db.rpc("fn_is_founder_uid", { p_auth_user_id: b.user_id });
        if (fErr) return json({ ok: false, reason: "founder_check_error", detail: fErr.message }, 200);
        if (isFounder === true) { budget = b; principal = "zero_credit_read"; zeroCreditOnly = true; }
      }
    }
  }
  if (!principal) {
    // Fail closed. If an authenticated end-user (subscriber) JWT was presented without a server secret, make the
    // refusal explicit: subscribers cannot invoke provider acquisition directly.
    if (callerIsAuthenticatedUser) return json({ ok: false, reason: "subscriber_acquisition_forbidden", note: "subscribers read persisted derived evidence via the rights-gated reader; they cannot invoke PricesAPI acquisition" }, 403);
    if (!evalHdr && !autoHdr) return json({ ok: false, reason: "missing_authorization" }, 401);
    return json({ ok: false, reason: "unauthorized_token" }, 401);
  }

  // --- Gate 4: emergency stop (applies to every principal, zero-credit included) ---
  const { data: ctrl } = await db.from("discovery_orchestration_control").select("emergency_stop").eq("singleton", true).limit(1);
  if (ctrl && ctrl[0] && ctrl[0].emergency_stop === true) return json({ ok: false, reason: "emergency_stop_engaged" }, 200);

  // --- Gate 2 (after identity so the refusal is only visible to an authorized caller) ---
  if (!secretPresent) return json({ ok: false, reason: "secret_missing_fail_closed" }, 200);

  // --- Gate 5: action allowlist (+ zero-credit-read scope restriction) ---
  if (!ALLOWED.includes(action)) return json({ ok: false, reason: "action_not_allowed", allowed: ALLOWED }, 400);
  if (zeroCreditOnly && !ZERO_CREDIT_READ_ACTIONS.includes(action)) {
    return json({ ok: false, reason: "zero_credit_read_scope_only", allowed: ZERO_CREDIT_READ_ACTIONS }, 403);
  }

  const budgetId = String(budget!.id);
  const budgetOwnerUid = budget!.user_id ? String(budget!.user_id) : null;
  const remainingBudget = Number(budget!.max_calls) - Number(budget!.consumed_calls);

  async function writeLedger(detail: Record<string, unknown>, market: string | null) {
    try {
      await db.from("provider_call_ledger").insert({
        provider: "PRICESAPI", user_id: budgetOwnerUid, market, budget_id: budgetId, enforced: true,
        detail: { ...detail, principal, caller_sub_unverified: callerSub },
      });
    } catch (_e) { /* best-effort; never leaks key */ }
  }

  // ---------------- FREE: account limits ----------------
  if (action === "limits") {
    const lim = await readLimits(key);
    await writeLedger({ action: "limits", cost_credits: 0, free: true, auth_mode: lim.mode ?? null, auth_statuses: lim.statuses ?? null, remaining_free_credits: lim.remaining ?? null, resets_at: lim.resets_at ?? null, ok: lim.ok }, null);
    return json({
      ok: lim.ok, action, free: true, secret_present: true, principal,
      auth_mode_resolved: lim.mode ?? null, auth_statuses: lim.statuses ?? null,
      remaining_free_credits: lim.remaining ?? null, resets_at: lim.resets_at ?? null, entitlements_raw: lim.raw ?? null,
      budget: { id: budgetId, market: budget!.market, credit_ceiling: Number(budget!.max_calls), credits_consumed: Number(budget!.consumed_calls), credits_remaining_in_ceiling: remainingBudget },
      emergency_stop: false,
      note: "FREE /account/limits; resolves x-api-key vs Bearer; zero credits; key never returned",
      reason: lim.ok ? undefined : (lim.reason ?? "limits_failed"),
    });
  }

  // ---------------- FREE: catalogue identity lookup (0 credits per provider docs) ----------------
  // GET /products/catalog?q=&market=[&seller=][&page=] — returns PricesAPI stable identifiers (id + id_type,
  // catalog_id), title/brand/category and a coverage summary, NO prices/offers. A catalogue match is an identity
  // CANDIDATE only; exact/variant identity is decided downstream by the identity-resolution engine, never by a
  // catalogue id alone. 30 requests/min (provider) — a local guard refuses above that to stay within the limit.
  if (action === "catalog") {
    const market = typeof p.market === "string" ? p.market.trim().toLowerCase() : "";
    if (!/^[a-z]{2}$/.test(market)) return json({ ok: false, reason: "market_must_be_iso2_lowercase" }, 400);
    const q = typeof p.q === "string" ? p.q.trim() : "";
    if (!q) return json({ ok: false, reason: "q_required" }, 400);
    if (q.length > 300) return json({ ok: false, reason: "q_too_long" }, 400);
    const seller = typeof p.seller === "string" ? p.seller.trim() : "";
    let page = Number.isInteger(p.page) ? Number(p.page) : 1;
    if (page < 1) page = 1; if (page > 20) page = 20;

    // Local 30/min rate guard (respects the provider's documented catalogue rate limit; fail-safe).
    let recentCatalog = 0;
    try {
      const { count } = await db.from("provider_call_ledger")
        .select("id", { count: "exact", head: true })
        .eq("provider", "PRICESAPI")
        .gte("created_at", new Date(Date.now() - 60000).toISOString())
        .contains("detail", { action: "catalog" });
      recentCatalog = typeof count === "number" ? count : 0;
    } catch (_e) { recentCatalog = 0; }
    if (recentCatalog >= 30) {
      await writeLedger({ action: "catalog", cost_credits: 0, free: true, refused: "rate_limit_local_guard", recent_1min: recentCatalog }, market);
      return json({ ok: false, reason: "catalog_rate_limit_local_guard", limit_per_min: 30, recent_1min: recentCatalog }, 200);
    }

    const lim = await readLimits(key);
    if (!lim.ok || !lim.mode) return json({ ok: false, reason: "cannot_resolve_auth", auth_statuses: lim.statuses ?? null }, 200);
    const qs = new URLSearchParams({ q, market });
    if (seller) qs.set("seller", seller);
    if (page !== 1) qs.set("page", String(page));

    let status = 0; let result: unknown = null; let callError: string | null = null;
    try { const r = await providerFetch(key, lim.mode, "GET", `/products/catalog?${qs.toString()}`); status = r.status; result = r.json; }
    catch (e) { callError = String(e); }
    const candidates = normalizeCatalog(result);
    await writeLedger({ action: "catalog", cost_credits: 0, free: true, http_status: status, call_error: callError, market, q, seller: seller || null, page, candidate_count: candidates.length }, market);
    return json({
      ok: callError == null && status >= 200 && status < 300, action, market, free: true, principal,
      http_status: status, q, seller: seller || null, page, candidate_count: candidates.length,
      candidates, result,
      note: "0-credit catalogue identity lookup; stable ids/catalog_id + coverage only, NO prices/offers; a catalogue id does NOT prove exact product or variant identity (decided by the identity-resolution engine); image_url not surfaced (Product Asset Lock); key never returned",
      call_error: callError,
    });
  }

  // ---------------- FREE: schedules management (0 credits per provider docs) ----------------
  if (action === "schedules") {
    const op = String(p.op ?? "") as (typeof SCHEDULE_OPS)[number];
    if (!SCHEDULE_OPS.includes(op)) return json({ ok: false, reason: "schedule_op_not_allowed", allowed: SCHEDULE_OPS }, 400);
    // Resolve auth mode via the free limits endpoint (no spend).
    const lim = await readLimits(key);
    if (!lim.ok || !lim.mode) return json({ ok: false, reason: "cannot_resolve_auth", auth_statuses: lim.statuses ?? null }, 200);
    const mode = lim.mode;
    let method = "GET"; let path = ""; let body: unknown;
    if (op === "list") {
      const ad = Number.isInteger(p.activity_days) ? Number(p.activity_days) : 7;
      path = `/schedules?activity_days=${[7, 30, 90].includes(ad) ? ad : 7}`;
    } else if (op === "get") {
      const id = String(p.schedule_id ?? "").trim(); if (!id) return json({ ok: false, reason: "schedule_id_required" }, 400);
      path = `/schedules/${encodeURIComponent(id)}`;
    } else if (op === "create") {
      const rawTerms = Array.isArray(p.terms) ? p.terms : null;
      if (!rawTerms || rawTerms.length === 0) return json({ ok: false, reason: "terms_required" }, 400);
      if (rawTerms.length > 25) return json({ ok: false, reason: "too_many_terms_bounded_trial", max: 25 }, 400);
      // Each PricesAPI schedule term is an OBJECT {term, market, frequency_minutes}; a bare string is rejected
      // ("missing_market"). Accept strings (apply the request-level market) or objects (pass term/market/freq).
      // Personal tier supports frequency_minutes 1440 (daily) and 10080 (weekly) at 0 credits; default daily.
      const defMarket = typeof p.market === "string" ? p.market.trim().toLowerCase() : "";
      const reqFreq = Number.isInteger(p.frequency_minutes) ? Number(p.frequency_minutes) : 1440;
      const defFreq = [1440, 10080].includes(reqFreq) ? reqFreq : 1440;
      const terms = rawTerms.map((t) => {
        if (typeof t === "string") return { term: t, market: defMarket, frequency_minutes: defFreq };
        if (t && typeof t === "object") {
          const o = t as Record<string, unknown>;
          const fm = Number.isInteger(o.frequency_minutes) ? Number(o.frequency_minutes) : defFreq;
          return { term: String(o.term ?? ""), market: String(o.market ?? defMarket).trim().toLowerCase(), frequency_minutes: [1440, 10080].includes(fm) ? fm : 1440 };
        }
        return { term: "", market: "", frequency_minutes: defFreq };
      });
      if (terms.some((t) => !/^[a-z]{2}$/.test(String(t.market || "")) || String(t.term || "").trim() === "")) {
        return json({ ok: false, reason: "schedule_term_and_iso2_market_required", note: "each term needs a non-empty term and a 2-letter market" }, 400);
      }
      method = "POST"; path = "/schedules"; body = { terms };
    } else if (op === "update") {
      const id = String(p.schedule_id ?? "").trim(); if (!id) return json({ ok: false, reason: "schedule_id_required" }, 400);
      method = "PATCH"; path = `/schedules/${encodeURIComponent(id)}`; body = (p.patch && typeof p.patch === "object") ? p.patch : {};
    } else if (op === "remove") {
      const id = String(p.schedule_id ?? "").trim(); if (!id) return json({ ok: false, reason: "schedule_id_required" }, 400);
      method = "DELETE"; path = `/schedules/${encodeURIComponent(id)}`;
    } else if (op === "settings_get") {
      path = "/schedules/settings";
    } else { // settings_set
      method = "PATCH"; path = "/schedules/settings"; body = (p.patch && typeof p.patch === "object") ? p.patch : {};
    }
    let status = 0; let result: unknown = null; let callError: string | null = null;
    try { const r = await providerFetch(key, mode, method, path, body); status = r.status; result = r.json; }
    catch (e) { callError = String(e); }
    await writeLedger({ action: "schedules", op, cost_credits: 0, free: true, http_status: status, call_error: callError, method, path_summary: path.split("?")[0] }, null);
    return json({ ok: callError == null && status >= 200 && status < 300, action, op, free: true, principal, http_status: status, result, call_error: callError, note: "schedule management is 0-credit per PricesAPI docs; key never returned" });
  }

  // ---------------- BILLABLE: search / snapshot / history ----------------
  const market = typeof p.market === "string" ? p.market.trim().toLowerCase() : "";
  if (!/^[a-z]{2}$/.test(market)) return json({ ok: false, reason: "market_must_be_iso2_lowercase" }, 400);

  let path = ""; let worstCase = 0;
  const paramsSummary: Record<string, unknown> = { action, market };
  if (action === "search") {
    const q = typeof p.q === "string" ? p.q.trim() : "";
    if (!q) return json({ ok: false, reason: "q_required" }, 400);
    let limit = Number.isInteger(p.limit) ? Number(p.limit) : 3;
    if (limit < 1) limit = 1; if (limit > 10) limit = 10;
    const qs = new URLSearchParams({ q, market, limit: String(limit) });
    path = `/products/search?${qs.toString()}`; worstCase = 2 * limit;
    paramsSummary.q = q; paramsSummary.limit = limit;
  } else if (action === "snapshot") {
    const id = typeof p.id === "string" ? p.id.trim() : "";
    const idType = p.id_type === "catalog" ? "catalog" : "pricesapi";
    if (!id) return json({ ok: false, reason: "id_required" }, 400);
    const qs = new URLSearchParams({ id, id_type: idType, market });
    if (p.max_age != null && String(p.max_age) !== "") qs.set("max_age", String(p.max_age));
    path = `/products?${qs.toString()}`; worstCase = 1;
    paramsSummary.id = id; paramsSummary.id_type = idType; if (p.max_age != null) paramsSummary.max_age = p.max_age;
  } else { // history
    const id = typeof p.id === "string" ? p.id.trim() : "";
    const idType = p.id_type === "catalog" ? "catalog" : "pricesapi";
    if (!id) return json({ ok: false, reason: "id_required" }, 400);
    const qs = new URLSearchParams({ id, id_type: idType, market });
    if (p.from != null && String(p.from) !== "") qs.set("from", String(p.from));
    if (p.to != null && String(p.to) !== "") qs.set("to", String(p.to));
    let limit = Number.isInteger(p.limit) ? Number(p.limit) : 30;
    if (limit < 1) limit = 1; if (limit > 100) limit = 100;
    qs.set("limit", String(limit));
    path = `/products/history?${qs.toString()}`; worstCase = 5;
    paramsSummary.id = id; paramsSummary.id_type = idType; paramsSummary.limit = limit;
  }

  // --- H.03C anti-waste idempotency: serve a FRESH identical billable result from the durable cache,
  //     with NO charge and NO provider call. Prevents duplicate expenditure for the same research and
  //     makes a retry after a dropped/timed-out response safe (the paid result was persisted below). ---
  // H.03D: scheduled MONITORING sets no_cache=true to SKIP the cache READ (it still writes the fresh result
  // below) so it never treats a stale cached snapshot as fresh market evidence. The <24h window also bounds staleness.
  const cacheKey = await sha256Hex(`${action}|${market}|${JSON.stringify(paramsSummary)}`);
  if (p.no_cache !== true) {
    try {
      const { data: cached } = await db.from("pricesapi_response_cache")
        .select("result,credits_used,created_at")
        .eq("cache_key", cacheKey)
        .gte("created_at", new Date(Date.now() - 24 * 3600 * 1000).toISOString())
        .order("created_at", { ascending: false }).limit(1);
      if (cached && cached[0]) {
        await writeLedger({ ...paramsSummary, phase: "served_from_cache", cost_credits: 0, cache_age_s: Math.round((Date.now() - new Date(cached[0].created_at).getTime()) / 1000), original_credits_used: cached[0].credits_used }, market);
        return json({
          ok: true, action, market, http_status: 200, result: cached[0].result, principal, served_from_cache: true,
          metering: { auth_mode: null, reserved_credits: 0, cost_credits: 0, cache_hit: true, original_credits_used: cached[0].credits_used },
          note: "idempotent: a fresh identical research (<24h) was served from the durable cache; NO charge; prevents duplicate expenditure and makes retries after a dropped response safe",
        });
      }
    } catch (_e) { /* cache miss / table unavailable -> fall through to the live, charged call */ }
  }

  const before = await readLimits(key);
  if (!before.ok || before.mode == null) {
    await writeLedger({ ...paramsSummary, phase: "preflight", cost_credits: 0, error: "limits_unresolved", auth_statuses: before.statuses ?? null }, market);
    return json({ ok: false, reason: "cannot_resolve_auth_or_balance", auth_statuses: before.statuses ?? null }, 200);
  }
  const remainingBefore = typeof before.remaining === "number" ? before.remaining : null;
  if (remainingBefore != null && remainingBefore < worstCase) {
    await writeLedger({ ...paramsSummary, phase: "refused", cost_credits: 0, reason: "insufficient_free_credits", remaining_before: remainingBefore, worst_case: worstCase }, market);
    return json({ ok: false, reason: "insufficient_free_credits", remaining_free_credits: remainingBefore, worst_case: worstCase }, 200);
  }

  const nonce = (req.headers.get("x-pulse-nonce") ?? "").trim();
  if (!nonce) return json({ ok: false, reason: "nonce_required", note: "billable calls require a single-use x-pulse-nonce header" }, 400);

  // --- H.03 closeout anti-waste: ATOMIC SINGLE-FLIGHT (mig_548). The durable cache (above) dedups SEQUENTIAL
  //     retries; this coalesces CONCURRENT identical in-flight requests so only ONE provider charge occurs.
  //     The first caller atomically claims the request fingerprint (becomes 'leader') and makes the single
  //     charged call; a concurrent identical caller ('follower') waits for and returns the leader's result at
  //     cost 0. A crashed/hung leader's claim becomes stealable after its TTL so the path never deadlocks.
  //     This holds for no_cache monitoring too: it never READS the stale cache, but two monitoring ticks for
  //     the SAME product racing at the same instant still collapse to one charge (same fresh observation). ---
  let leaderToken: string | null = null;
  {
    const { data: claim0, error: cErr } = await db.rpc("fn_pricesapi_request_claim", { p_cache_key: cacheKey, p_ttl_seconds: 90 });
    if (cErr) {
      // single-flight unavailable -> fail OPEN to the charged path (correctness over coalescing); logged only.
      await writeLedger({ ...paramsSummary, phase: "singleflight_unavailable", error: cErr.message }, market);
    } else {
      const claim = claim0 as Record<string, any> | null;
      if (claim && claim.role === "leader") {
        leaderToken = String(claim.leader_token);
      } else {
        // follower (or transient 'retry'): bounded poll for the leader's result.
        let coalesced: Record<string, any> | null = null;
        for (let i = 0; i < 70; i++) {
          await sleep(1000);
          const { data: pollRaw } = await db.rpc("fn_pricesapi_request_poll", { p_cache_key: cacheKey });
          const poll = pollRaw as Record<string, any> | null;
          const st = poll?.status;
          if (st === "done") { coalesced = poll; break; }
          if (st === "failed" || st === "gone") break; // leader failed / vanished -> take over
        }
        if (coalesced && coalesced.result != null) {
          await writeLedger({ ...paramsSummary, phase: "coalesced_single_flight", cost_credits: 0, original_credits_used: coalesced.credits_used ?? null }, market);
          return json({
            ok: true, action, market, http_status: Number(coalesced.http_status ?? 200), result: coalesced.result, principal, coalesced: true,
            metering: { auth_mode: null, reserved_credits: 0, cost_credits: 0, coalesced: true, original_credits_used: coalesced.credits_used ?? null },
            note: "idempotent: a CONCURRENT identical request was in-flight; this request coalesced onto the single charged leader call; NO additional charge",
          });
        }
        // leader failed / timed out -> try to BECOME leader exactly once; otherwise refuse WITHOUT charging.
        const { data: claim2raw } = await db.rpc("fn_pricesapi_request_claim", { p_cache_key: cacheKey, p_ttl_seconds: 90 });
        const claim2 = claim2raw as Record<string, any> | null;
        if (claim2 && claim2.role === "leader") {
          leaderToken = String(claim2.leader_token);
        } else if (claim2 && claim2.status === "done" && claim2.result != null) {
          await writeLedger({ ...paramsSummary, phase: "coalesced_single_flight_late", cost_credits: 0 }, market);
          return json({ ok: true, action, market, http_status: Number(claim2.http_status ?? 200), result: claim2.result, principal, coalesced: true, metering: { reserved_credits: 0, cost_credits: 0, coalesced: true }, note: "coalesced onto concurrent leader call; no additional charge" });
        } else {
          return json({ ok: false, reason: "request_in_progress_elsewhere", note: "a concurrent identical request is still in-flight; retry shortly — the completed result then serves from cache at no charge" }, 200);
        }
      }
    }
  }
  async function releaseReservation(status: "done" | "failed", result: unknown, credits: number, http: number) {
    if (!leaderToken) return;
    try { await db.rpc("fn_pricesapi_request_complete", { p_cache_key: cacheKey, p_leader_token: leaderToken, p_status: status, p_result: (result ?? null) as any, p_credits: credits, p_http: http }); } catch (_e) { /* best-effort release */ }
  }

  const { data: resv, error: resErr } = await db.rpc("fn_pricesapi_budget_reserve", { p_budget_id: budgetId, p_amount: worstCase, p_nonce: nonce, p_market: market });
  if (resErr) { await releaseReservation("failed", null, 0, 0); return json({ ok: false, reason: "reserve_error", detail: resErr.message }, 200); }
  const rv = resv as Record<string, unknown> | null;
  if (!rv || rv.allowed !== true) { await releaseReservation("failed", null, 0, 0); return json({ ok: false, reason: String(rv?.reason ?? "reserve_refused"), worst_case: worstCase, credits_remaining_in_ceiling: remainingBudget }, 200); }

  let httpStatus = 0; let resultJson: unknown = null; let callError: string | null = null;
  try {
    const r = await providerFetch(key, before.mode, "GET", path);
    httpStatus = r.status; resultJson = r.json;
  } catch (e) { callError = String(e); }

  const after = await readLimits(key, before.mode);
  const remainingAfter = (after.ok && typeof after.remaining === "number") ? after.remaining : null;
  let providerReported: number | null = null;
  if (resultJson && typeof resultJson === "object") {
    const rj = resultJson as Record<string, any>;
    const cand = rj.credits_used ?? rj?.data?.credits_used ?? rj?.meta?.credits_used ?? rj?.usage?.credits_used;
    if (cand != null && Number.isFinite(Number(cand))) providerReported = Math.max(0, Number(cand));
  }
  const deltaMeasured = (remainingBefore != null && remainingAfter != null) ? Math.max(0, remainingBefore - remainingAfter) : null;
  let actualDelta: number; let costSource: string;
  if (providerReported != null) { actualDelta = providerReported; costSource = "provider_credits_used"; }
  else { actualDelta = worstCase; costSource = "reservation_fallback_no_delta"; }

  const { data: rec } = await db.rpc("fn_pricesapi_budget_reconcile", {
    p_budget_id: budgetId, p_nonce: nonce, p_reserved: worstCase, p_actual: actualDelta,
    p_detail: { action, market, http_status: httpStatus, call_error: callError, cost_source: costSource, provider_credits_used: providerReported, delta_measured: deltaMeasured, remaining_before: remainingBefore, remaining_after: remainingAfter, q: paramsSummary.q ?? null, id: paramsSummary.id ?? null, limit: paramsSummary.limit ?? null, principal, caller_sub_unverified: callerSub },
  });
  const reconciled = (rec && typeof (rec as Record<string, unknown>).consumed === "number") ? Number((rec as Record<string, unknown>).consumed) : Number(budget!.consumed_calls) + actualDelta;
  const ceilingRemaining = Number(budget!.max_calls) - reconciled;

  // --- H.03C durable persistence: save the PAID result so a dropped/timed-out response is recoverable and
  //     a retry of the SAME research is served from cache above (no re-charge). Best-effort; the response is
  //     never blocked by the cache write. Committed in the edge's own request, independent of the caller. ---
  if (callError == null && httpStatus >= 200 && httpStatus < 300 && resultJson != null) {
    try {
      await db.from("pricesapi_response_cache").upsert({
        cache_key: cacheKey, action, market, params: paramsSummary, result: resultJson,
        credits_used: actualDelta, http_status: httpStatus, created_at: new Date().toISOString(),
      }, { onConflict: "cache_key" });
    } catch (_e) { /* best-effort durable cache; never blocks or fails the response */ }
  }

  // Release the single-flight reservation so any CONCURRENT follower returns this exact result at cost 0.
  const leaderOk = callError == null && httpStatus >= 200 && httpStatus < 300 && resultJson != null;
  await releaseReservation(leaderOk ? "done" : "failed", leaderOk ? resultJson : null, actualDelta, httpStatus);

  return json({
    ok: callError == null && httpStatus >= 200 && httpStatus < 300,
    action, market, http_status: httpStatus, result: resultJson, principal,
    metering: { auth_mode: before.mode, reserved_credits: worstCase, cost_credits: actualDelta, remaining_free_credits_before: remainingBefore, remaining_free_credits_after: remainingAfter, credit_ceiling: Number(budget!.max_calls), credits_consumed_total: reconciled, credits_remaining_in_ceiling: ceilingRemaining },
    call_error: callError,
    note: "credit cost = provider-reported credits_used (delta recorded for transparency only); key never returned; results feed existing engines with honest UNKNOWN",
  });
});
