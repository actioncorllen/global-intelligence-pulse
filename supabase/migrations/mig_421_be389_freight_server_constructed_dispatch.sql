-- STRATELOQ — BE389. Freight dispatch hardening: server-constructed, evidence-derived, fail-closed.
--
-- Replaces the prior unrestricted caller-supplied freight body with a request the DISPATCHER
-- constructs and validates server-side, for the official CJ contract (Section 1.1):
--   POST /api2.0/v1/logistic/freightCalculate
--   { "startCountryCode": <origin>, "endCountryCode": <market>, "products":[{"quantity":N,"vid":"..."}] }
--   (official point cost: 10 points / request — developers.cjdropshipping.com points reference)
--
-- Construction rules (smallest correct change; no duplicate engine — this is the SAME dispatcher):
--   * endCountryCode  = the authorized research market (p_market), validated as a 2-letter country.
--   * startCountryCode (ORIGIN) is DERIVED FROM VERIFIED SUPPLIER WAREHOUSE EVIDENCE, never assumed:
--       - the bound supplier product's stored commerce_supplier_products.shipping_country_codes
--         (genuine CJ listV2 field, e.g. ["CN_US","US"]) is the authority.
--       - if a DOMESTIC line for the destination exists (code == <market>, e.g. "US") -> origin = <market>.
--       - else if a verified cross-border line exists ("CN_<market>", e.g. "CN_US")   -> origin = "CN".
--       - else FAIL CLOSED: no verified shipping line to this destination (no China assumption).
--   * products = exactly one line bound to the NONCE-bound vid + a validated positive integer quantity.
--   * the bound vid MUST belong to that supplier product's stored variant_catalog (else fail closed).
-- Any caller-supplied geography / products / nested keys in p_extra are DISCARDED (cross-country
-- substitution + nested payload manipulation fail closed). Only quantity is read from p_extra.
-- Everything else in the dispatcher (JWT subject guard, founder-only, method allowlist, single-use
-- nonce mint + full-payload binding, edge gateway post) is preserved exactly.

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
  -- freight-only working vars
  v_end text; v_start text; v_qty_txt text; v_qty int; v_sup_pid text; v_ship jsonb;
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

  -- BE389: freight requests are SERVER-CONSTRUCTED from verified stored evidence (fail-closed).
  IF v_m = 'freight.calculate' THEN
    v_end := upper(btrim(coalesce(p_market,'')));
    IF v_end !~ '^[A-Z]{2}$' THEN
      RAISE EXCEPTION 'cj_freight_bad_destination_market' USING ERRCODE='22023';
    END IF;
    IF coalesce(btrim(p_vid),'') = '' THEN
      RAISE EXCEPTION 'cj_freight_vid_required' USING ERRCODE='22023';
    END IF;
    -- quantity: positive integer only (default 1), bounded to a sane research quantity
    v_qty_txt := btrim(coalesce(p_extra->>'quantity','1'));
    IF v_qty_txt !~ '^[0-9]+$' THEN
      RAISE EXCEPTION 'cj_freight_bad_quantity' USING ERRCODE='22023';
    END IF;
    v_qty := v_qty_txt::int;
    IF v_qty < 1 OR v_qty > 1000 THEN
      RAISE EXCEPTION 'cj_freight_bad_quantity_range' USING ERRCODE='22023';
    END IF;
    -- locate the verified CJ supplier product that OWNS this vid (variant_catalog membership)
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
    -- derive origin from the stored verified shipping lines (no China assumption)
    IF v_ship ? v_end THEN
      v_start := v_end;                 -- verified domestic warehouse line (e.g. "US")
    ELSIF v_ship ? ('CN_'||v_end) THEN
      v_start := 'CN';                  -- verified cross-border line (e.g. "CN_US")
    ELSE
      RAISE EXCEPTION 'cj_freight_no_verified_shipping_line_to_destination' USING ERRCODE='22023';
    END IF;
    -- discard any caller geography/products/nested keys; keep ONLY the server-constructed request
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
  v_token := replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
  INSERT INTO public.kalodata_invoke_nonce(token, user_id, market, method, bound_pid, bound_vid, bound_external_url, bound_source_id)
    VALUES (v_token, p_user_id, upper(btrim(coalesce(p_market,''))), v_m, p_pid, p_vid, p_external_url, p_source_id);
  v_payload := jsonb_strip_nulls(coalesce(p_extra,'{}'::jsonb) || jsonb_build_object(
      'method', v_m, 'market', upper(btrim(coalesce(p_market,''))),
      'pid', p_pid, 'vid', p_vid, 'external_url', p_external_url, 'source_id', p_source_id));
  SELECT net.http_post(
      url := rtrim(v_base,'/')||'/functions/v1/cj-execute',
      body := v_payload,
      headers := jsonb_build_object('Content-Type','application/json','apikey',v_key,'Authorization','Bearer '||v_key,'x-pulse-nonce',v_token),
      timeout_milliseconds := 60000) INTO v_req;
  RETURN jsonb_build_object('ok',true,'net_request_id',v_req,'method',v_m,'market',upper(btrim(coalesce(p_market,''))),'contract','pulse_cj_execute_dispatch_v4_freight_server_constructed');
END; $function$;
