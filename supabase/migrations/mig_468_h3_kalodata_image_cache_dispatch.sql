-- mig_468 (Assignment H3): founder-only dispatcher for the Kalodata research-image cache worker.
-- Selects eligible AUTHORIZED Product Rank main images (KALODATA + PROVIDER_DISCOVERY_REFERENCE
-- + is_primary + storage_ref NULL + allowlisted CDN host), mints a one-time IMAGE_CACHE nonce
-- (reusing kalodata_invoke_nonce), and invokes the kalodata-image-cache edge via the existing
-- fn_net_post_guarded (pg_net) path. Fail-closed on founder + caching-rights. No Kalodata credit
-- (images are already-stored DIRECT_URLs); no hosted-image purchase.
-- v2 (chunked): selects ONE distinct eligible set (cap 300) then partitions it into
-- 25-asset batches, minting a one-time IMAGE_CACHE nonce per batch and firing one
-- guarded pg_net POST per batch. Partitioning a single selected set avoids overlap.
CREATE OR REPLACE FUNCTION public.fn_kalodata_image_cache_dispatch(
  p_anon_key text, p_limit integer DEFAULT 25, p_dry_run boolean DEFAULT false)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_founder uuid; v_cleared boolean; v_ids uuid[]; v_chunk uuid[]; v_token text; v_req bigint;
  v_url text := 'https://nxaunmyihhjixxxljcqt.supabase.co/functions/v1/kalodata-image-cache';
  v_reqs jsonb := '[]'::jsonb; i int; v_n int;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('ok',false,'reason','FORBIDDEN_NOT_FOUNDER'); END IF;
  IF coalesce(btrim(p_anon_key),'')='' THEN RETURN jsonb_build_object('ok',false,'reason','missing_anon_key'); END IF;
  SELECT auth_user_id INTO v_founder FROM public.founder_principals WHERE active ORDER BY created_at NULLS FIRST LIMIT 1;
  IF v_founder IS NULL THEN RETURN jsonb_build_object('ok',false,'reason','no_founder_principal'); END IF;
  SELECT display_cache_images_cleared INTO v_cleared FROM public.catalogue_source_rights WHERE source_provider='KALODATA';
  IF coalesce(v_cleared,false) IS NOT TRUE THEN RETURN jsonb_build_object('ok',false,'reason','CACHE_RIGHTS_NOT_CLEARED'); END IF;

  SELECT array_agg(id) INTO v_ids FROM (
    SELECT a.id FROM public.product_image_assets a
    JOIN public.commerce_products cp ON cp.id=a.product_id AND cp.user_id=a.tenant_id
    WHERE a.source_provider='KALODATA' AND a.rights_state='PROVIDER_DISCOVERY_REFERENCE' AND a.is_primary=true
      AND a.tenant_id=v_founder AND coalesce(a.storage_ref,'')=''
      AND a.source_url ~ '(tiktokcdn-eu|tiktokcdn-us|tiktokcdn|ibyteimg|byteimg)\.com'
    ORDER BY a.created_at ASC
    LIMIT greatest(1, least(coalesce(p_limit,25), 300))
  ) s;
  IF v_ids IS NULL OR array_length(v_ids,1) IS NULL THEN
    RETURN jsonb_build_object('ok',true,'reason','NO_ELIGIBLE_ASSETS'); END IF;

  v_n := array_length(v_ids,1);
  i := 1;
  WHILE i <= v_n LOOP
    v_chunk := v_ids[i:least(i+24, v_n)];
    v_token := replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
    INSERT INTO public.kalodata_invoke_nonce(token,user_id,market,method) VALUES (v_token, v_founder, 'NA', 'IMAGE_CACHE');
    SELECT public.fn_net_post_guarded(v_url,
      jsonb_build_object('asset_ids', to_jsonb(v_chunk), 'nonce', v_token, 'dry_run', coalesce(p_dry_run,false)),
      jsonb_build_object('Content-Type','application/json','apikey',p_anon_key,'Authorization','Bearer '||p_anon_key,'x-pulse-nonce',v_token),
      60000) INTO v_req;
    v_reqs := v_reqs || jsonb_build_array(jsonb_build_object('request_id',v_req,'chunk_size',array_length(v_chunk,1)));
    i := i + 25;
  END LOOP;

  RETURN jsonb_build_object('ok',true,'dispatched_assets',v_n,'batches',jsonb_array_length(v_reqs),'requests',v_reqs,
    'dry_run',coalesce(p_dry_run,false),'contract','pulse_kalodata_image_cache_dispatch_v2_chunked');
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_kalodata_image_cache_dispatch(text,integer,boolean) FROM PUBLIC, anon, authenticated;
