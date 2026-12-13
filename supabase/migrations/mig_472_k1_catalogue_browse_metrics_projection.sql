-- mig_472 (Assignment K1): additive catalogue-browse provider-estimate metrics projection.
-- fn_catalogue_browse v4 = v3 + per-item `metrics` object sourced from the PUBLISHED product's
-- commerce_products.extended.kalodata_metrics (PROVIDER_ESTIMATE / PLATFORM_REPORTED, already
-- labelled; NO raw provider payload, NO private storage path). Backward-compatible: decoders that
-- ignore unknown fields are unaffected. Display governed by display_derived_cleared (unchanged WHERE).
CREATE OR REPLACE FUNCTION public.fn_catalogue_browse(p_market text, p_filter text DEFAULT 'ALL'::text, p_search text DEFAULT NULL::text, p_page integer DEFAULT 1, p_pagesize integer DEFAULT 24)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_active boolean; v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_items jsonb; v_total int; v_ps int := greatest(1, least(coalesce(p_pagesize,24),100)); v_pg int := greatest(1, coalesce(p_page,1));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated','items','[]'::jsonb); END IF;
  SELECT public.fn_entitlement_active(status, current_period_end) INTO v_active FROM public.account_entitlement WHERE auth_user_id=v_uid;
  IF coalesce(v_active,false) IS NOT TRUE THEN
    RETURN jsonb_build_object('status','not_entitled','items','[]'::jsonb,'note','an active subscription is required to browse the platform catalogue'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.ecommerce_market_universe WHERE country_code=v_mkt AND coalesce(ecommerce_eligible,false)=true) THEN
    RETURN jsonb_build_object('status','unsupported_market','market',v_mkt,'items','[]'::jsonb,'total',0); END IF;
  SELECT count(*) INTO v_total FROM public.platform_catalogue c
    JOIN public.catalogue_source_rights r ON r.source_provider=c.source_provider
    WHERE c.market=v_mkt AND c.withdrawn_at IS NULL AND coalesce(r.display_derived_cleared,false)=true
      AND (p_search IS NULL OR c.title ILIKE '%'||p_search||'%');
  SELECT coalesce(jsonb_agg(row ORDER BY (row->>'opportunity_score') DESC NULLS LAST, row->>'title'),'[]'::jsonb) INTO v_items FROM (
    SELECT jsonb_build_object('catalogue_id',c.id,'market',c.market,'currency',c.currency,'title',c.title,'category',c.category,
      'opportunity_band',c.opportunity_band,'decision',c.decision,'opportunity_score',c.opportunity_score,
      'evidence_confidence',c.evidence_confidence,'coverage',c.coverage,
      'image_state', CASE WHEN coalesce(r.display_cache_images_cleared,false) THEN c.image_state ELSE 'PENDING_AUTHORIZED_MEDIA' END,
      'image_available', CASE WHEN coalesce(r.display_cache_images_cleared,false)
                               AND c.image_state IN ('AUTHORIZED','AUTHORIZED_RESEARCH_REFERENCE')
                               AND c.image_ref IS NOT NULL THEN true ELSE false END,
      'image_authority', CASE WHEN c.image_state='AUTHORIZED_RESEARCH_REFERENCE' THEN 'REFERENCE_ONLY'
                              WHEN c.image_state='AUTHORIZED' THEN 'PUBLISHABLE' ELSE 'NONE' END,
      'image_ref',   CASE WHEN coalesce(r.display_cache_images_cleared,false) AND c.image_state='AUTHORIZED' THEN c.image_ref ELSE NULL END,
      'attribution', c.source_provider,
      -- K1: provider-estimate research metrics (already labelled; UNKNOWN=null; null when absent). Research-reference only.
      'metrics', cp.extended->'kalodata_metrics',
      'freshness_as_of',c.freshness_as_of,'is_stale',c.is_stale,'source_provider',c.source_provider) AS row
    FROM public.platform_catalogue c
    JOIN public.catalogue_source_rights r ON r.source_provider=c.source_provider
    LEFT JOIN public.commerce_products cp ON cp.id = c.source_product_id
    WHERE c.market=v_mkt AND c.withdrawn_at IS NULL AND coalesce(r.display_derived_cleared,false)=true
      AND (p_search IS NULL OR c.title ILIKE '%'||p_search||'%')
    ORDER BY c.opportunity_score DESC NULLS LAST, c.title
    LIMIT v_ps OFFSET (v_pg-1)*v_ps) z;
  RETURN jsonb_build_object('status','ok','market',v_mkt,'total',v_total,'page',v_pg,'pagesize',v_ps,'items',v_items,
    'contract','platform_catalogue_browse_v4',
    'note','platform-owned shared catalogue; research-reference images delivered only via short-lived signed URL (catalogue reader), never the raw private path; per-item metrics are PROVIDER_ESTIMATE research references (not verified transactions), no raw payload; current source rights re-checked at read time; browsing consumes no research allowance');
END; $function$;
