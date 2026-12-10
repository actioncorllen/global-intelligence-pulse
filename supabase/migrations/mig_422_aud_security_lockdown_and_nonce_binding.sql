-- STRATELOQ — AUDIT CORRECTION PACKAGE 1: SECURITY LOCKDOWN (AUD-01/02/03 + nonce payload binding).
-- Read-only audit (Addendum 202) confirmed: edge/internal SECURITY DEFINER functions carry blanket
-- anon/authenticated EXECUTE grants, and the single-use nonce binds pid/vid/url/method but NOT market,
-- search keywords, pagination, or the server-constructed freight geography/quantity. This migration applies
-- the smallest safe correction. Caller analysis (pre-change): every legitimate caller is either the
-- service_role edge (cj-execute, kalodata-discovery) or a SECURITY DEFINER function owned by postgres
-- (fn_cj_execute_gate_selftest, fn_research_dispatch, the nonce mint/consume fns) — none rely on the
-- anon/authenticated grant, so revoking it breaks no legitimate workflow.

-- =========================================================================================
-- PART 1 — AUD-01/02: restrict edge/internal SECURITY DEFINER functions to service_role + owner only.
--   fn_cj_execute_gate                     : called ONLY by the cj-execute edge (service_role) + its selftest (definer).
--   fn_dispatch_provider_authorize         : called ONLY by fn_research_dispatch (SECURITY DEFINER, definer=postgres).
--   fn_discovery_refresh_complete_from_edge: called ONLY by the kalodata-discovery edge (service_role).
-- These mutate budget/settlement state and trust caller-supplied identity; they must not be reachable by
-- anon/authenticated directly (the edge authenticates the subject first via nonce/JWT and passes it).
-- =========================================================================================
REVOKE EXECUTE ON FUNCTION public.fn_cj_execute_gate(text, uuid, text, text, text) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.fn_dispatch_provider_authorize(text, uuid, text) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.fn_discovery_refresh_complete_from_edge(uuid, uuid[], integer, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_cj_execute_gate(text, uuid, text, text, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_dispatch_provider_authorize(text, uuid, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_discovery_refresh_complete_from_edge(uuid, uuid[], integer, text) TO service_role;

-- =========================================================================================
-- PART 2 — AUD-03: nonce table is written/read ONLY by SECURITY DEFINER fns (definer=postgres, owner) and
-- by service_role (BYPASSRLS). anon/authenticated never touch it directly. RLS already denies them (enabled,
-- no policy); remove the latent blanket DML grant so protection no longer hinges solely on RLS.
-- =========================================================================================
REVOKE INSERT, SELECT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER ON TABLE public.kalodata_invoke_nonce FROM anon, authenticated;

-- =========================================================================================
-- PART 3 — complete nonce payload binding (CJ path only; backward-compatible with the Kalodata broker path,
-- whose minters do not set these columns and whose consume (fn_kalodata_consume_invoke_nonce) ignores them).
-- New columns are nullable → "unconstrained when NULL" (the proven bound_pid pattern).
-- =========================================================================================
ALTER TABLE public.kalodata_invoke_nonce
  ADD COLUMN IF NOT EXISTS bound_keyword       text,
  ADD COLUMN IF NOT EXISTS bound_page          text,
  ADD COLUMN IF NOT EXISTS bound_size          text,
  ADD COLUMN IF NOT EXISTS bound_start_country text,
  ADD COLUMN IF NOT EXISTS bound_end_country   text,
  ADD COLUMN IF NOT EXISTS bound_quantity      text;

-- Dispatcher (mig_421 body preserved verbatim) + store the full server-constructed request binding at mint.
CREATE OR REPLACE FUNCTION public.fn_cj_execute_dispatch(
  p_method text, p_user_id uuid, p_market text,
  p_pid text DEFAULT NULL::text, p_vid text DEFAULT NULL::text,
  p_external_url text DEFAULT NULL::text, p_source_id text DEFAULT NULL::text,
  p_extra jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_base text; v_key text; v_token text; v_req bigint; v_payload jsonb; v_claims text; v_sub text;
  v_m text := lower(btrim(coalesce(p_method,'')));
  v_allowed text[] := ARRAY['setting.get','product.query','stock.query_by_vid','sourcing.create','sourcing.query_list','product.list','freight.calculate'];
  v_end text; v_start text; v_qty_txt text; v_qty int; v_sup_pid text; v_ship jsonb;
  v_b_keyword text; v_b_page text; v_b_size text; v_b_start text; v_b_end text; v_b_qty text;
BEGIN
  v_claims := current_setting('request.jwt.claims', true);
  IF v_claims IS NOT NULL AND btrim(v_claims) <> '' THEN
    v_sub := (v_claims::jsonb)->>'sub';
    IF v_sub IS NOT NULL AND v_sub <> p_user_id::text THEN
      RAISE EXCEPTION 'cj_dispatch_caller_subject_mismatch' USING ERRCODE='42501';
    END IF;
  END IF;
  IF p_user_id IS NULL OR NOT public.fn_is_founder_uid(p_user_id) THEN
    RAISE EXCEPTION 'cj_dispatch_founder_only' USING ERRCODE='42501';
  END IF;
  IF v_m <> ALL(v_allowed) THEN
    RAISE EXCEPTION 'cj_dispatch_method_not_allowed' USING ERRCODE='22023';
  END IF;

  IF v_m = 'freight.calculate' THEN
    v_end := upper(btrim(coalesce(p_market,'')));
    IF v_end !~ '^[A-Z]{2}$' THEN
      RAISE EXCEPTION 'cj_freight_bad_destination_market' USING ERRCODE='22023';
    END IF;
    IF coalesce(btrim(p_vid),'') = '' THEN
      RAISE EXCEPTION 'cj_freight_vid_required' USING ERRCODE='22023';
    END IF;
    v_qty_txt := btrim(coalesce(p_extra->>'quantity','1'));
    IF v_qty_txt !~ '^[0-9]+$' THEN
      RAISE EXCEPTION 'cj_freight_bad_quantity' USING ERRCODE='22023';
    END IF;
    v_qty := v_qty_txt::int;
    IF v_qty < 1 OR v_qty > 1000 THEN
      RAISE EXCEPTION 'cj_freight_bad_quantity_range' USING ERRCODE='22023';
    END IF;
    SELECT csp.source_product_id, coalesce(csp.shipping_country_codes,'[]'::jsonb)
      INTO v_sup_pid, v_ship
      FROM public.commerce_supplier_products csp
     WHERE csp.source = 'cjdropshipping'
       AND ( (p_source_id IS NOT NULL AND btrim(p_source_id) <> '' AND csp.source_product_id = p_source_id)
             OR (p_pid IS NOT NULL AND btrim(p_pid) <> '' AND csp.source_product_id = p_pid) )
       AND EXISTS (
         SELECT 1 FROM jsonb_array_elements(coalesce(csp.supplier_enrichment->'variant_catalog','[]'::jsonb)) ve
          WHERE ve->>'vid' = p_vid )
     ORDER BY csp.last_seen_at DESC NULLS LAST
     LIMIT 1;
    IF v_sup_pid IS NULL THEN
      RAISE EXCEPTION 'cj_freight_no_verified_supplier_product_for_vid' USING ERRCODE='22023';
    END IF;
    IF v_ship ? v_end THEN
      v_start := v_end;
    ELSIF v_ship ? ('CN_'||v_end) THEN
      v_start := 'CN';
    ELSE
      RAISE EXCEPTION 'cj_freight_no_verified_shipping_line_to_destination' USING ERRCODE='22023';
    END IF;
    p_extra := jsonb_build_object(
      'startCountryCode', v_start,
      'endCountryCode',   v_end,
      'products',         jsonb_build_array(jsonb_build_object('quantity', v_qty, 'vid', p_vid)),
      'freight_origin_basis', 'stored_shipping_country_codes',
      'freight_bound_source_product_id', v_sup_pid );
  END IF;

  SELECT url, secret INTO v_base, v_key FROM public.server_integration_config WHERE key='edge_gateway';
  IF coalesce(btrim(v_base),'')='' OR coalesce(btrim(v_key),'')='' THEN
    RAISE EXCEPTION 'edge_gateway_unconfigured' USING ERRCODE='22023';
  END IF;

  -- AUD nonce binding: capture the full server-constructed request so the edge consume enforces it.
  v_b_keyword := coalesce(p_extra->>'keyWord', p_extra->>'productNameEn');
  v_b_page    := coalesce(p_extra->>'page',    p_extra->>'pageNum');
  v_b_size    := coalesce(p_extra->>'size',    p_extra->>'pageSize');
  v_b_start   := p_extra->>'startCountryCode';
  v_b_end     := p_extra->>'endCountryCode';
  v_b_qty     := CASE WHEN v_m='freight.calculate' THEN (p_extra->'products'->0->>'quantity')
                      ELSE p_extra->>'quantity' END;

  v_token := replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
  INSERT INTO public.kalodata_invoke_nonce(
      token, user_id, market, method, bound_pid, bound_vid, bound_external_url, bound_source_id,
      bound_keyword, bound_page, bound_size, bound_start_country, bound_end_country, bound_quantity)
    VALUES (v_token, p_user_id, upper(btrim(coalesce(p_market,''))), v_m, p_pid, p_vid, p_external_url, p_source_id,
      v_b_keyword, v_b_page, v_b_size, v_b_start, v_b_end, v_b_qty);
  v_payload := jsonb_strip_nulls(coalesce(p_extra,'{}'::jsonb) || jsonb_build_object(
      'method', v_m, 'market', upper(btrim(coalesce(p_market,''))),
      'pid', p_pid, 'vid', p_vid, 'external_url', p_external_url, 'source_id', p_source_id));
  SELECT net.http_post(
      url := rtrim(v_base,'/')||'/functions/v1/cj-execute',
      body := v_payload,
      headers := jsonb_build_object('Content-Type','application/json','apikey',v_key,'Authorization','Bearer '||v_key,'x-pulse-nonce',v_token),
      timeout_milliseconds := 60000) INTO v_req;
  RETURN jsonb_build_object('ok',true,'net_request_id',v_req,'method',v_m,'market',upper(btrim(coalesce(p_market,''))),'contract','pulse_cj_execute_dispatch_v5_full_payload_binding');
END; $function$;

-- Consume: validate the full binding. The existing function has 6 args with no DB callers (edge-only);
-- DROP it and recreate with the extra binding params to avoid an ambiguous overload. New params default NULL
-- so the consume stays backward-compatible with any nonce whose bound_* is NULL (Kalodata/general brokers
-- are untouched — they use fn_kalodata_consume_invoke_nonce). Deploy the matching cj-execute edge in the same
-- window; until then a product.list/freight dispatch fails CLOSED (safe) because the new dispatcher binds the
-- extra params. No live CJ traffic exists during the window (switch OFF, founder-only).
DROP FUNCTION IF EXISTS public.fn_cj_consume_invoke_nonce(text, text, text, text, text, text);
CREATE OR REPLACE FUNCTION public.fn_cj_consume_invoke_nonce(
  p_token text, p_method text DEFAULT NULL::text, p_pid text DEFAULT NULL::text, p_vid text DEFAULT NULL::text,
  p_external_url text DEFAULT NULL::text, p_source_id text DEFAULT NULL::text,
  p_market text DEFAULT NULL::text, p_keyword text DEFAULT NULL::text, p_page text DEFAULT NULL::text,
  p_size text DEFAULT NULL::text, p_start_country text DEFAULT NULL::text, p_end_country text DEFAULT NULL::text,
  p_quantity text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
     AND (market             IS NULL OR market             = upper(btrim(coalesce(p_market,''))))
     AND (bound_keyword      IS NULL OR bound_keyword      = coalesce(p_keyword,''))
     AND (bound_page         IS NULL OR bound_page         = coalesce(p_page,''))
     AND (bound_size         IS NULL OR bound_size         = coalesce(p_size,''))
     AND (bound_start_country IS NULL OR bound_start_country = coalesce(p_start_country,''))
     AND (bound_end_country  IS NULL OR bound_end_country  = coalesce(p_end_country,''))
     AND (bound_quantity     IS NULL OR bound_quantity     = coalesce(p_quantity,''))
   RETURNING user_id, market, method INTO v_uid, v_mkt, v_method;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'reason','invalid_expired_or_payload_mismatch'); END IF;
  RETURN jsonb_build_object('ok',true,'user_id',v_uid,'market',v_mkt,'method',v_method);
END; $function$;

-- Recreated function gets default PUBLIC EXECUTE; restore the service_role-only posture (edge calls it as
-- service_role; it is a SECURITY DEFINER single-use-nonce consumer and must not be anon/authenticated-callable).
REVOKE EXECUTE ON FUNCTION public.fn_cj_consume_invoke_nonce(text, text, text, text, text, text, text, text, text, text, text, text, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_cj_consume_invoke_nonce(text, text, text, text, text, text, text, text, text, text, text, text, text) TO service_role;
