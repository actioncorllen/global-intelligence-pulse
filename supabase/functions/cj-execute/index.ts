// STRATELOQ — BE387 + BE389. CJ API-native executor edge (smallest secure server-side CJ execution component).
//
// FAIL-CLOSED by construction. Every request passes public.fn_cj_execute_gate BEFORE any CJ HTTP call:
// method allowlist (image search is NOT allowed) -> sourcing external-URL validation (never a cjdropshipping
// catalogue URL) -> emergency stop -> cj_live_calls_enabled master switch (default OFF) -> founder-only
// (subscribers never execute CJ) -> sourcing dedup -> points-budget consume (free only for setting.get) ->
// audit. The edge additionally refuses to call CJ without the credential secret. With no credentials + switch
// OFF + no budget, nothing can call CJ. Image search stays disabled. Credentials are server-side env only and
// are never returned to the client. No order placement, no account upgrade, no media.
//
// BE389: the caller is identified EITHER (a) from a founder user JWT (auth.getUser), OR (b) from a single-use
// server-authorized nonce (x-pulse-nonce) minted ONLY by the SECURITY DEFINER dispatch RPC
// public.fn_cj_execute_dispatch (founder-only subject) and consumed by public.fn_cj_consume_invoke_nonce.
// The nonce path derives callerUid from the nonce's recorded subject and then runs the SAME fn_cj_execute_gate
// (founder-only + switch + single budget consume + dedup + audit) unchanged — it is an authorized server-side
// invocation path, not a weakening. This lets automation and future scheduled/subscriber dispatch execute CJ
// server-side without the founder manually calling the API, with no new frontend.
//
// Credentials (set by founder when authorised): Strateloq_CJ_ACCESS_TOKEN (preferred), or
// Strateloq_CJ_EMAIL + Strateloq_CJ_PASSWORD (edge mints a short-lived token via getAccessToken).
// CJ official base (BE385 reply): https://developers.cjdropshipping.com/api2.0/v1
//   setting.get            GET  /setting/get
//   product.query          GET  /product/query?pid=<pid>
//   stock.query_by_vid     GET  /product/stock/queryByVid?vid=<vid>
//   sourcing.create        POST /product/sourcing/create { productUrl, ... }   (mints API-native sourceId)
//   sourcing.query_list    GET  /product/sourcing/queryList?sourceId=<apiSourceId>

import { createClient } from "jsr:@supabase/supabase-js@2";

const CJ = "https://developers.cjdropshipping.com/api2.0/v1";
const ALLOWED = ["setting.get", "product.query", "stock.query_by_vid", "sourcing.create", "sourcing.query_list"] as const;
type Method = (typeof ALLOWED)[number];

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

async function cjToken(): Promise<{ token?: string; reason?: string }> {
  const pre = Deno.env.get("Strateloq_CJ_ACCESS_TOKEN");
  if (pre) return { token: pre };
  const email = Deno.env.get("Strateloq_CJ_EMAIL");
  const password = Deno.env.get("Strateloq_CJ_PASSWORD");
  if (!email || !password) return { reason: "no_credentials_fail_closed" };
  try {
    const r = await fetch(`${CJ}/authentication/getAccessToken`, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify({ email, password }),
    });
    const j = await r.json() as Record<string, any>;
    const t = j?.data?.accessToken;
    if (!t) return { reason: "cj_auth_failed" };
    return { token: String(t) };
  } catch (e) {
    return { reason: "cj_auth_error:" + String(e) };
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ ok: false, reason: "method_not_allowed" }, 405);
  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  if (!url || !serviceKey) return json({ ok: false, reason: "server_misconfigured" }, 500);
  const db = createClient(url, serviceKey);

  // BE389 — caller identity: single-use server-authorized nonce path first, else the founder user JWT path.
  let callerUid: string | null = null;
  const nonceHdr = req.headers.get("x-pulse-nonce") ?? "";
  if (nonceHdr) {
    try {
      const { data: nres } = await db.rpc("fn_cj_consume_invoke_nonce", { p_token: nonceHdr });
      const n = nres as Record<string, unknown> | null;
      if (n && n.ok === true && n.user_id) callerUid = String(n.user_id);
      else return json({ ok: false, reason: "invalid_or_expired_nonce" }, 401);
    } catch { return json({ ok: false, reason: "nonce_validation_error" }, 401); }
  } else {
    const authz = req.headers.get("Authorization") ?? "";
    if (authz) {
      try {
        const uc = createClient(url, anonKey, { global: { headers: { Authorization: authz } } });
        const { data: u } = await uc.auth.getUser();
        callerUid = u?.user?.id ?? null;
      } catch { callerUid = null; }
    }
  }
  if (!callerUid) return json({ ok: false, reason: "unauthenticated" }, 401);

  let p: Record<string, unknown>;
  try { p = await req.json(); } catch { return json({ ok: false, reason: "bad_json" }, 400); }
  const method = String(p.method ?? "") as Method;
  if (!ALLOWED.includes(method)) return json({ ok: false, reason: "method_not_allowed", allowed: ALLOWED }, 400);

  const market = String(p.market ?? "").toUpperCase();
  const sourceId = p.source_id != null ? String(p.source_id) : null;
  const externalUrl = p.external_url != null ? String(p.external_url) : null;

  const { data: gateData, error: gateErr } = await db.rpc("fn_cj_execute_gate", {
    p_method: method, p_caller: callerUid, p_market: market, p_source_id: sourceId, p_external_url: externalUrl,
  });
  if (gateErr) return json({ ok: false, reason: "gate_error", detail: gateErr.message }, 200);
  const gate = gateData as Record<string, unknown> | null;
  if (!gate || gate.allowed !== true) return json({ ok: false, reason: "refused", gate }, 200);

  const tk = await cjToken();
  if (!tk.token) return json({ ok: false, reason: tk.reason ?? "no_credentials_fail_closed", gate }, 200);
  const h = { "CJ-Access-Token": tk.token, "content-type": "application/json" };

  try {
    if (method === "setting.get") {
      const r = await fetch(`${CJ}/setting/get`, { headers: h });
      const j = await r.json();
      return json({ ok: true, method, result: j, note: "account/points/limits per CJ; tier not assumed" });
    }
    if (method === "product.query") {
      const pid = String(p.pid ?? "");
      const r = await fetch(`${CJ}/product/query?pid=${encodeURIComponent(pid)}`, { headers: h });
      return json({ ok: true, method, result: await r.json() });
    }
    if (method === "stock.query_by_vid") {
      const vid = String(p.vid ?? "");
      const r = await fetch(`${CJ}/product/stock/queryByVid?vid=${encodeURIComponent(vid)}`, { headers: h });
      return json({ ok: true, method, result: await r.json() });
    }
    if (method === "sourcing.query_list") {
      const sid = String(p.api_source_id ?? sourceId ?? "");
      const r = await fetch(`${CJ}/product/sourcing/queryList?sourceId=${encodeURIComponent(sid)}`, { headers: h });
      return json({ ok: true, method, result: await r.json() });
    }
    const body = { productUrl: externalUrl, remark: String(p.remark ?? "Strateloq sourcing") };
    const r = await fetch(`${CJ}/product/sourcing/create`, { method: "POST", headers: h, body: JSON.stringify(body) });
    const j = await r.json() as Record<string, any>;
    const apiSourceId = j?.data?.sourceId ?? j?.data?.id ?? null;
    if (apiSourceId && sourceId) {
      await db.from("cj_sourcing_requests").insert({
        provider: "cjdropshipping", source_id: sourceId, product_concept: String(p.product_concept ?? ""),
        target_market: market, specification: String(p.specification ?? ""),
        status: "PENDING", provider_status: "api_source_id=" + String(apiSourceId),
        founder_authorization: "BE387 cj-execute (founder-gated)",
      });
    }
    return json({ ok: true, method, api_source_id: apiSourceId, result: j,
      note: "API-native sourceId recorded; poll with sourcing.query_list; ingest result through the strict supplier resolver" });
  } catch (e) {
    return json({ ok: false, reason: "cj_request_failed", detail: String(e) }, 502);
  }
});
