// STRATELOQ — Assignment I1: subscriber-facing delivery of a PUBLISHED catalogue
// product's authorized image via a SHORT-LIVED signed URL.
// Faithful reuse of the media-asset-url / kalodata-research-image-url security model,
// but authorized by CATALOGUE PUBLICATION + subscriber entitlement (fn_catalogue_image_signed_ref),
// NOT by asset ownership — so an entitled subscriber sees a published research product's
// image without ever reaching an arbitrary founder-private asset. The private storage path
// is resolved server-side and never returned to the browser; only the signed URL is.
// Research-reference images are REFERENCE_ONLY (never ads/storefront/commercial creative).

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const TTL = 300;

const CORS: Record<string, string> = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, s = 200): Response =>
  new Response(JSON.stringify(b), { status: s, headers: { ...CORS, "Content-Type": "application/json", "cache-control": "no-store" } });

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method === "OPTIONS") return new Response("ok", { status: 200, headers: CORS });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  if (!SUPABASE_URL || !SERVICE_KEY) return json({ error: "server_not_configured" }, 500);
  const auth = req.headers.get("Authorization") || "";
  if (!auth.toLowerCase().startsWith("bearer ")) return json({ error: "unauthenticated" }, 401);

  let catId = "";
  try { const b = await req.json(); catId = String(b?.catalogue_id ?? ""); } catch { /* ignore */ }
  if (!catId) return json({ error: "catalogue_id_required" }, 400);

  // Ownership/entitlement check as the CALLER (auth.uid / entitlement enforced inside the RPC).
  const rpc = await fetch(`${SUPABASE_URL}/rest/v1/rpc/fn_catalogue_image_signed_ref`, {
    method: "POST",
    headers: { "Content-Type": "application/json", apikey: ANON_KEY, Authorization: auth },
    body: JSON.stringify({ p_catalogue_id: catId }),
  });
  if (!rpc.ok) return json({ error: "lookup_failed" }, 502);
  const owned = await rpc.json();
  if (owned?.status !== "ok") return json({ error: owned?.status ?? "forbidden" }, owned?.status === "forbidden" ? 403 : 404);

  const bucket = String(owned.bucket || "");
  const ref = String(owned.storage_ref ?? "");
  const objectPath = ref.startsWith(`${bucket}/`) ? ref.slice(bucket.length + 1) : ref;
  if (!bucket || !objectPath) return json({ error: "no_object_path" }, 502);

  const sign = await fetch(`${SUPABASE_URL}/storage/v1/object/sign/${bucket}/${objectPath}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", apikey: SERVICE_KEY, Authorization: `Bearer ${SERVICE_KEY}` },
    body: JSON.stringify({ expiresIn: TTL }),
  });
  if (!sign.ok) return json({ error: "sign_failed" }, 502);
  const signed = await sign.json();
  const path = signed?.signedURL ?? signed?.signedUrl;
  if (!path) return json({ error: "no_signed_url" }, 502);

  return json({
    status: "ok",
    signed_url: `${SUPABASE_URL}/storage/v1${String(path).startsWith("/") ? "" : "/"}${path}`,
    expires_in: TTL,
    image_state: owned.image_state,
    authority: owned.authority,
    commercial_use: owned.commercial_use,
    attribution: owned.attribution,
    note: "published catalogue product image; short-lived signed URL; research-reference is REFERENCE_ONLY — never ads/storefront/commercial creative",
  });
});
