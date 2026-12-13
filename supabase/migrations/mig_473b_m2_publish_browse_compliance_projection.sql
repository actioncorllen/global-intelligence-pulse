-- mig_473b: wire the compliance restriction into publish (persist) + browse v5 (live-resolve, reassesses).
CREATE OR REPLACE FUNCTION public.fn_catalogue_publish(p_source_product_id uuid, p_market text, p_published_by text DEFAULT 'platform'::text)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
declare
  v_mkt text := upper(btrim(coalesce(p_market,''))); v_prod public.commerce_products%rowtype;
  v_src text; v_ccy text; v_disp_cleared boolean; v_img_cleared boolean; v_img_rights jsonb; v_image text; v_img_state text;
  v_band text; v_decision text; v_score numeric; v_conf text; v_cov numeric; v_brand jsonb; v_compliance jsonb;
begin
  if not exists (select 1 from public.ecommerce_market_universe where country_code=v_mkt and coalesce(ecommerce_eligible,false)=true)
    then return jsonb_build_object('status','UNSUPPORTED_MARKET','market',v_mkt); end if;
  select * into v_prod from public.commerce_products where id=p_source_product_id;
  if not found then return jsonb_build_object('status','PRODUCT_NOT_FOUND'); end if;
  v_brand := public.fn_is_branded_or_ip_sensitive(coalesce(v_prod.title,''));
  if coalesce((v_brand->>'flagged')::boolean, false) then
    return jsonb_build_object('status','BRANDED_OR_IP_BLOCKED','product_id',p_source_product_id,
      'brand_name', v_brand->>'brand_name', 'brand_evidence', v_brand->'brand_evidence',
      'note','branded/IP-sensitive products are founder-only and excluded from the shared subscriber catalogue (fail-closed; generic-only commercial model)',
      'contract','platform_catalogue_publish_v5');
  end if;
  v_src := public.fn_supplier_provider_canon(coalesce(v_prod.extended->>'provider_product_native', v_prod.extended->>'source_store', 'UNKNOWN'));
  select display_derived_cleared, display_cache_images_cleared into v_disp_cleared, v_img_cleared
    from public.catalogue_source_rights where source_provider=v_src;
  if coalesce(v_disp_cleared,false) is not true then
    return jsonb_build_object('status','RIGHTS_NOT_CLEARED','source_provider',v_src,'dimension','display_derived',
      'note','permission to display derived product intelligence to subscribers is not cleared for this source; fail-closed'); end if;
  v_ccy := coalesce(v_prod.price_currency, (select default_currency from public.ecommerce_market_universe where country_code=v_mkt));
  select opportunity_band, decision, product_opportunity_score, overall_evidence_confidence, coverage
    into v_band, v_decision, v_score, v_conf, v_cov
    from public.product_opportunity_decisions
    where product_id=p_source_product_id and country_code=v_mkt and coalesce(is_fixture,false)=false
    order by created_at desc limit 1;
  v_img_rights := public.fn_product_commercial_rights(p_source_product_id);
  if coalesce(v_img_cleared,false) is true and coalesce((v_img_rights->>'publishable_present')::boolean,false) then
    select storage_ref into v_image from public.product_image_assets
      where product_id=p_source_product_id and coalesce(is_fixture,false)=false and storage_ref is not null
      order by is_primary desc, created_at desc limit 1;
    v_img_state := case when v_image is not null then 'AUTHORIZED' else 'PENDING_AUTHORIZED_MEDIA' end;
  elsif coalesce(v_img_cleared,false) is true and coalesce((v_img_rights->>'research_only_count')::int,0) > 0 then
    select storage_ref into v_image from public.product_image_assets
      where product_id=p_source_product_id and coalesce(is_fixture,false)=false and storage_ref is not null
        and coalesce(cache_state,'')='CACHED'
        and public.fn_asset_rights_class(rights_state, source_provider, coalesce(provenance,'{}'::jsonb))
            in ('RESEARCH_REFERENCE_ONLY','AUTHORIZED_FOR_AI_REFERENCE')
      order by is_primary desc, created_at desc limit 1;
    v_img_state := case when v_image is not null then 'AUTHORIZED_RESEARCH_REFERENCE' else 'PENDING_AUTHORIZED_MEDIA' end;
  else v_image := null; v_img_state := 'PENDING_AUTHORIZED_MEDIA'; end if;
  v_compliance := public.fn_product_compliance_resolve(p_source_product_id);
  insert into public.platform_catalogue
    (source_product_id, source_provider, market, currency, title, category, opportunity_band, decision, opportunity_score, evidence_confidence, coverage, freshness_as_of, is_stale, image_ref, image_state, provenance, rights_basis, compliance_restriction, published_by, published_at, updated_at, withdrawn_at)
  values
    (p_source_product_id, v_src, v_mkt, v_ccy, v_prod.title, coalesce(v_prod.extended->>'fastmoss_category', v_prod.category),
     v_band, v_decision, v_score, v_conf, v_cov, v_prod.last_observed_at,
     (v_prod.last_observed_at is not null and v_prod.last_observed_at < now()-interval '336 hours'),
     v_image, v_img_state,
     jsonb_build_object('source_provider',v_src,'market',v_mkt,'first_observed_at',v_prod.first_observed_at,'rights_basis','display_derived_cleared','brand_screen','GENERIC_OK',
       'image_authority', case when v_img_state='AUTHORIZED_RESEARCH_REFERENCE' then 'REFERENCE_ONLY' when v_img_state='AUTHORIZED' then 'PUBLISHABLE' else 'NONE' end),
     'DISPLAY_DERIVED_CLEARED', v_compliance, coalesce(p_published_by,'platform'), now(), now(), null)
  on conflict (source_product_id, market) do update set
     currency=excluded.currency, title=excluded.title, category=excluded.category,
     opportunity_band=excluded.opportunity_band, decision=excluded.decision, opportunity_score=excluded.opportunity_score,
     evidence_confidence=excluded.evidence_confidence, coverage=excluded.coverage, freshness_as_of=excluded.freshness_as_of,
     is_stale=excluded.is_stale, image_ref=excluded.image_ref, image_state=excluded.image_state,
     provenance=excluded.provenance, compliance_restriction=excluded.compliance_restriction, updated_at=now(), withdrawn_at=null;
  return jsonb_build_object('status','PUBLISHED','market',v_mkt,'source_provider',v_src,'image_state',v_img_state,
    'image_authority', case when v_img_state='AUTHORIZED_RESEARCH_REFERENCE' then 'REFERENCE_ONLY' when v_img_state='AUTHORIZED' then 'PUBLISHABLE' else 'NONE' end,
    'opportunity_band',v_band,'decision',v_decision,'brand_screen','GENERIC_OK',
    'compliance_restriction', v_compliance, 'contract','platform_catalogue_publish_v5');
end; $function$;

CREATE OR REPLACE FUNCTION public.fn_catalogue_browse(p_market text, p_filter text DEFAULT 'ALL'::text, p_search text DEFAULT NULL::text, p_page integer DEFAULT 1, p_pagesize integer DEFAULT 24)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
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
      'metrics', cp.extended->'kalodata_metrics',
      -- M2: live-resolved per-product compliance restriction (research vs store/advertising + required conformity evidence)
      'compliance', public.fn_product_compliance_resolve(c.source_product_id),
      'freshness_as_of',c.freshness_as_of,'is_stale',c.is_stale,'source_provider',c.source_provider) AS row
    FROM public.platform_catalogue c
    JOIN public.catalogue_source_rights r ON r.source_provider=c.source_provider
    LEFT JOIN public.commerce_products cp ON cp.id = c.source_product_id
    WHERE c.market=v_mkt AND c.withdrawn_at IS NULL AND coalesce(r.display_derived_cleared,false)=true
      AND (p_search IS NULL OR c.title ILIKE '%'||p_search||'%')
    ORDER BY c.opportunity_score DESC NULLS LAST, c.title
    LIMIT v_ps OFFSET (v_pg-1)*v_ps) z;
  RETURN jsonb_build_object('status','ok','market',v_mkt,'total',v_total,'page',v_pg,'pagesize',v_ps,'items',v_items,
    'contract','platform_catalogue_browse_v5',
    'note','platform-owned shared catalogue; research-reference images via short-lived signed URL only; per-item metrics are PROVIDER_ESTIMATE research references; per-item compliance is a RESEARCH compliance restriction (research_allowed vs store_allowed/advertising_allowed + required conformity evidence; fail-closed on unknown language), NOT a legal opinion or certification; research display never grants selling/advertising eligibility; source rights re-checked at read time; browsing consumes no research allowance');
END; $function$;

-- (d) backfill persisted restriction for existing published rows
update public.platform_catalogue set compliance_restriction = public.fn_product_compliance_resolve(source_product_id), updated_at=now()
  where source_product_id is not null;
