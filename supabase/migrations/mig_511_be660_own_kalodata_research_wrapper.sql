-- BE660 §2: expose the governed Kalodata product-detail research pathway to the subscriber workflow via an
-- ownership-checked, fail-closed fn_own_* wrapper (consistent with fn_own_market_comparison / fn_own_request_product_market_research).
-- WHY: the subscriber research action (fn_own_request_product_market_research -> fn_research_request_core -> fn_research_dispatch)
--      routes DataForSEO/Meta/TikTok/CJ/eBay and NOT Kalodata (by design). The governed Kalodata RPC
--      (fn_kalodata_run_product_detail) is authenticated-executable but lacked a subscriber wrapper that
--      (a) verifies product ownership, (b) resolves the native id from the OWNED product's OWN-market stored identity
--      (so the FE cannot inject an arbitrary native id and cannot research a market the product has no verified listing in),
--      (c) reuses the governed reserve->authorize->fire path (metering, provider_call_budget gate, rights, persistence, settle).
-- SAFETY: fail-closed. No spend is possible unless the founder opens a provider_call_budget + grants discovery credits
--         (the governed authorization flow). Own-market-only prevents cross-market native-id assumption.
CREATE OR REPLACE FUNCTION public.fn_own_request_kalodata_research(
  p_product_id uuid, p_market text, p_anon_key text, p_dry_run boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_ext jsonb; v_native text; v_pmkt text; v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_idem text;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated','contract','pulse_own_kalodata_research_v1'); END IF;
  IF v_mkt = '' THEN RETURN jsonb_build_object('status','error','reason','MISSING_MARKET','contract','pulse_own_kalodata_research_v1'); END IF;

  SELECT cp.extended INTO v_ext FROM public.commerce_products cp WHERE cp.id=p_product_id AND cp.user_id=v_uid;
  IF v_ext IS NULL THEN RETURN jsonb_build_object('status','error','reason','NOT_OWNED',
     'note','research runs only against a product in your own My research workspace','contract','pulse_own_kalodata_research_v1'); END IF;

  v_native := nullif(btrim(coalesce(v_ext->>'kalodata_product_id','')),'');
  v_pmkt := upper(btrim(coalesce(v_ext->'kalodata_metrics'->>'market', v_ext->>'market','')));
  IF v_native IS NULL THEN RETURN jsonb_build_object('status','denied','reason','NO_NATIVE_IDENTITY',
     'note','this product has no stored Kalodata native listing identity to research','contract','pulse_own_kalodata_research_v1'); END IF;

  IF v_pmkt <> v_mkt THEN RETURN jsonb_build_object('status','denied','reason','NATIVE_IDENTITY_MARKET_MISMATCH',
     'product_market', v_pmkt, 'requested_market', v_mkt,
     'note','this adopted product holds a verified listing only for its own market; research the same product in another country requires that market''s own listing identity (adopt that market''s listing or resolve a verified cross-market identity)','contract','pulse_own_kalodata_research_v1'); END IF;

  v_idem := 'ownkalo-'||p_product_id::text||'-'||v_mkt;

  RETURN public.fn_kalodata_run_product_detail(v_mkt, p_product_id, v_native, v_idem, p_anon_key, coalesce(p_dry_run,false))
         || jsonb_build_object('wrapper','fn_own_request_kalodata_research','resolved_native_id', v_native, 'market', v_mkt);
END; $function$;

REVOKE ALL ON FUNCTION public.fn_own_request_kalodata_research(uuid, text, text, boolean) FROM public;
GRANT EXECUTE ON FUNCTION public.fn_own_request_kalodata_research(uuid, text, text, boolean) TO authenticated;
