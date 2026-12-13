// STRATELOQ — Assignment H3: authorized Kalodata research-image CACHE worker.
// ----------------------------------------------------------------------------
// Closes the demonstrated storage/orchestration gap: Kalodata Product Rank MAIN
// images have a source_url reference but no storage_ref, so the already-deployed
// research-display resolver (kalodata-research-image-url -> fn_product_image_signed_ref,
// which requires storage_ref + cache_state='CACHED') can never serve them.
//
// This worker fetches the AUTHORIZED Product Rank main image (DIRECT_URL, not a paid
// Kalodata API call), stores the bytes in the PRIVATE research bucket, and sets
// storage_ref + cache_state + content_hash. It does NOT purchase hosted-image
// services and consumes NO Kalodata acquisition credits.
//
// Authorization (fail-closed, reuse of the kalodata-discovery pattern):
//   - gateway verify_jwt=true (anon JWT)
//   - one-time nonce in kalodata_invoke_nonce (method='IMAGE_CACHE') minted by the
//     founder-only SQL dispatcher fn_kalodata_image_cache_dispatch; consumed here.
//   - re-checks catalogue_source_rights.display_cache_images_cleared for KALODATA.
//   - only KALODATA + PROVIDER_DISCOVERY_REFERENCE + is_primary assets, from an
//     allowlisted TikTok/Kalodata CDN host.
// REFERENCE_ONLY is preserved (rights_state untouched); private bucket; no customer
// download (only short-lived signed URLs via the existing resolver); PAL preserved.

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BUCKET = "pulse-research-reference";
const MAX_BYTES = 5 * 1024 * 1024;
const HOST_SUFFIXES = ["tiktokcdn-eu.com", "tiktokcdn-us.com", "tiktokcdn.com", "ibyteimg.com", "byteimg.com"];

const CORS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-pulse-nonce",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, s = 200) =>
  new Response(JSON.stringify(b), { status: s, headers: { ...CORS, "Content-Type": "application/json", "cache-control": "no-store" } });

async function rest(path: string, init: RequestInit = {}) {
  return await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...init,
    headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": "application/json", ...(init.headers || {}) },
  });
}

function extFor(ct: string): string {
  const c = (ct || "").toLowerCase();
  if (c.includes("png")) return "png";
  if (c.includes("webp")) return "webp";
  if (c.includes("gif")) return "gif";
  if (c.includes("avif")) return "avif";
  return "jpg";
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") return new Response("ok", { status: 200, headers: CORS });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  if (!SUPABASE_URL || !SERVICE_KEY) return json({ error: "server_not_configured" }, 500);

  let body: Record<string, unknown> = {};
  try { body = await req.json(); } catch { /* ignore */ }
  const nonce = String(req.headers.get("x-pulse-nonce") || body?.nonce || "");
  const assetIds: string[] = Array.isArray(body?.asset_ids) ? (body!.asset_ids as string[]).map(String) : [];
  const dryRun = body?.dry_run === true;
  if (!nonce) return json({ error: "nonce_required" }, 401);
  if (assetIds.length === 0) return json({ error: "no_asset_ids" }, 400);
  if (assetIds.length > 25) return json({ error: "too_many_assets" }, 400);

  // 1) consume one-time nonce (method IMAGE_CACHE, unused)
  const nq = await rest(`kalodata_invoke_nonce?token=eq.${encodeURIComponent(nonce)}&method=eq.IMAGE_CACHE&used_at=is.null&select=token`, {
    method: "PATCH", headers: { Prefer: "return=representation" }, body: JSON.stringify({ used_at: new Date().toISOString() }),
  });
  if (!nq.ok) return json({ error: "nonce_check_failed" }, 502);
  const nrows = await nq.json();
  if (!Array.isArray(nrows) || nrows.length !== 1) return json({ error: "invalid_or_used_nonce" }, 403);

  // 2) re-check caching rights (fail-closed)
  const rq = await rest(`catalogue_source_rights?source_provider=eq.KALODATA&select=display_cache_images_cleared,display_derived_cleared`);
  const rrows = rq.ok ? await rq.json() : [];
  if (!Array.isArray(rrows) || rrows.length !== 1 || rrows[0]?.display_cache_images_cleared !== true) {
    return json({ error: "cache_rights_not_cleared" }, 403);
  }

  const results: unknown[] = [];
  for (const id of assetIds) {
    try {
      const aq = await rest(`product_image_assets?id=eq.${id}&select=id,tenant_id,product_id,source_provider,source_url,rights_state,is_primary,storage_ref`);
      const arows = aq.ok ? await aq.json() : [];
      const a = Array.isArray(arows) && arows.length === 1 ? arows[0] : null;
      if (!a) { results.push({ asset_id: id, status: "not_found" }); continue; }
      if (a.source_provider !== "KALODATA") { results.push({ asset_id: id, status: "not_kalodata" }); continue; }
      if (a.rights_state !== "PROVIDER_DISCOVERY_REFERENCE") { results.push({ asset_id: id, status: "rights_not_reference" }); continue; }
      if (a.is_primary !== true) { results.push({ asset_id: id, status: "not_primary_main_image" }); continue; }
      if (a.storage_ref) { results.push({ asset_id: id, status: "already_cached" }); continue; }
      const src = String(a.source_url || "");
      let host = "";
      try { host = new URL(src).hostname.toLowerCase(); } catch { /* ignore */ }
      if (!host || !HOST_SUFFIXES.some((s) => host === s || host.endsWith("." + s))) {
        results.push({ asset_id: id, status: "host_not_allowlisted", host }); continue;
      }
      if (dryRun) { results.push({ asset_id: id, status: "dry_run_eligible", host }); continue; }

      const img = await fetch(src, { headers: { "User-Agent": "Strateloq-Research-Cache/1.0" } });
      if (!img.ok) { results.push({ asset_id: id, status: "fetch_failed", http: img.status }); continue; }
      const ct = img.headers.get("content-type") || "image/jpeg";
      if (!ct.toLowerCase().startsWith("image/")) { results.push({ asset_id: id, status: "not_image", content_type: ct }); continue; }
      const buf = new Uint8Array(await img.arrayBuffer());
      if (buf.byteLength === 0 || buf.byteLength > MAX_BYTES) { results.push({ asset_id: id, status: "bad_size", bytes: buf.byteLength }); continue; }
      const digest = await crypto.subtle.digest("SHA-256", buf);
      const hash = Array.from(new Uint8Array(digest)).map((x) => x.toString(16).padStart(2, "0")).join("");
      const objectPath = `${a.tenant_id}/kalodata/${id}.${extFor(ct)}`;

      const up = await fetch(`${SUPABASE_URL}/storage/v1/object/${BUCKET}/${objectPath}`, {
        method: "POST",
        headers: { apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}`, "Content-Type": ct, "x-upsert": "true", "cache-control": "3600" },
        body: buf,
      });
      if (!up.ok) { results.push({ asset_id: id, status: "upload_failed", http: up.status, detail: (await up.text()).slice(0, 200) }); continue; }

      const storageRef = `${BUCKET}/${objectPath}`;
      const patch = await rest(`product_image_assets?id=eq.${id}`, {
        method: "PATCH", headers: { Prefer: "return=minimal" },
        body: JSON.stringify({ storage_ref: storageRef, cache_state: "CACHED", content_hash: hash, source_url_expires_at: new Date(Date.now() + 1000 * 60 * 60 * 24 * 7).toISOString() }),
      });
      if (!patch.ok) { results.push({ asset_id: id, status: "db_update_failed", http: patch.status }); continue; }
      results.push({ asset_id: id, status: "CACHED", bytes: buf.byteLength, storage_ref: storageRef, content_hash: hash.slice(0, 16) });
    } catch (e) {
      results.push({ asset_id: id, status: "error", detail: String(e).slice(0, 200) });
    }
  }

  return json({
    status: "ok", dry_run: dryRun, processed: results.length, results,
    authority: "REFERENCE_ONLY", bucket: BUCKET,
    note: "authorized Kalodata Product Rank main images cached to the PRIVATE research bucket for authenticated research-workspace display; reference-only; no download; no Kalodata credit consumed; no hosted-image purchase",
    contract: "pulse_kalodata_image_cache_v1",
  });
});
