// pia-generate — authenticated PIA production orchestrator (§1/§2/§3).
// My Searches -> authenticate founder (user JWT) -> identity-resolution gate -> budget reservation
//  -> creative direction -> eligible-reference resolution (via secure signer) -> bounded
//  generate+evaluate+identity loop -> register canonical reference -> settle spend -> audit.
// Reuses existing verified components; no duplication. Service-role + webhook secret stay server-side.
import { createClient } from "jsr:@supabase/supabase-js@2";

const SB_URL = Deno.env.get("SUPABASE_URL")!;
const SB_ANON = Deno.env.get("SUPABASE_ANON_KEY")!;
const SB_SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const WH_SECRET = Deno.env.get("STRATELOQ_WEBHOOK_SECRET") || Deno.env.get("STRATELOQ_SIGN_SECRET") || "";
const SECRET_SOURCE = Deno.env.get("STRATELOQ_WEBHOOK_SECRET") ? "STRATELOQ_WEBHOOK_SECRET" : (Deno.env.get("STRATELOQ_SIGN_SECRET") ? "STRATELOQ_SIGN_SECRET" : "none");
const N8N = "https://tradingb.app.n8n.cloud/webhook";
const EXECUTOR = N8N + "/pulse-creative-image";            // OpenAI edits executor (persists to storage)
const JUDGE = N8N + "/pulse-saas-quality-judge";           // operational pixel evaluator
const VALIDATOR = N8N + "/pulse-gemini-identity-validate"; // identity comparison
const SIGN_FN = SB_URL + "/functions/v1/pia-ref-sign";
const MAX_TRIES = 2;
const THRESHOLD = 90;
const EST_PER = 0.08;

const j = (o: unknown, s = 200) =>
  new Response(JSON.stringify(o), { status: s, headers: { "content-type": "application/json" } });

async function wh(url: string, body: unknown) {
  const r = await fetch(url, {
    method: "POST",
    headers: { "content-type": "application/json", "x-pulse-webhook-secret": WH_SECRET },
    body: JSON.stringify(body),
  });
  const t = await r.text();
  let parsed: any; try { parsed = JSON.parse(t); } catch { parsed = { raw: t.slice(0, 300) }; }
  return { status: r.status, body: parsed };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return j({ ok: false, error: "method_not_allowed" }, 405);
  // Safe diagnostic probe: verifies whether the resolved webhook secret authenticates to the n8n
  // webhooks, without generating anything or exposing any value. Returns only an HTTP status.
  { let peek: any = null; try { peek = await req.clone().json(); } catch {}
    if (peek?.diag === true) {
      let st = 0, err = null;
      try { const r = await fetch(JUDGE, { method: "POST", headers: { "content-type": "application/json", "x-pulse-webhook-secret": WH_SECRET }, body: JSON.stringify({ generated_path: "__diag_probe__" }) }); st = r.status; } catch (e) { err = String(e); }
      return j({ diag: true, secret_source: SECRET_SOURCE, webhook_http_status: st, error: err,
        interpretation: (st === 401 || st === 403) ? "secret MISMATCH — n8n rejected the auth" : (st ? "secret MATCH — n8n accepted the auth (non-auth status " + st + ")" : "no response") });
    } }
  if (!SB_URL || !SB_SERVICE || !WH_SECRET)
    return j({ ok: false, error: "orchestrator_not_configured", hint: "set STRATELOQ_WEBHOOK_SECRET" }, 503);

  const authHeader = req.headers.get("Authorization") ?? "";
  const userClient = createClient(SB_URL, SB_ANON, {
    global: { headers: { Authorization: authHeader } }, auth: { persistSession: false },
  });
  const svc = createClient(SB_URL, SB_SERVICE, { auth: { persistSession: false } });

  // 1. Authenticate (founder user session)
  const { data: userData } = await userClient.auth.getUser();
  const actor = userData?.user?.id;
  if (!actor) return j({ ok: false, error: "unauthorized" }, 401);

  let input: any; try { input = await req.json(); } catch { return j({ ok: false, error: "bad_json" }, 400); }
  const product_id = String(input.product_id || "");
  const deliverable = String(input.deliverable || "standalone_studio_image");
  const idem = String(input.idempotency_key || "");
  const size = String(input.size || "1024x1024");
  if (!product_id || !idem) return j({ ok: false, error: "product_id_and_idempotency_key_required" }, 400);

  // 2. Identity-resolution gate (founder-only + tenant + exact-identity for commercial use)
  const { data: idres, error: idErr } = await userClient.rpc("fn_pia_identity_resolution_status", { p_product_id: product_id });
  if (idErr) return j({ ok: false, error: "identity_rpc_error", detail: idErr.message }, 400);
  if (idres?.status === "founder_only") return j({ ok: false, error: "founder_only" }, 403);
  if (idres?.status && idres.status !== "ok") return j({ ok: false, error: idres.status }, 403);
  if (!idres?.exact_product_commercial_use_allowed)
    return j({ ok: false, error: "identity_insufficient_for_commercial_use", tier: idres?.tier, elevation_path: idres?.elevation_path }, 409);

  // 3. Budget reservation (atomic, idempotent, ceiling-enforced)
  const { data: resv, error: rErr } = await userClient.rpc("fn_pia_reserve_image_spend",
    { p_idempotency_key: idem, p_est_cost: EST_PER * MAX_TRIES, p_product_id: product_id, p_deliverable: deliverable });
  if (rErr) return j({ ok: false, error: "reserve_rpc_error", detail: rErr.message }, 400);
  if (resv?.idempotent) return j({ ok: false, error: "duplicate_request_blocked", status: resv.status }, 409);
  if (!resv?.ok) return j({ ok: false, error: resv?.reason || "reservation_denied", remaining_usd: resv?.remaining_usd }, 402);

  // 4. Creative direction
  const { data: cd, error: cdErr } = await userClient.rpc("fn_pia_image_creative_direction", { p_product_id: product_id, p_deliverable: deliverable });
  if (cdErr || cd?.status !== "ok") { await userClient.rpc("fn_pia_settle_image_spend", { p_idempotency_key: idem, p_actual_cost: 0 }); return j({ ok: false, error: "creative_direction_failed", detail: cdErr?.message || cd?.status }, 400); }
  const model = cd.model;

  // 5. Eligible-reference resolution (REFERENCE_CONDITIONED) via the secure signer
  let source_image_url: string | null = null;
  if (String(cd.reference_mode || "").startsWith("REFERENCE_CONDITIONED")) {
    const { data: refs } = await userClient.rpc("fn_pia_eligible_references", { p_product_id: product_id });
    const list = refs?.references || refs?.eligible || refs?.items || [];
    const storage_ref = list?.[0]?.storage_ref || list?.[0]?.path;
    if (storage_ref && storage_ref.includes("/")) {
      const idx = storage_ref.indexOf("/");
      const bucket = storage_ref.slice(0, idx); const path = storage_ref.slice(idx + 1);
      const sr = await fetch(SIGN_FN, { method: "POST", headers: { "content-type": "application/json", Authorization: "Bearer " + SB_SERVICE }, body: JSON.stringify({ bucket, path, expiresIn: 3600 }) });
      const sj = await sr.json().catch(() => ({})); source_image_url = sj?.signed_url || null;
    }
  }
  if (!source_image_url) {
    await userClient.rpc("fn_pia_settle_image_spend", { p_idempotency_key: idem, p_actual_cost: 0 });
    return j({ ok: false, error: "no_eligible_reference_for_reference_conditioned_generation", tier: idres.tier }, 409);
  }

  // 6. Bounded generate -> evaluate -> identity-validate -> correct loop
  let prompt = cd.prompt; let best: any = null; const attempts: any[] = []; let generated = 0;
  for (let attempt = 1; attempt <= MAX_TRIES; attempt++) {
    const gen = await wh(EXECUTOR, { job_id: idem + "-a" + attempt, model, quality: "high", size, source_image_url, prompt });
    const storage_path = gen.body?.storage_path || (gen.body?.storage_ref ? String(gen.body.storage_ref).replace("pulse-generated-media/", "") : null);
    if (!storage_path) { attempts.push({ attempt, error: "generation_failed", gen: gen.body }); continue; }
    generated++;
    const judged = await wh(JUDGE, { generated_path: storage_path, feature_list: (cd.identity_must_preserve || []).join("; ") });
    const sc = judged.body?.scores || {};
    const val = await wh(VALIDATOR, { reference_url: source_image_url, generated_path: storage_path });
    const verdict = val.body?.identity_validation?.verdict;
    const pass = (sc.total >= THRESHOLD) && !sc.critical_fail && verdict === "IDENTITY_VALIDATED";
    const rec: any = { attempt, storage_ref: "pulse-generated-media/" + storage_path, storage_path, total: sc.total ?? null, critical_fail: !!sc.critical_fail, identity: verdict ?? null, deficiencies: sc.visible_deficiencies || [] };
    attempts.push({ attempt: rec.attempt, storage_ref: rec.storage_ref, total: rec.total, critical_fail: rec.critical_fail, identity: rec.identity, deficiencies: rec.deficiencies });
    if (!best || (sc.total || 0) > (best.total || 0)) best = rec;
    if (pass) { best = { ...rec, accepted: true }; break; }
    const corr = (sc.recommended_corrections || []).join("; ") || "increase photographic realism and exact identity fidelity; remove any CGI/render cues";
    prompt = cd.prompt + " CORRECTION (previous attempt total " + (sc.total) + (verdict && verdict !== "IDENTITY_VALIDATED" ? ", identity " + verdict : "") + "): " + corr;
  }

  const accepted = !!best?.accepted;
  const actual = +(EST_PER * generated).toFixed(4);
  await userClient.rpc("fn_pia_settle_image_spend", { p_idempotency_key: idem, p_actual_cost: actual });

  const auditRow = { user_id: actor, product_id, deliverable, provider: "OPENAI_GPT_IMAGE", model, size, storage_ref: best?.storage_ref ?? null, evaluator_total: best?.total ?? null, evaluator_pass: accepted, critical_fail: best?.critical_fail ?? null, est_cost_usd: actual, idempotency_key: idem, reference_mode: cd.reference_mode, attempt: best?.attempt ?? null };

  if (accepted) {
    await userClient.rpc("fn_pia_register_first_party_reference", { p_product_id: product_id, p_storage_ref: best.storage_ref, p_display_url: null, p_mime: "image/png", p_provenance: { provider: "OPENAI_GPT_IMAGE", model, deliverable, idempotency_key: idem, evaluator_total: best.total, identity: best.identity, generated_by: "pia-generate" } });
    await svc.from("pia_generation_audit").insert(auditRow);
    return j({ ok: true, accepted: true, asset: { storage_ref: best.storage_ref, total: best.total, identity: best.identity }, attempts, actual_cost_usd: actual });
  }
  await svc.from("pia_generation_audit").insert(auditRow);
  return j({ ok: true, accepted: false, reason: "below_threshold_after_bounded_correction", best: best ? { storage_ref: best.storage_ref, total: best.total, identity: best.identity, critical_fail: best.critical_fail } : null, attempts, actual_cost_usd: actual });
});
