// Strateloq PIA — secure reference/output signer (§16).
// Mints short-lived signed URLs for PRIVATE storage buckets so the generation
// pipeline (and the My Searches frontend, via an authenticated+PAL wrapper) can
// hand a fetchable URL to an image executor WITHOUT ever embedding the
// service-role key client-side.
//
// Authorization (either is accepted):
//   1. header  x-strateloq-sign-secret : <STRATELOQ_SIGN_SECRET>   (trusted backend/frontend-wrapper callers)
//   2. header  Authorization: Bearer <service-role key>            (server-side pipeline callers, e.g. n8n)
// The service-role key is used server-side only (from env) to create the signed URL; it is never returned.
//
// Deployed with verify_jwt=false. The signing secret and service-role key live only in the
// edge-function environment (Supabase secret store) and the server-side n8n credential —
// never in the frontend bundle, the repository, or logs.
import { createClient } from "jsr:@supabase/supabase-js@2";

const SIGN_SECRET = Deno.env.get("STRATELOQ_SIGN_SECRET") ?? "";
const SB_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SB_SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const ALLOWED_BUCKETS = new Set([
  "pulse-generated-media",
  "pulse-product-imports",
  "pulse-research-reference",
]);

function eq(a: string, b: string): boolean {
  if (a.length !== b.length || a.length === 0) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req) => {
  const json = (o: unknown, s = 200) =>
    new Response(JSON.stringify(o), { status: s, headers: { "content-type": "application/json" } });

  if (req.method !== "POST") return json({ ok: false, error: "method_not_allowed" }, 405);
  if (!SIGN_SECRET || !SB_URL || !SB_SERVICE) return json({ ok: false, error: "signer_not_configured" }, 503);

  const headerSecret = req.headers.get("x-strateloq-sign-secret") ?? "";
  const auth = (req.headers.get("authorization") ?? "").replace(/^Bearer\s+/i, "");
  const authorized = eq(headerSecret, SIGN_SECRET) || eq(auth, SB_SERVICE);
  if (!authorized) return json({ ok: false, error: "unauthorized" }, 401);

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json({ ok: false, error: "bad_json" }, 400); }

  const bucket = String(body.bucket ?? "");
  const path = String(body.path ?? "").replace(/^\/+/, "");
  const rawExp = parseInt(String(body.expiresIn ?? "3600"), 10);
  const expiresIn = Math.min(Math.max(Number.isFinite(rawExp) ? rawExp : 3600, 60), 86400);

  if (!ALLOWED_BUCKETS.has(bucket)) return json({ ok: false, error: "bucket_not_allowed" }, 400);
  if (!path || path.includes("..")) return json({ ok: false, error: "bad_path" }, 400);

  const supabase = createClient(SB_URL, SB_SERVICE);
  const { data, error } = await supabase.storage.from(bucket).createSignedUrl(path, expiresIn);
  if (error) return json({ ok: false, error: error.message }, 400);
  return json({ ok: true, bucket, path, expiresIn, signed_url: data.signedUrl });
});
