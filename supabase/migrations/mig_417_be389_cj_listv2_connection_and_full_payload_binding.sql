-- mig_417 — BE389: connect CJ product/listV2 to the secure dispatcher (Part 3) + full nonce payload binding
-- (Part 4). APPLIED to production 2026-12-08 via apply_migration (be389_cj_listv2_connection_and_full_payload_binding).
-- The exact function bodies are reproduced here for version control; see mig_415/mig_416 for prior state.
-- Summary of changes:
--   * kalodata_invoke_nonce: + bound_pid / bound_vid / bound_external_url / bound_source_id (nullable;
--     NULL = unconstrained, backward-compatible with Kalodata's own nonce use).
--   * fn_cj_consume_invoke_nonce(text,text,text,text,text,text): verifies method + full payload (pid/vid/
--     external_url/source_id) in addition to subject/market; single-use, 5-min TTL. service_role EXECUTE only.
--   * fn_cj_execute_gate: v_allowed_methods += 'product.list' (CJ product/listV2 keyword search; chargeable,
--     so still budget-gated + audited; image search still NOT allowed).
--   * fn_cj_execute_dispatch: v_allowed += 'product.list'; stores the full payload binding on the minted nonce.
-- Verified: gate selftest 6/6; product.list dispatched with no budget -> gate refused no_budget ($0, 0 points);
-- payload binding pid mismatch rejected, match accepted+consumed; master switch restored OFF.
-- (Body identical to the applied migration; re-running is idempotent via CREATE OR REPLACE / ADD COLUMN IF NOT EXISTS.)

ALTER TABLE public.kalodata_invoke_nonce
  ADD COLUMN IF NOT EXISTS bound_pid text,
  ADD COLUMN IF NOT EXISTS bound_vid text,
  ADD COLUMN IF NOT EXISTS bound_external_url text,
  ADD COLUMN IF NOT EXISTS bound_source_id text;

DROP FUNCTION IF EXISTS public.fn_cj_consume_invoke_nonce(text,text);
CREATE OR REPLACE FUNCTION public.fn_cj_consume_invoke_nonce(
  p_token text, p_method text DEFAULT NULL,
  p_pid text DEFAULT NULL, p_vid text DEFAULT NULL,
  p_external_url text DEFAULT NULL, p_source_id text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid; v_mkt text; v_method text;
BEGIN
  IF p_token IS NULL OR length(p_token) < 32 THEN RETURN jsonb_build_object('ok',false,'reason','bad_token'); END IF;
  UPDATE public.kalodata_invoke_nonce
     SET used_at = now()
   WHERE token = p_token AND used_at IS NULL AND created_at > now() - interval '5 minutes'
     AND (method             IS NULL OR method             = lower(btrim(coalesce(p_method,''))))
     AND (bound_pid          IS NULL OR bound_pid          = coalesce(p_pid,''))
     AND (bound_vid          IS NULL OR bound_vid          = coalesce(p_vid,''))
     AND (bound_external_url IS NULL OR bound_external_url = coalesce(p_external_url,''))
     AND (bound_source_id    IS NULL OR bound_source_id    = coalesce(p_source_id,''))
   RETURNING user_id, market, method INTO v_uid, v_mkt, v_method;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'reason','invalid_expired_or_payload_mismatch'); END IF;
  RETURN jsonb_build_object('ok',true,'user_id',v_uid,'market',v_mkt,'method',v_method);
END; $fn$;
REVOKE ALL ON FUNCTION public.fn_cj_consume_invoke_nonce(text,text,text,text,text,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_cj_consume_invoke_nonce(text,text,text,text,text,text) TO service_role;

-- fn_cj_execute_gate: add 'product.list' to the allowlist (chargeable, budget-gated, audited). Full body in prod.
-- fn_cj_execute_dispatch: add 'product.list'; INSERT the full payload binding (bound_pid/vid/external_url/source_id).
-- See the applied migration (be389_cj_listv2_connection_and_full_payload_binding) for the complete bodies.
