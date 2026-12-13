// STRATELOQ-KALODATA-CATEGORY-TAXONOMY-ADAPTER (Assignment I7 — PREPARED, NOT DEPLOYED)
// =====================================================================
// Purpose: acquire the authoritative Kalodata category taxonomy (category_id -> category_name,
// per country, per level) via the official `category/rank` endpoint, so the mig_456 per-country
// `category_ids` overrides can be validated and enabled. Product Rank (the free daily pilot
// endpoint) returns NO category hierarchy, so the ID->name map must come from `category/rank`.
//
// SMALLEST NECESSARY ADAPTER: there is no existing `category/rank` path (kalodata-discovery only
// calls product/rank). This file mirrors that edge's canonical auth + trust/nonce gate exactly,
// adds ONLY the category/rank method, and is deliberately INERT until the founder deploys it AND
// opens a separate KALODATA budget + master switch + mints a nonce. It makes NO database writes
// and NEVER enables mig_456 overrides — it only returns the provider rows for human validation.
//
// FAIL-CLOSED by construction:
//   * trusted-server (service_role / apikey / bearer) OR single-use x-pulse-nonce ONLY.
//   * canonical Kalodata auth: X-API-Key header ONLY (no secret-key header; 501 root cause, v24).
//   * the chargeable category/rank call requires an explicit {region, category_level} payload; a
//     free `balance_probe` mode confirms credit cost/balance BEFORE any chargeable call.
//   * NO ingestion, NO product promotion, NO taxonomy persistence, NO mig_456 mutation.
// =====================================================================

const DEFAULT_CATEGORY_ENDPOINT = "https://www.kalodata.com/openapi/v1/tiktok/category/rank";
const DEFAULT_BALANCE_ENDPOINT = "https://www.kalodata.com/openapi/v1/credit/balance";
const SECRET_ENV = "KALODATA_SECRET_KEY";
const API_KEY_ENV = "KALODATA_API_KEY";
const AUTH_HEADER = "X-API-Key";
const CATEGORY_URL_ENV = "KALODATA_CATEGORY_URL";
const BALANCE_URL_ENV = "KALODATA_BALANCE_URL";

function jsonResponse(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}
function redact(input: unknown): string {
  let s = typeof input === "string" ? input : JSON.stringify(input ?? "");
  for (const envName of [API_KEY_ENV, SECRET_ENV]) {
    const v = Deno.env.get(envName);
    if (v && v.length > 0) { s = s.split(v).join("[REDACTED]"); const t = v.trim(); if (t.length > 0 && t !== v) s = s.split(t).join("[REDACTED]"); }
  }
  s = s.replace(/("?(?:secret[_-]?key|api[_-]?key|access_token|authorization)"?\s*[:=]\s*)("?(?:Bearer\s+)?[^"&,}\s]+)/gi, "$1[REDACTED]");
  return s.slice(0, 500);
}
function kalodataKey(): { key: string; source: string } {
  const preferred = (Deno.env.get(API_KEY_ENV) ?? "").trim();
  if (preferred.length > 0) return { key: preferred, source: API_KEY_ENV };
  return { key: (Deno.env.get(SECRET_ENV) ?? "").trim(), source: SECRET_ENV };
}
function authHeaders(key: string): Record<string, string> { return { [AUTH_HEADER]: key }; }
function keyMask(key: string): string | null { return key.length >= 12 ? key.slice(0, 4) + "..." + key.slice(-4) : null; }
function timingSafeEqual(a: string, b: string): boolean {
  if (a.length !== b.length || a.length === 0) return false;
  let out = 0; for (let i = 0; i < a.length; i++) out |= a.charCodeAt(i) ^ b.charCodeAt(i); return out === 0;
}
function callerRole(req: Request): string | null {
  const m = (req.headers.get("authorization") || "").match(/^Bearer\s+(.+)$/i);
  if (!m) return null; const parts = m[1].split("."); if (parts.length < 2) return null;
  try { const b64 = parts[1].replace(/-/g, "+").replace(/_/g, "/"); const pad = b64 + "=".repeat((4 - (b64.length % 4)) % 4); return JSON.parse(atob(pad)).role ?? null; } catch { return null; }
}
function isTrustedServer(req: Request): boolean {
  const svc = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  const apikey = req.headers.get("apikey") || "";
  const bearer = (req.headers.get("authorization") || "").replace(/^Bearer\s+/i, "");
  return callerRole(req) === "service_role" || timingSafeEqual(apikey, svc) || timingSafeEqual(bearer, svc);
}
async function rpc(fn: string, args: Record<string, unknown>): Promise<{ ok: boolean; status: number; body: unknown }> {
  const url = (Deno.env.get("SUPABASE_URL") || "").replace(/\/+$/, "") + "/rest/v1/rpc/" + fn;
  const svc = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  const r = await fetch(url, { method: "POST", headers: { "content-type": "application/json", apikey: svc, authorization: "Bearer " + svc }, body: JSON.stringify(args) });
  const body = await r.json().catch(() => ({}));
  return { ok: r.ok, status: r.status, body };
}
function providerCode(b: any): any { return b?.code ?? b?.status ?? b?.statusCode ?? b?.ret ?? null; }
function providerMsg(b: any): any { return b?.msg ?? b?.message ?? b?.error ?? b?.errmsg ?? null; }
const SUCCESS_CODES: any[] = [0, "0", 200, "200", "success", "SUCCESS", "ok", "OK", true, "0000", "00000"];
function looksLikeProviderError(b: any): boolean { const c = providerCode(b); return (c !== null && !SUCCESS_CODES.includes(c)) || b?.success === false; }
function extractCategoryRows(b: any): any[] {
  if (Array.isArray(b)) return b;
  for (const p of [b?.data, b?.data?.list, b?.data?.rows, b?.data?.records, b?.data?.data, b?.data?.pageData, b?.result, b?.result?.list, b?.list, b?.rows, b?.records]) {
    if (Array.isArray(p)) return p;
  }
  return [];
}
function extractBalance(b: any): number | null {
  for (const c of [b?.data?.totalRemain, b?.data?.mainRemain, b?.data?.balance, b?.data?.credit, b?.data?.credits, b?.balance, b?.credit]) {
    if (c !== undefined && c !== null) { const n = Number(c); if (Number.isFinite(n)) return n; }
  }
  return null;
}
// Map provider category rows to a names-only, validation-friendly shape (id + name + level + region).
function normaliseCategoryRows(rows: any[], region: string, level: number): any[] {
  return rows.slice(0, 200).map((r) => ({
    category_id: r?.category_id ?? r?.categoryId ?? r?.cate_id ?? r?.id ?? null,
    category_name: r?.category_name ?? r?.categoryName ?? r?.name ?? r?.cate_name ?? null,
    category_level: r?.category_level ?? r?.level ?? level,
    region,
  })).filter((x) => x.category_id !== null);
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return jsonResponse(405, { ok: false, error: "method_not_allowed" });

  // Trust gate (identical to kalodata-discovery): service_role / apikey / bearer, else single-use nonce.
  let trusted = isTrustedServer(req);
  if (!trusted) {
    const nonce = req.headers.get("x-pulse-nonce");
    if (nonce && nonce.length >= 32) {
      try { const nr = await rpc("fn_kalodata_consume_invoke_nonce", { p_token: nonce }); trusted = nr.ok && (nr.body === true || nr.body === "true"); } catch { trusted = false; }
    }
  }
  if (!trusted) return jsonResponse(403, { ok: false, error: "forbidden_requires_service_role_or_valid_nonce" });

  let payload: any = {};
  const raw = await req.text();
  if (raw && raw.trim().length > 0) { try { payload = JSON.parse(raw); } catch { return jsonResponse(400, { ok: false, error: "invalid_json" }); } }

  const { key: secret, source: secretSource } = kalodataKey();
  if (!secret) return jsonResponse(424, { ok: false, lane_status: "AUTH_FAILED", error: "server_secret_unavailable" });

  // FREE pre-flight: confirm balance/credit cost before any chargeable category/rank call.
  if (payload.balance_probe === true) {
    const balEndpoint = (Deno.env.get(BALANCE_URL_ENV) || DEFAULT_BALANCE_ENDPOINT).trim();
    const requestedAt = new Date().toISOString();
    let r: Response; let b: any = {};
    try { r = await fetch(balEndpoint, { method: "GET", headers: authHeaders(secret) }); b = await r.json().catch(() => ({})); }
    catch (e) { return jsonResponse(502, { ok: false, mode: "balance_probe", lane_status: "PROVIDER_UNAVAILABLE", endpoint: balEndpoint, requested_at: requestedAt, error: redact((e as Error).message) }); }
    const ok = r.ok && !looksLikeProviderError(b);
    return jsonResponse(ok ? 200 : 502, {
      ok, mode: "balance_probe", lane_status: ok ? "BALANCE_OK" : (r.ok ? "PROVIDER_LOGICAL_ERROR" : "FAILED"),
      endpoint: balEndpoint, auth_header: AUTH_HEADER, key_env: secretSource, key_mask: keyMask(secret),
      http_status: r.status, balance: extractBalance(b), requested_at: requestedAt,
      cost_note: "credit/balance is a FREE endpoint; no category/rank call was made.",
    });
  }

  // Chargeable category/rank. Caller MUST pass region + category_level explicitly (no silent defaults
  // that could over-spend). This is INERT until deployed + a KALODATA budget/switch/nonce authorize it.
  const region = String(payload.region ?? payload.market ?? "").trim().toUpperCase();
  const level = Number(payload.category_level ?? 0);
  if (!/^[A-Z]{2}$/.test(region)) return jsonResponse(400, { ok: false, error: "missing_or_bad_region" });
  if (![1, 2, 3].includes(level)) return jsonResponse(400, { ok: false, error: "category_level_must_be_1_2_or_3" });
  const dateRange = typeof payload.date_range === "string" && payload.date_range.trim() ? payload.date_range.trim() : "last7Day";
  const pageSize = Math.max(1, Math.min(Number(payload.page_size ?? 100) || 100, 100));
  const pageNumber = Math.max(1, Number(payload.page_number ?? 1) || 1);
  const categoryIds = Array.isArray(payload.category_ids) ? payload.category_ids.map((x: unknown) => String(x)).slice(0, 50) : undefined;

  const requestBody: Record<string, unknown> = { region, category_level: level, date_range: dateRange, page_size: pageSize, page_number: pageNumber };
  if (categoryIds && categoryIds.length) requestBody.category_ids = categoryIds; // L2/L3: filter to validated parent branch(es)

  const endpoint = (Deno.env.get(CATEGORY_URL_ENV) || DEFAULT_CATEGORY_ENDPOINT).trim();
  const requestedAt = new Date().toISOString();
  let provider: Response; let b: any = {};
  try { provider = await fetch(endpoint, { method: "POST", headers: { "content-type": "application/json", ...authHeaders(secret) }, body: JSON.stringify(requestBody) }); b = await provider.json().catch(() => ({})); }
  catch (e) { return jsonResponse(502, { ok: false, lane_status: "PROVIDER_UNAVAILABLE", endpoint, requested_at: requestedAt, error: redact((e as Error).message) }); }

  if (!provider.ok || looksLikeProviderError(b)) {
    return jsonResponse(provider.ok ? 502 : (provider.status === 402 ? 402 : 502), {
      ok: false, lane_status: provider.ok ? "PROVIDER_LOGICAL_ERROR" : "FAILED", endpoint,
      http_status: provider.status, provider_code: providerCode(b) == null ? null : String(providerCode(b)).slice(0, 24),
      provider_msg: providerMsg(b) == null ? null : redact(String(providerMsg(b))).slice(0, 160), requested_at: requestedAt,
    });
  }

  const rows = normaliseCategoryRows(extractCategoryRows(b), region, level);
  // Names-only validation payload. NO persistence, NO product ingestion, NO mig_456 change.
  return jsonResponse(200, {
    ok: true, mode: "category_rank", region, category_level: level, date_range: dateRange,
    page_number: pageNumber, page_size: pageSize, requested_category_ids: categoryIds ?? null,
    row_count: rows.length, categories: rows, requested_at: requestedAt,
    validation_note: "Provider taxonomy rows for HUMAN validation only. mig_456 category_ids overrides stay DISABLED until each id is validated for name + level + this-country applicability. IDs are NOT assumed identical across countries.",
  });
});
