-- mig_416 — BE389 security hardening of the CJ server-authorized dispatch (part 3).
-- APPLIED to production 2026-12-08 via Supabase apply_migration (name: be389_cj_dispatch_security_hardening).
--
-- Closes the independent-caller-authorization defect found reviewing mig_415: Supabase default privileges
-- GRANT EXECUTE on new functions to anon+authenticated, so mig_415's `REVOKE ... FROM PUBLIC` did NOT remove
-- them. A subscriber/anon could therefore call fn_cj_execute_dispatch passing the founder uid as the subject
-- (founder impersonation driving CJ calls). A founder-only *subject* is not independent caller authorization.
--
-- Fixes: (1) REVOKE EXECUTE from anon+authenticated on both functions (only service_role + owner remain);
-- (2) bind the single-use nonce to the authorized method (subject+market already bound); (3) reject an
-- end-user caller whose JWT subject != the declared subject. Verified: ACL now postgres+service_role only;
-- nonce mismatch rejected, match accepted + consumed (single-use); gate selftest 6/6; switch OFF.

-- (1) Independent caller authorization.
REVOKE EXECUTE ON FUNCTION public.fn_cj_execute_dispatch(text,uuid,text,text,text,text,text,jsonb) FROM anon, authenticated;

-- (2) Nonce method-binding.
ALTER TABLE public.kalodata_invoke_nonce ADD COLUMN IF NOT EXISTS method text;

DROP FUNCTION IF EXISTS public.fn_cj_consume_invoke_nonce(text);
CREATE OR REPLACE FUNCTION public.fn_cj_consume_invoke_nonce(p_token text, p_method text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_uid uuid; v_mkt text; v_method text;
BEGIN
  IF p_token IS NULL OR length(p_token) < 32 THEN RETURN jsonb_build_object('ok',false,'reason','bad_token'); END IF;
  UPDATE public.kalodata_invoke_nonce
     SET used_at = now()
   WHERE token = p_token AND used_at IS NULL AND created_at > now() - interval '5 minutes'
     AND (method IS NULL OR method = lower(btrim(coalesce(p_method,''))))
   RETURNING user_id, market, method INTO v_uid, v_mkt, v_method;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'reason','invalid_expired_or_method_mismatch'); END IF;
  RETURN jsonb_build_object('ok',true,'user_id',v_uid,'market',v_mkt,'method',v_method);
END; $fn$;
REVOKE ALL ON FUNCTION public.fn_cj_consume_invoke_nonce(text,text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_cj_consume_invoke_nonce(text,text) TO service_role;

-- (3) Dispatch v2: store method on the nonce + end-user subject-mismatch guard. Founder-only subject preserved.
CREATE OR REPLACE FUNCTION public.fn_cj_execute_dispatch(
  p_method text, p_user_id uuid, p_market text,
  p_pid text DEFAULT NULL, p_vid text DEFAULT NULL,
  p_external_url text DEFAULT NULL, p_source_id text DEFAULT NULL,
  p_extra jsonb DEFAULT '{}'::jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE
  v_base text; v_key text; v_token text; v_req bigint; v_payload jsonb; v_claims text; v_sub text;
  v_m text := lower(btrim(coalesce(p_method,'')));
  v_allowed text[] := ARRAY['setting.get','product.query','stock.query_by_vid','sourcing.create','sourcing.query_list'];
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
  SELECT url, secret INTO v_base, v_key FROM public.server_integration_config WHERE key='edge_gateway';
  IF coalesce(btrim(v_base),'')='' OR coalesce(btrim(v_key),'')='' THEN
    RAISE EXCEPTION 'edge_gateway_unconfigured' USING ERRCODE='22023';
  END IF;
  v_token := replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
  INSERT INTO public.kalodata_invoke_nonce(token, user_id, market, method)
    VALUES (v_token, p_user_id, upper(btrim(coalesce(p_market,''))), v_m);
  v_payload := jsonb_strip_nulls(coalesce(p_extra,'{}'::jsonb) || jsonb_build_object(
      'method', v_m, 'market', upper(btrim(coalesce(p_market,''))),
      'pid', p_pid, 'vid', p_vid, 'external_url', p_external_url, 'source_id', p_source_id));
  SELECT net.http_post(
      url := rtrim(v_base,'/')||'/functions/v1/cj-execute',
      body := v_payload,
      headers := jsonb_build_object('Content-Type','application/json','apikey',v_key,'Authorization','Bearer '||v_key,'x-pulse-nonce',v_token),
      timeout_milliseconds := 60000) INTO v_req;
  RETURN jsonb_build_object('ok',true,'net_request_id',v_req,'method',v_m,'market',upper(btrim(coalesce(p_market,''))),'contract','pulse_cj_execute_dispatch_v2');
END; $fn$;
REVOKE ALL ON FUNCTION public.fn_cj_execute_dispatch(text,uuid,text,text,text,text,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_cj_execute_dispatch(text,uuid,text,text,text,text,text,jsonb) TO service_role;
