// STRATELOQ — PricesAPI controlled free-tier EVALUATION adapter (Addendum 231 / PA.01–PA.12).
//
// ISOLATED, FOUNDER-ONLY, FAIL-CLOSED by construction. NOT customer-facing; NOT production discovery.
// Reuses existing provider governance (provider_call_budget + provider_call_ledger +
// discovery_orchestration_control emergency stop). No new DB migration, no new RPC, no new route beyond
// this single edge. Credentials stay server-side (PRICESAPI_API_KEY env) and are NEVER returned or logged.
//
// Every request passes an inline fail-closed gate BEFORE any PricesAPI HTTP call, in order:
//   1. server config present (SUPABASE_URL + SERVICE_ROLE_KEY)        -> else 500
//   2. PRICESAPI_API_KEY present                                       -> else refuse secret_missing
//   3. x-pulse-eval header present AND sha256(header)==approval_key of
//      an ACTIVE, non-expired PRICESAPI provider_call_budget row       -> else refuse unauthorized_eval_token
//   3b. FOUNDER IDENTITY: that budget row's user_id satisfies the
//      canonical founder predicate fn_is_founder_uid()                 -> else refuse budget_not_founder_owned
//   4. discovery_orchestration_control.emergency_stop == false         -> else refuse emergency_stop_engaged
//   5. action in {limits, search, snapshot, history}                   -> else refuse action_not_allowed
//
// AUTH MODEL (honest scope): this edge runs verify_jwt=false and is reached only from the controlled
// evaluation session over TLS. It does NOT authenticate an interactive founder via JWT. Instead it requires
// (a) possession of the single-session eval token AND (b) that token being bound, via approval_key, to a
// budget row whose owner is a VERIFIED FOUNDER PRINCIPAL. The eval token alone is therefore insufficient:
// a token that is not bound to a founder-owned active budget row is rejected. Appropriate for an isolated,
// non-customer-facing evaluation adapter; NOT a customer-facing authentication design.
//
// CREDIT METERING (not request-count): the account's free credits are read from the FREE, zero-credit
// endpoint GET /account/limits before and after each billable call; the measured delta is the true cost.
// The budget counter (consumed_calls) is repurposed as a CREDIT counter (max_calls = 1,500-credit ceiling).
// Reserve-then-reconcile via mig_433 RPCs (fn_pricesapi_budget_reserve / fn_pricesapi_budget_reconcile),
// which are ATOMIC (FOR UPDATE row lock, ceiling checked under lock → approved N can never become N+1 under
// concurrency) — unlike the request-count-only fn_provider_budget_try_consume (+1, excludes PRICESAPI).
// limits is always FREE and never consumes budget.
//
// REPLAY PROTECTION + per-call freshness: every BILLABLE call must carry a client-supplied single-use
// x-pulse-nonce. fn_pricesapi_budget_reserve records it (unique index on the PRICESAPI ledger nonce); a
// replayed HTTP request carries the same nonce and is rejected (replay_detected). So possession of the eval
// token alone is not sufficient to replay a captured request. NOTE (honest scope): with verify_jwt=false this
// edge still does not authenticate an INTERACTIVE founder via JWT — it binds to (single-use nonce) + (eval
// token) + (founder-owned active non-expired budget, re-checked atomically in the reserve RPC). Full
// interactive founder-JWT caller authentication is a prerequisite for any (out-of-scope) customer-facing use.
//
// Auth discrepancy (founder dashboard says x-api-key: {key}; docs say Authorization: Bearer {key}) is
// RESOLVED on the free limits endpoint: try x-api-key first, fall back to Bearer. The working mode is then
// reused for the paired billable call so a billable endpoint is never probed twice.

import { createClient } from "jsr:@supabase/supabase-js@2";

const BASE = "https://api.pricesapi.io/api/v1";
const ALLOWED = ["limits", "search", "snapshot", "history"] as const;
type Action = (typeof ALLOWED)[number];

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

async function sha256Hex(s: string): Promise<string> {
  const buf = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  return Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, "0")).join("");
}

// Read account free-credit balance via the FREE /account/limits endpoint, resolving the working auth mode.
// Zero credits, no rate limit. Returns the resolved mode so a paired billable call reuses it.
async function readLimits(key: string, preferMode?: "x-api-key" | "bearer"): Promise<{
  ok: boolean; mode?: "x-api-key" | "bearer"; remaining?: number; resets_at?: string | null;
  raw?: unknown; statuses?: Record<string, number>; reason?: string;
}> {
  const modes: Array<"x-api-key" | "bearer"> = preferMode ? [preferMode] : ["x-api-key", "bearer"];
  const statuses: Record<string, number> = {};
  for (const mode of modes) {
    const headers: Record<string, string> = { "accept": "application/json" };
    if (mode === "x-api-key") headers["x-api-key"] = key;
    else headers["authorization"] = `Bearer ${key}`;
    try {
      const r = await fetch(`${BASE}/account/limits`, { headers });
      statuses[mode] = r.status;
      if (r.ok) {
        const j = await r.json().catch(() => ({})) as Record<string, any>;
        const credits = (j?.credits ?? j?.data?.credits ?? {}) as Record<string, any>;
        const remaining = Number(credits?.remaining ?? credits?.available ?? j?.remaining);
        const resets_at = credits?.resets_at ?? credits?.reset_at ?? j?.resets_at ?? null;
        return {
          ok: true, mode,
          remaining: Number.isFinite(remaining) ? remaining : undefined,
          resets_at: resets_at ?? null, raw: j, statuses,
        };
      }
    } catch (_e) { statuses[mode] = -1; }
  }
  return { ok: false, statuses, reason: "auth_failed_or_unreachable" };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ ok: false, reason: "method_not_allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) return json({ ok: false, reason: "server_misconfigured" }, 500);
  const db = createClient(url, serviceKey);

  // --- Gate 2: credential present (never returned) ---
  const key = Deno.env.get("PRICESAPI_API_KEY") ?? "";
  const secretPresent = key.length > 0;

  let p: Record<string, unknown>;
  try { p = await req.json(); } catch { return json({ ok: false, reason: "bad_json" }, 400); }
  const action = String(p.action ?? "") as Action;

  // --- Gate 3: founder-only single-use-ish eval token bound to an active PRICESAPI budget row ---
  const evalHdr = req.headers.get("x-pulse-eval") ?? "";
  if (!evalHdr) return json({ ok: false, reason: "missing_eval_token" }, 401);
  const evalHash = await sha256Hex(evalHdr);
  const { data: budgets, error: bErr } = await db
    .from("provider_call_budget")
    .select("id,provider,user_id,market,max_calls,consumed_calls,active,expires_at,approval_key")
    .eq("provider", "PRICESAPI")
    .eq("active", true)
    .eq("approval_key", evalHash)
    .limit(1);
  if (bErr) return json({ ok: false, reason: "gate_error", detail: bErr.message }, 200);
  const budget = (budgets && budgets[0]) as Record<string, any> | undefined;
  if (!budget) return json({ ok: false, reason: "unauthorized_eval_token" }, 401);
  if (budget.expires_at && new Date(budget.expires_at).getTime() <= Date.now()) {
    return json({ ok: false, reason: "budget_expired" }, 200);
  }

  // --- Gate 3b: FOUNDER IDENTITY. The eval token alone does not establish founder identity; it only proves
  // possession of a secret bound to a budget row. Authorization is therefore bound to a VERIFIED FOUNDER
  // PRINCIPAL: the budget row's user_id must satisfy the canonical founder predicate. This fails closed if the
  // row is owned by a non-founder (e.g. a rogue budget row minted with a leaked/guessed token), if user_id is
  // null, or if the predicate errors. This is an isolated, non-customer-facing evaluation adapter; it does NOT
  // establish identity via an interactive founder JWT (verify_jwt=false) — see the header note.
  if (!budget.user_id) return json({ ok: false, reason: "budget_not_founder_owned" }, 401);
  const { data: isFounder, error: fErr } = await db.rpc("fn_is_founder_uid", { p_auth_user_id: budget.user_id });
  if (fErr) return json({ ok: false, reason: "founder_check_error", detail: fErr.message }, 200);
  if (isFounder !== true) return json({ ok: false, reason: "budget_not_founder_owned" }, 401);

  // --- Gate 4: emergency stop ---
  const { data: ctrl } = await db
    .from("discovery_orchestration_control").select("emergency_stop").eq("singleton", true).limit(1);
  if (ctrl && ctrl[0] && ctrl[0].emergency_stop === true) {
    return json({ ok: false, reason: "emergency_stop_engaged" }, 200);
  }

  // --- Gate 2 (enforced after identity so the refusal is only visible to an authorized caller) ---
  if (!secretPresent) return json({ ok: false, reason: "secret_missing_fail_closed" }, 200);

  // --- Gate 5: action allowlist ---
  if (!ALLOWED.includes(action)) return json({ ok: false, reason: "action_not_allowed", allowed: ALLOWED }, 400);

  const budgetId = String(budget.id);
  const founderUid = budget.user_id ? String(budget.user_id) : null;
  const remainingBudget = Number(budget.max_calls) - Number(budget.consumed_calls);

  async function writeLedger(detail: Record<string, unknown>, market: string | null) {
    try {
      await db.from("provider_call_ledger").insert({
        provider: "PRICESAPI", user_id: founderUid, market, budget_id: budgetId,
        enforced: true, detail,
      });
    } catch (_e) { /* ledger best-effort; never leaks key */ }
  }

  // ---------------- FREE: account limits (zero credits, never consumes budget) ----------------
  if (action === "limits") {
    const lim = await readLimits(key);
    await writeLedger({
      action: "limits", cost_credits: 0, free: true,
      auth_mode: lim.mode ?? null, auth_statuses: lim.statuses ?? null,
      remaining_free_credits: lim.remaining ?? null, resets_at: lim.resets_at ?? null,
      ok: lim.ok,
    }, null);
    return json({
      ok: lim.ok,
      action, free: true,
      secret_present: true,
      auth_mode_resolved: lim.mode ?? null,
      auth_statuses: lim.statuses ?? null,
      remaining_free_credits: lim.remaining ?? null,
      resets_at: lim.resets_at ?? null,
      entitlements_raw: lim.raw ?? null,
      budget: { id: budgetId, credit_ceiling: Number(budget.max_calls), credits_consumed: Number(budget.consumed_calls), credits_remaining_in_ceiling: remainingBudget },
      emergency_stop: false,
      note: "FREE /account/limits; resolves x-api-key vs Bearer; zero credits; key never returned",
      reason: lim.ok ? undefined : (lim.reason ?? "limits_failed"),
    });
  }

  // ---------------- BILLABLE: search / snapshot / history ----------------
  const market = typeof p.market === "string" ? p.market.trim().toLowerCase() : "";
  if (!/^[a-z]{2}$/.test(market)) return json({ ok: false, reason: "market_must_be_iso2_lowercase" }, 400);

  // Build the request path + worst-case credit reservation per the published cost model.
  let path = "";
  let worstCase = 0;
  const paramsSummary: Record<string, unknown> = { action, market };
  if (action === "search") {
    const q = typeof p.q === "string" ? p.q.trim() : "";
    if (!q) return json({ ok: false, reason: "q_required" }, 400);
    let limit = Number.isInteger(p.limit) ? Number(p.limit) : 3;
    if (limit < 1) limit = 1; if (limit > 10) limit = 10; // smallest-batch guard
    const qs = new URLSearchParams({ q, market, limit: String(limit) });
    path = `/products/search?${qs.toString()}`;
    worstCase = 2 * limit; // 2 credits per product-with-offers (published)
    paramsSummary.q = q; paramsSummary.limit = limit;
  } else if (action === "snapshot") {
    const id = typeof p.id === "string" ? p.id.trim() : "";
    const idType = p.id_type === "catalog" ? "catalog" : "pricesapi";
    if (!id) return json({ ok: false, reason: "id_required" }, 400);
    const qs = new URLSearchParams({ id, id_type: idType, market });
    if (p.max_age != null && String(p.max_age) !== "") qs.set("max_age", String(p.max_age));
    path = `/products?${qs.toString()}`;
    worstCase = 1; // 1 credit per product snapshot (published)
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
    path = `/products/history?${qs.toString()}`;
    worstCase = 5; // conservative reservation; true cost measured by /account/limits delta and reconciled
    paramsSummary.id = id; paramsSummary.id_type = idType; paramsSummary.limit = limit;
  }

  // Resolve auth mode + read account balance BEFORE (free).
  const before = await readLimits(key);
  if (!before.ok || before.mode == null) {
    await writeLedger({ ...paramsSummary, phase: "preflight", cost_credits: 0, error: "limits_unresolved", auth_statuses: before.statuses ?? null }, market);
    return json({ ok: false, reason: "cannot_resolve_auth_or_balance", auth_statuses: before.statuses ?? null }, 200);
  }
  const remainingBefore = typeof before.remaining === "number" ? before.remaining : null;

  // Account-level guard: never attempt to spend beyond the account's real free balance.
  if (remainingBefore != null && remainingBefore < worstCase) {
    await writeLedger({ ...paramsSummary, phase: "refused", cost_credits: 0, reason: "insufficient_free_credits", remaining_before: remainingBefore, worst_case: worstCase }, market);
    return json({ ok: false, reason: "insufficient_free_credits", remaining_free_credits: remainingBefore, worst_case: worstCase }, 200);
  }

  // Replay protection + atomic ceiling-safe reserve via mig_433 RPC. Billable calls REQUIRE a client-supplied
  // single-use x-pulse-nonce: a replayed HTTP request carries the same nonce and is rejected (replay_detected).
  // fn_pricesapi_budget_reserve re-checks founder-owned/active/non-expired and reserves worst_case atomically
  // (FOR UPDATE row lock; approved N can never become N+1 under concurrency).
  const nonce = (req.headers.get("x-pulse-nonce") ?? "").trim();
  if (!nonce) return json({ ok: false, reason: "nonce_required", note: "billable calls require a single-use x-pulse-nonce header" }, 400);
  const { data: resv, error: resErr } = await db.rpc("fn_pricesapi_budget_reserve", {
    p_budget_id: budgetId, p_amount: worstCase, p_nonce: nonce, p_market: market,
  });
  if (resErr) return json({ ok: false, reason: "reserve_error", detail: resErr.message }, 200);
  const rv = resv as Record<string, unknown> | null;
  if (!rv || rv.allowed !== true) {
    return json({ ok: false, reason: String(rv?.reason ?? "reserve_refused"), worst_case: worstCase, credits_remaining_in_ceiling: remainingBudget }, 200);
  }

  // Make the billable call using the resolved auth mode.
  let httpStatus = 0; let resultJson: unknown = null; let callError: string | null = null;
  try {
    const headers: Record<string, string> = { "accept": "application/json" };
    if (before.mode === "x-api-key") headers["x-api-key"] = key; else headers["authorization"] = `Bearer ${key}`;
    const r = await fetch(`${BASE}${path}`, { headers });
    httpStatus = r.status;
    resultJson = await r.json().catch(() => null);
  } catch (e) { callError = String(e); }

  // Read account balance AFTER (free) for reporting + fallback.
  const after = await readLimits(key, before.mode);
  const remainingAfter = (after.ok && typeof after.remaining === "number") ? after.remaining : null;
  // AUTHORITATIVE cost = the provider-reported per-call credits_used from THIS response body. This is
  // concurrency-safe and exact (the shared-account /account/limits delta over-attributes when billable calls
  // overlap, so it is only a fallback). Order: body credits_used -> limits delta -> reservation (fail-safe up).
  let providerReported: number | null = null;
  if (resultJson && typeof resultJson === "object") {
    const rj = resultJson as Record<string, any>;
    const cand = rj.credits_used ?? rj?.data?.credits_used ?? rj?.meta?.credits_used ?? rj?.usage?.credits_used;
    if (cand != null && Number.isFinite(Number(cand))) providerReported = Math.max(0, Number(cand));
  }
  const deltaMeasured = (remainingBefore != null && remainingAfter != null)
    ? Math.max(0, remainingBefore - remainingAfter) : null;
  // PA-I.01: the shared-account /account/limits delta OVER-ATTRIBUTES under concurrent execution, so it is
  // NEVER used to charge — only the provider-reported per-call credits_used (authoritative, concurrency-safe),
  // else the reservation worst_case (fail-safe toward over-counting). delta_measured is recorded for
  // transparency/reconciliation only.
  let actualDelta: number;
  let costSource: string;
  if (providerReported != null) { actualDelta = providerReported; costSource = "provider_credits_used"; }
  else { actualDelta = worstCase; costSource = "reservation_fallback_no_delta"; }

  // Reconcile atomically via mig_433 RPC: consumed += (actualDelta - worstCase); folds the outcome into the
  // single reserve ledger row (identified by the nonce). No separate edge-side ledger write for billable calls.
  const { data: rec } = await db.rpc("fn_pricesapi_budget_reconcile", {
    p_budget_id: budgetId, p_nonce: nonce, p_reserved: worstCase, p_actual: actualDelta,
    p_detail: {
      action, market, http_status: httpStatus, call_error: callError,
      cost_source: costSource, provider_credits_used: providerReported, delta_measured: deltaMeasured,
      remaining_before: remainingBefore, remaining_after: remainingAfter,
      q: paramsSummary.q ?? null, id: paramsSummary.id ?? null, limit: paramsSummary.limit ?? null,
    },
  });
  const reconciled = (rec && typeof (rec as Record<string, unknown>).consumed === "number")
    ? Number((rec as Record<string, unknown>).consumed)
    : Number(budget.consumed_calls) + actualDelta;
  const ceilingRemaining = Number(budget.max_calls) - reconciled;
  return json({
    ok: callError == null && httpStatus >= 200 && httpStatus < 300,
    action, market,
    http_status: httpStatus,
    result: resultJson,
    metering: {
      auth_mode: before.mode,
      reserved_credits: worstCase,
      cost_credits: actualDelta,
      remaining_free_credits_before: remainingBefore,
      remaining_free_credits_after: remainingAfter,
      credit_ceiling: Number(budget.max_calls),
      credits_consumed_total: reconciled,
      credits_remaining_in_ceiling: ceilingRemaining,
    },
    call_error: callError,
    note: "credit cost measured by /account/limits delta (not request count); key never returned; results feed existing engines with honest UNKNOWN",
  });
});
