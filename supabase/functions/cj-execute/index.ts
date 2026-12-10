// STRATELOQ — BE387 + BE389. CJ API-native executor edge (smallest secure server-side CJ execution component).
//
// FAIL-CLOSED by construction. Every request passes public.fn_cj_execute_gate BEFORE any CJ HTTP call:
// method allowlist (image search is NOT allowed) -> sourcing external-URL validation -> emergency stop ->
// cj_live_calls_enabled master switch (default OFF) -> founder-only -> sourcing dedup -> points-budget consume
// (free only for setting.get) -> audit. Credentials server-side env only; never returned to the client.
//
// BE389: caller identified EITHER (a) from a founder user JWT (auth.getUser), OR (b) from a single-use
// server-authorized nonce (x-pulse-nonce) minted ONLY by public.fn_cj_execute_dispatch (founder-only subject;
// service_role-only EXECUTE). The nonce is bound to subject + market + method + full payload
// (pid/vid/external_url/source_id), single-use, 5-min TTL (mig_416/mig_417). Then fn_cj_execute_gate runs.
//
// Credentials: Strateloq_CJ_ACCESS_TOKEN (static), else Strateloq_CJ_API_KEY (preferred, dedicated/revocable)
// or Strateloq_CJ_PASSWORD (fallback) + Strateloq_CJ_EMAIL -> edge mints a short-lived token via
// getAccessToken (CJ caches 180-day tokens 24h) => renewal without manual access-token replacement.
// CJ base: https://developers.cjdropshipping.com/api2.0/v1 ; token header CJ-Access-Token.

import { createClient } from "jsr:@supabase/supabase-js@2";

const CJ = "https://developers.cjdropshipping.com/api2.0/v1";
const ALLOWED = ["setting.get", "product.query", "stock.query_by_vid", "sourcing.create", "sourcing.query_list", "product.list", "freight.calculate"] as const;
type Method = (typeof ALLOWED)[number];

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
}

async function cjToken(): Promise<{ token?: string; reason?: string }> {
  const pre = Deno.env.get("Strateloq_CJ_ACCESS_TOKEN");
  if (pre) return { token: pre };
  const email = Deno.env.get("Strateloq_CJ_EMAIL");
  const apiKey = Deno.env.get("Strateloq_CJ_API_KEY") ?? Deno.env.get("Strateloq_CJ_PASSWORD");
  if (!email || !apiKey) return { reason: "no_credentials_fail_closed" };
  try {
    const r = await fetch(`${CJ}/authentication/getAccessToken`, {
      method: "POST", headers: { "content-type": "application/json" },
      body: JSON.stringify({ email, password: apiKey }),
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

  // Parse the body first so the method + full payload can be bound to the nonce (mig_416/mig_417).
  let p: Record<string, unknown>;
  try { p = await req.json(); } catch { return json({ ok: false, reason: "bad_json" }, 400); }
  const method = String(p.method ?? "") as Method;
  const pid = p.pid != null ? String(p.pid) : null;
  const vid = p.vid != null ? String(p.vid) : null;
  const externalUrl = p.external_url != null ? String(p.external_url) : null;
  const sourceId = p.source_id != null ? String(p.source_id) : null;

  // BE389 — caller identity: single-use server-authorized nonce (full-payload-bound) first, else founder JWT.
  let callerUid: string | null = null;
  const nonceHdr = req.headers.get("x-pulse-nonce") ?? "";
  if (nonceHdr) {
    try {
      // AUD lockdown: the nonce binds the FULL server-constructed request, not just pid/vid/url/method.
      // Pass market, listV2 keyword+pagination, and freight geography+quantity so the consume enforces them
      // (fail-closed on any market/country/keyword/page/size/quantity substitution). Values mirror exactly
      // what fn_cj_execute_dispatch stored at mint (same keyWord||productNameEn / page||pageNum / size||pageSize).
      const bMarket = String(p.market ?? "").toUpperCase();
      const bKeyword = p.keyWord != null ? String(p.keyWord) : (p.productNameEn != null ? String(p.productNameEn) : "");
      const bPage = p.page != null ? String(p.page) : (p.pageNum != null ? String(p.pageNum) : "");
      const bSize = p.size != null ? String(p.size) : (p.pageSize != null ? String(p.pageSize) : "");
      const bStart = p.startCountryCode != null ? String(p.startCountryCode) : "";
      const bEnd = p.endCountryCode != null ? String(p.endCountryCode) : "";
      const bQty = (Array.isArray(p.products) && p.products[0] && (p.products[0] as Record<string, unknown>).quantity != null)
        ? String((p.products[0] as Record<string, unknown>).quantity) : "";
      const { data: nres } = await db.rpc("fn_cj_consume_invoke_nonce", {
        p_token: nonceHdr, p_method: method, p_pid: pid, p_vid: vid, p_external_url: externalUrl, p_source_id: sourceId,
        p_market: bMarket, p_keyword: bKeyword, p_page: bPage, p_size: bSize,
        p_start_country: bStart, p_end_country: bEnd, p_quantity: bQty,
      });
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

  if (!ALLOWED.includes(method)) return json({ ok: false, reason: "method_not_allowed", allowed: ALLOWED }, 400);

  const market = String(p.market ?? "").toUpperCase();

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
      return json({ ok: true, method, result: await r.json(), note: "account/points/limits per CJ; tier not assumed" });
    }
    if (method === "product.list") {
      // CJ product/listV2 (GET): official params are keyWord + page + size (NOT productNameEn/pageNum/pageSize).
      // Accept the stage2 planner's names and map them to CJ's.
      const qs = new URLSearchParams();
      const kw = (p.keyWord ?? p.productNameEn);
      if (kw != null && String(kw) !== "") qs.set("keyWord", String(kw));
      const page = (p.page ?? p.pageNum); if (page != null && String(page) !== "") qs.set("page", String(page));
      const size = (p.size ?? p.pageSize); if (size != null && String(size) !== "") qs.set("size", String(size));
      if (p.categoryId != null && String(p.categoryId) !== "") qs.set("categoryId", String(p.categoryId));
      if (p.countryCode != null && String(p.countryCode) !== "") qs.set("countryCode", String(p.countryCode));
      const r = await fetch(`${CJ}/product/listV2?${qs.toString()}`, { headers: h });
      return json({ ok: true, method, result: await r.json(),
        note: "listV2 (keyWord/page/size) candidates; ingest via fn_stage2_cj_search_complete -> strict fn_resolve_supplier_identity (similarity != exact)" });
    }
    if (method === "product.query") {
      const r = await fetch(`${CJ}/product/query?pid=${encodeURIComponent(pid ?? "")}`, { headers: h });
      return json({ ok: true, method, result: await r.json() });
    }
    if (method === "stock.query_by_vid") {
      const r = await fetch(`${CJ}/product/stock/queryByVid?vid=${encodeURIComponent(vid ?? "")}`, { headers: h });
      return json({ ok: true, method, result: await r.json() });
    }
    if (method === "sourcing.query_list") {
      const sid = String(p.api_source_id ?? sourceId ?? "");
      const r = await fetch(`${CJ}/product/sourcing/queryList?sourceId=${encodeURIComponent(sid)}`, { headers: h });
      return json({ ok: true, method, result: await r.json() });
    }
    if (method === "freight.calculate") {
      // BE389: SERVER-CONSTRUCTED request only. public.fn_cj_execute_dispatch derives startCountryCode from the
      // supplier's stored verified shipping lines (shipping_country_codes), sets endCountryCode = the authorized
      // market, and binds products to the nonce-bound vid + a validated positive-integer quantity. Here we accept
      // ONLY the official CJ Section-1.1 contract fields and reject everything else, so caller/nested-payload
      // manipulation and cross-country / product substitution fail closed. Official body + point cost:
      //   POST /logistic/freightCalculate {startCountryCode,endCountryCode,products:[{quantity,vid}]} = 10 points.
      // Already gated+budgeted+audited by fn_cj_execute_gate (mig_408); results feed fn_resolve_supplier_economics.
      const start = typeof p.startCountryCode === "string" ? p.startCountryCode.trim().toUpperCase() : "";
      const end = typeof p.endCountryCode === "string" ? p.endCountryCode.trim().toUpperCase() : "";
      const prodsIn = Array.isArray(p.products) ? p.products : [];
      if (!/^[A-Z]{2}$/.test(start) || !/^[A-Z]{2}$/.test(end) || prodsIn.length === 0 || prodsIn.length > 1) {
        return json({ ok: false, reason: "freight_request_not_server_constructed", gate }, 200);
      }
      const products: Array<{ vid: string; quantity: number }> = [];
      for (const it of prodsIn) {
        const o = (it ?? {}) as Record<string, unknown>;
        const v = o.vid != null ? String(o.vid) : "";
        const q = Number(o.quantity);
        if (!v || !Number.isInteger(q) || q < 1 || q > 1000) {
          return json({ ok: false, reason: "freight_products_invalid", gate }, 200);
        }
        products.push({ vid: v, quantity: q });
      }
      // Defense in depth: the product line MUST match the nonce-bound vid (no product substitution).
      if (vid && !products.every((x) => x.vid === vid)) {
        return json({ ok: false, reason: "freight_vid_not_bound", gate }, 200);
      }
      const fb = { startCountryCode: start, endCountryCode: end, products };
      const r = await fetch(`${CJ}/logistic/freightCalculate`, { method: "POST", headers: h, body: JSON.stringify(fb) });
      return json({ ok: true, method, result: await r.json(), request: fb,
        note: "freight via /logistic/freightCalculate (server-constructed {startCountryCode,endCountryCode,products}); origin derived from stored verified shipping lines (not assumed); feed fn_resolve_supplier_economics for landed cost; CJ-ready vs factory inventory kept distinct; shipping estimate != delivery guarantee; unknown fees stay UNKNOWN (not zero)" });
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
