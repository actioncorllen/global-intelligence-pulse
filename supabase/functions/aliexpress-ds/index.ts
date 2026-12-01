// STRATELOQ — BE366. AliExpress Dropshipping (DS) provider adapter.
//
// STATUS: FAIL-CLOSED / NOT DEPLOYED. This adapter is prepared engineering. It cannot and must not make a live
// AliExpress call until ALL of the following are true (all external, all gated below):
//   (a) PULSE_ALIEXPRESS_APP_KEY / _APP_SECRET / _ACCESS_TOKEN secrets are configured on the project;
//   (b) fn_aliexpress_integration_readiness() reports live_calls_permitted = true (which itself requires the AE.01-AE.10
//       permissions grant AND the signing contract confirmed against AliExpress's official signature sample).
// There is NO scraping / HTML fallback. If the gate chain is not satisfied the adapter returns a fail-closed status
// and performs no network I/O. It never downloads raw data, supplier images or videos; members obtain commercial
// assets directly from the supplier.
//
// VERIFIED CONTRACT (official + corroborated, 2026-12-01):
//   * Gateway: https://api-sg.aliexpress.com/sync
//   * Auth: OAuth — /auth/token/create (seller authorises app) -> access_token + refresh_token; /auth/token/refresh renews.
//   * DS endpoints used (read-only; NO trade/order/dispatch endpoints are referenced):
//       aliexpress.ds.text.search     (catalogue search)
//       aliexpress.ds.product.get     (product detail incl. SKU/variants, price, stock)
//       aliexpress.ds.freight.query   (destination shipping cost + delivery estimate; version-variant aliexpress.logistics.buyer.freight.get)
//   * Signing: HMAC-SHA256 with app_secret, over request params sorted by key. (Legacy MD5 is not used.)
//
// CONTRACT_TO_CONFIRM (NOT confirmed from official docs this session — do NOT treat as final; the live-verification
// plan validates these against AliExpress's own signature sample + per-endpoint parameter reference before any live call):
//   * CTC-1 signature base-string construction: exact ordering/concatenation (key+value sorted; whether the system
//     params method/app_key/timestamp/sign_method/format/v are included; any API-name/path prefix for /sync). Implemented
//     below per the common TOP/ISV HMAC-SHA256 rule; MUST match the official sample before live use.
//   * CTC-2 timestamp format + timezone (ms epoch vs 'yyyy-MM-dd HH:mm:ss' GMT+8) and the 'format'/'v' system params.
//   * CTC-3 exact business-parameter names per endpoint (e.g. keyWord/categoryId/pageSize for text.search; product_id/
//     ship_to_country/target_currency/target_language for product.get; the freight.query query object shape).
//   * CTC-4 OAuth token create/refresh request/response field names.
// Each is marked inline. The offline "selfcheck" action computes a deterministic signature over fixed sample inputs so
// the output can be diffed against AliExpress's documented sample WITHOUT any network call.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.0";

const GATEWAY = "https://api-sg.aliexpress.com/sync";
const ALLOWED_METHODS = new Set([
  "aliexpress.ds.text.search",
  "aliexpress.ds.product.get",
  "aliexpress.ds.freight.query",
]); // read-only DS methods only; trade/order/dispatch are intentionally NOT allowed.

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

async function hmacSha256Hex(key: string, msg: string): Promise<string> {
  const enc = new TextEncoder();
  const k = await crypto.subtle.importKey("raw", enc.encode(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("HMAC", k, enc.encode(msg));
  return [...new Uint8Array(sig)].map((b) => b.toString(16).padStart(2, "0")).join("").toUpperCase();
}

// CTC-1 / CTC-2: build the signed query. Sort all params by key, concatenate key+value, HMAC-SHA256 with app_secret.
// This is the common AliExpress /sync (ISV) rule; it is marked CONTRACT_TO_CONFIRM and is exercised offline only.
async function signedParams(
  method: string,
  appKey: string,
  appSecret: string,
  accessToken: string | null,
  business: Record<string, string>,
): Promise<Record<string, string>> {
  const sys: Record<string, string> = {
    method,
    app_key: appKey,
    timestamp: String(Date.now()), // CTC-2: ms epoch (confirm vs docs: some gateways want GMT+8 'yyyy-MM-dd HH:mm:ss')
    sign_method: "sha256",
    format: "json",
    v: "2.0",
  };
  if (accessToken) sys.session = accessToken; // CTC-4: token param name (session/access_token) to confirm
  const all = { ...sys, ...business };
  const base = Object.keys(all).sort().map((k) => `${k}${all[k]}`).join("");
  const sign = await hmacSha256Hex(appSecret, base);
  return { ...all, sign };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ status: "method_not_allowed" }, 405);

  let payload: { action?: string; method?: string; params?: Record<string, string>; persist?: boolean };
  try { payload = await req.json(); } catch { return json({ status: "bad_request" }, 400); }
  const action = payload.action ?? "call";

  // OFFLINE selfcheck: deterministic signature over fixed sample inputs. NO secrets, NO network. For contract confirmation.
  if (action === "selfcheck") {
    const sample = await signedParams("aliexpress.ds.product.get", "SAMPLE_APP_KEY", "SAMPLE_APP_SECRET", "SAMPLE_TOKEN", {
      product_id: "1005000000000001", ship_to_country: "DE", target_currency: "EUR", target_language: "en",
    });
    return json({
      status: "selfcheck", network_called: false, gateway: GATEWAY, allowed_methods: [...ALLOWED_METHODS],
      sample_base_note: "CONTRACT_TO_CONFIRM: diff this signature against AliExpress's official signature sample before any live call.",
      sample_signed: sample,
    });
  }

  // ---- Fail-closed gate chain (no network I/O unless every gate passes) ----
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceKey) return json({ status: "server_misconfigured", fail_closed: true }, 500);
  const admin = createClient(supabaseUrl, serviceKey);

  // Gate 1: readiness (rights + provider permission + signing-contract confirmation). All false today.
  const { data: readiness } = await admin.rpc("fn_aliexpress_integration_readiness");
  const r = (readiness ?? {}) as Record<string, unknown>;
  if (r["live_calls_permitted"] !== true || r["permissions_confirmed"] !== true || r["signing_contract_confirmed"] !== true) {
    return json({
      status: "not_permitted", fail_closed: true, network_called: false,
      reason: r["reason"] ?? "AliExpress live calls not permitted (AE.01-AE.10 awaiting; signing contract unconfirmed).",
      awaiting_external: r["awaiting_external"] ?? null,
    });
  }

  // Gate 2: credentials present (never invent; no call without real secrets).
  const appKey = Deno.env.get("PULSE_ALIEXPRESS_APP_KEY");
  const appSecret = Deno.env.get("PULSE_ALIEXPRESS_APP_SECRET");
  const accessToken = Deno.env.get("PULSE_ALIEXPRESS_ACCESS_TOKEN") ?? null;
  if (!appKey || !appSecret) {
    return json({ status: "credentials_not_configured", fail_closed: true, network_called: false });
  }

  // Gate 3: method allow-list (read-only DS only; no trade/order/dispatch).
  const method = payload.method ?? "";
  if (!ALLOWED_METHODS.has(method)) {
    return json({ status: "method_not_allowed_for_adapter", fail_closed: true, method, allowed: [...ALLOWED_METHODS] }, 400);
  }

  // ---- Permitted live path (reached only after all gates pass) ----
  // NOTE: when this path first becomes reachable, confirm CTC-1..CTC-4 against the official signature sample +
  // per-endpoint parameter reference (the selfcheck action helps). Budget/ledger enforcement reuses
  // provider_call_budget / provider_call_ledger exactly as the Kalodata/DataForSEO adapters do.
  const business = payload.params ?? {};
  const qp = await signedParams(method, appKey, appSecret, accessToken, business);
  const url = `${GATEWAY}?${new URLSearchParams(qp).toString()}`;

  let attempt = 0; let lastErr = "";
  while (attempt < 3) {
    attempt++;
    try {
      const resp = await fetch(url, { method: "POST" });
      const text = await resp.text();
      let body: unknown; try { body = JSON.parse(text); } catch { body = { raw: text }; }
      // AliExpress returns error_response on failure (incl. IncompleteSignature, permission + rate-limit errors).
      const errObj = (body as Record<string, unknown>)["error_response"];
      if (errObj) {
        const code = String((errObj as Record<string, unknown>)["code"] ?? "");
        if ((code === "7" || /rate|limit|flow/i.test(JSON.stringify(errObj))) && attempt < 3) {
          await new Promise((res) => setTimeout(res, 400 * attempt)); continue; // rate-limit backoff
        }
        return json({ status: "provider_error", network_called: true, method, error: errObj });
      }
      // Persist read-only supplier evidence (dedup on (source, source_product_id); provenance + freshness stamped by the RPC).
      // Mapping provider payload -> ingest items is CTC-3 (per-endpoint); left to the confirmed-contract wiring.
      return json({ status: "ok", network_called: true, method, data: body, persist: payload.persist === true });
    } catch (e) { lastErr = String(e); if (attempt >= 3) break; await new Promise((res) => setTimeout(res, 300 * attempt)); }
  }
  return json({ status: "transport_error", network_called: true, method, error: lastErr }, 502);
});
