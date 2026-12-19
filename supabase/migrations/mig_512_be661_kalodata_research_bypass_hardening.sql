-- mig_512_be661_kalodata_research_bypass_hardening
-- BE661 §3 — Secure the subscriber Kalodata research pathway.
--
-- Problem: the governed Kalodata product-detail path accepts a caller-supplied native
-- listing id (p_kalodata_product_id). Two functions in that path were EXECUTE-granted to
-- `authenticated`/`anon`:
--   * fn_kalodata_run_product_detail(text,uuid,text,text,text,boolean) — the public run entry
--   * fn_kalodata_op_fire(uuid,text,text,jsonb)                         — the generic fire step
-- Either could, in principle, be invoked directly by a subscriber with an ARBITRARY native
-- id, letting them research a listing that is not their own adopted product's own-market
-- listing. The ownership-checked wrapper fn_own_request_kalodata_research (mig_511) resolves
-- the native id from the OWNED product, but it must not leave the lower-level functions open
-- as a bypass.
--
-- Fix (two independent layers, both must hold):
--   (a) A pre-charge identity-binding helper the edge chokepoint consults before any
--       chargeable provider fetch: fn_kalodata_detail_identity_binding(...). It returns
--       ok=true ONLY when the product is owned by the tenant AND the stored native id
--       equals the requested id AND the requested market is the product's own market.
--       The edge (kalodata-product-detail) calls it via service_role rpc and returns
--       409 IDENTITY_BINDING_FAILED with NO provider call on not-ok.
--   (b) Revoke EXECUTE on the two lower-level functions from authenticated/anon. Their only
--       legitimate callers are the four SECURITY DEFINER run_* wrappers (which invoke as
--       owner) and the edge (service_role); neither is affected by the revoke.
--
-- No chargeable calls are made by this migration. Idempotent.

-- (a) Pre-charge identity binding helper (edge/service-role only; see mig_513 for the
--     public/authenticated/anon REVOKE that completes its lockdown).
CREATE OR REPLACE FUNCTION public.fn_kalodata_detail_identity_binding(
  p_tenant uuid, p_product uuid, p_market text, p_kalodata_product_id text)
RETURNS jsonb
LANGUAGE sql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT CASE
    WHEN p_tenant IS NULL OR p_product IS NULL
         OR nullif(btrim(coalesce(p_kalodata_product_id,'')),'') IS NULL
         OR nullif(btrim(coalesce(p_market,'')),'') IS NULL
      THEN jsonb_build_object('ok',false,'reason','MISSING_ARGS','contract','pulse_kalodata_detail_binding_v1')
    WHEN NOT EXISTS (SELECT 1 FROM public.commerce_products cp WHERE cp.id=p_product AND cp.user_id=p_tenant)
      THEN jsonb_build_object('ok',false,'reason','PRODUCT_NOT_OWNED','contract','pulse_kalodata_detail_binding_v1')
    WHEN NOT EXISTS (
      SELECT 1 FROM public.commerce_products cp
      WHERE cp.id=p_product AND cp.user_id=p_tenant
        AND btrim(coalesce(cp.extended->>'kalodata_product_id','')) = btrim(p_kalodata_product_id))
      THEN jsonb_build_object('ok',false,'reason','NATIVE_ID_NOT_BOUND_TO_OWNED_PRODUCT','contract','pulse_kalodata_detail_binding_v1')
    WHEN NOT EXISTS (
      SELECT 1 FROM public.commerce_products cp
      WHERE cp.id=p_product AND cp.user_id=p_tenant
        AND upper(btrim(coalesce(cp.extended->'kalodata_metrics'->>'market', cp.extended->>'market','')))
            = upper(btrim(coalesce(p_market,''))))
      THEN jsonb_build_object('ok',false,'reason','MARKET_NOT_PRODUCTS_OWN_MARKET','contract','pulse_kalodata_detail_binding_v1')
    ELSE jsonb_build_object('ok',true,'contract','pulse_kalodata_detail_binding_v1')
  END;
$function$;

-- (b) Revoke the arbitrary-native-id bypass surface from front-end roles. The four
--     SECURITY DEFINER run_* wrappers and the service_role edge are unaffected.
REVOKE EXECUTE ON FUNCTION public.fn_kalodata_run_product_detail(text,uuid,text,text,text,boolean) FROM authenticated, anon;
REVOKE EXECUTE ON FUNCTION public.fn_kalodata_op_fire(uuid,text,text,jsonb) FROM authenticated, anon;
