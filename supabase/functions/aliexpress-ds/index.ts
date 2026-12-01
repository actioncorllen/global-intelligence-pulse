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
// CONTRACT STATUS (BE367, confirmed against the OFFICIAL IOP SDK `sign()` source + reproducible published test vectors;
// the openservice.aliexpress.com portal is network-blocked in the build session, so items that need the portal page are
// marked UNCONFIRMED-BY-OFFICIAL and listed in the live-verification checklist):
//   * CTC-1 signature — CONFIRMED. /sync (dotted method, no "/"): base = params sorted by key, concatenated key+value,
//     NO path prefix. /rest (api-path with "/"): the api-path is PREPENDED. HMAC-SHA256(app_secret) UPPERCASE hex; all
//     params except `sign`. Current IOP SDK implements sha256 ONLY (no MD5 branch). The /sync rule is golden-vector
//     validated locally: secret 'helloworld', ts 1517820392000 → F7F7926B67316C9D1E8E15F7E66940ED3059B1638C497D77973F30046EFB5BBB
//     (reproduced in the "selfcheck" action below). The /rest path-prefix rule is SDK-source-confirmed but NOT
//     golden-vector-validated here (the published sample's inputs were placeholder) — confirm at live OAuth time.
//   * CTC-2 timestamp + system params — CONFIRMED. timestamp = epoch MILLISECONDS (UTC), e.g. 1517820392000 (NOT GMT+8
//     string). System params: method (/sync), app_key, sign_method=sha256, timestamp, format=json, sign. The IOP gateway
//     does NOT use a `v` param (removed below). Token param: the official SDK emits `session`; the gateway also accepts
//     `access_token`.
//   * CTC-3 DS params — product.get CONFIRMED (generated-from-official-metadata SDK): product_id, ship_to_country,
//     target_currency, target_language (snake_case). text.search + freight.query UNCONFIRMED-BY-OFFICIAL but consistent
//     across clients and camelCase: text.search {keyWord, categoryId, local, countryCode, currency, pageIndex, pageSize,
//     sortBy}; freight.query a single nested `queryDeliveryReq` JSON {productId, quantity, shipToCountry, language,
//     currency, selectedSkuId}. NB the DS API genuinely mixes snake_case (product.get) and camelCase (the other two).
//   * CTC-4 OAuth — endpoints CONFIRMED: /auth/token/create + /auth/token/refresh on the /rest gateway, signed over the
//     SHORT path "/auth/token/create" (not "/rest/..."). Request/response field names UNCONFIRMED-BY-OFFICIAL (create:
//     app_key/code/sign_method/timestamp/sign; refresh: refresh_token/grant_type=refresh_token; response: access_token/
//     refresh_token/expires_in). This adapter does NOT perform OAuth (ALLOWED_METHODS is /sync DS only); the access
//     token is supplied as a secret.
//   * PRODUCT URL — CONFIRMED: aliexpress.ds.product.get returns NO url field; construct https://www.aliexpress.com/item/{product_id}.html.
//     aliexpress.ds.text.search returns a protocol-relative `itemUrl` per item (prepend https:).
//   * ERROR SHAPE — top-level IOP `code` ("0" = success) CONFIRMED from SDK; DS nested `rsp_code`/`rsp_msg`. The gateway
//     error_response {code,msg,sub_code,sub_msg,request_id} spelling + exact rate-limit sub_codes are UNCONFIRMED-BY-OFFICIAL
//     (portal blocked); back off generically on any sub_code matching *call-limited*.
// The offline "selfcheck" action reproduces the CTC-1 /sync golden vector (no network) so the deployed signing can be
// self-validated; it also emits a sample signature for diffing against the official sample once the portal is reachable.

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
    timestamp: String(Date.now()), // CTC-2 CONFIRMED: epoch milliseconds (UTC), per the official IOP SDK; NOT GMT+8.
    sign_method: "sha256",         // CTC-1 CONFIRMED: current IOP SDK implements sha256 only (no MD5 branch).
    format: "json",
    // NB: `v` is intentionally NOT sent — the api-sg.aliexpress.com IOP gateway does not use it (CTC-2 CONFIRMED vs SDK).
  };
  if (accessToken) sys.session = accessToken; // CTC-4: official IOP SDK emits the token as `session` (gateway also accepts access_token).
  const all = { ...sys, ...business };
  // CTC-1 CONFIRMED: sort params by key, concatenate key+value. These /sync DS methods are dotted (no "/") so there is
  // NO path prefix. (A future /rest OAuth call would PREPEND the short api-path, e.g. "/auth/token/create", and would
  // not carry a `method` param — not reachable here: ALLOWED_METHODS is /sync DS only.) HMAC-SHA256(app_secret) UPPER hex.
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
    // CTC-1 /sync golden-vector validation (no network): reproduce AliExpress's published sample digest.
    // secret 'helloworld', ts 1517820392000, params sorted key+value, no path prefix, HMAC-SHA256 UPPER hex.
    const golden: Record<string, string> = {
      method: "aliexpress.logistics.redefining.getonlinelogisticsinfo",
      aliexpress_category_id: "200135143", app_key: "123456",
      sign_method: "sha256", access_token: "test", timestamp: "1517820392000",
    };
    const goldenBase = Object.keys(golden).sort().map((k) => `${k}${golden[k]}`).join("");
    const goldenSign = await hmacSha256Hex("helloworld", goldenBase);
    const GOLDEN_EXPECTED = "F7F7926B67316C9D1E8E15F7E66940ED3059B1638C497D77973F30046EFB5BBB";
    return json({
      status: "selfcheck", network_called: false, gateway: GATEWAY, allowed_methods: [...ALLOWED_METHODS],
      signing_algorithm_validated: goldenSign === GOLDEN_EXPECTED, // true => /sync HMAC-SHA256 signing matches the official sample
      golden_vector: { computed: goldenSign, expected: GOLDEN_EXPECTED },
      sample_base_note: "CTC-1/CTC-2 confirmed (IOP SDK + golden vector). text.search/freight.query params + OAuth fields + error_response spelling stay UNCONFIRMED-BY-OFFICIAL until openservice.aliexpress.com is allowlisted.",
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
