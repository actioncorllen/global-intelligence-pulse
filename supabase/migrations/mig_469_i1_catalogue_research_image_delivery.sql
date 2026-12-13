-- mig_469 (Assignment I1): Kalodata publication-image compatibility.
-- =====================================================================
-- DEFECT: fn_catalogue_publish's image gate had only two outcomes — AUTHORIZED
-- (requires fn_product_commercial_rights.publishable_present = open/commercial
-- redistribution rights, which research-reference sources like KALODATA do NOT
-- hold) or PENDING_AUTHORIZED_MEDIA. There was NO state for an AUTHORIZED,
-- CACHED, AUTHENTICATED-RESEARCH-DISPLAY reference image — exactly what Kalodata's
-- recorded rights permit (display_derived_cleared + display_cache_images_cleared,
-- REFERENCE_ONLY). So eligible published Kalodata research products could never
-- surface their (authorized, H3-cached) image.
-- Separately, fn_catalogue_browse returned the RAW image_ref to subscribers; for a
-- cached research asset that is the founder-tenant private storage path
-- (pulse-research-reference/<founder-uid>/...), i.e. a founder-private leak.
--
-- FIX (existing architecture; no new Lovable spend):
--  (a) fn_catalogue_publish v4: add AUTHORIZED_RESEARCH_REFERENCE image_state for
--      cached research-reference images (display_cache_images_cleared + a CACHED
--      storage_ref + rights class research/ai-reference). AUTHORIZED stays for
--      genuinely publishable (open) imagery; PENDING_AUTHORIZED_MEDIA otherwise.
--  (b) fn_catalogue_browse v3: never return the raw private image_ref for research-
--      reference rows; expose image_available (bool) + catalogue_id so the FE
--      resolves via the signed-URL reader. Raw image_ref kept only for AUTHORIZED
--      (open) rows (backward compatible).
--  (c) fn_catalogue_image_signed_ref(catalogue_id): catalogue-scoped, entitlement/
--      founder-gated signed-ref reader — authorized by the row being PUBLISHED +
--      caller entitled, NOT by asset ownership; never reaches arbitrary founder
--      assets. Edge catalogue-image-url mints the short-lived signed URL.
-- REFERENCE_ONLY / attribution / private storage / short-lived signed URLs / PAL /
-- no-creative-reuse all preserved.

-- (a) publish gate v4 ---------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_catalogue_publish(p_source_product_id uuid, p_market text, p_published_by text DEFAULT 'platform'::text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
declare
  v_mkt text := upper(btrim(coalesce(p_market,''))); v_prod public.commerce_products%rowtype;
  v_src text; v_ccy text; v_disp_cleared boolean; v_img_cleared boolean; v_img_rights jsonb; v_image text; v_img_state text;
  v_band text; v_decision text; v_score numeric; v_conf text; v_cov numeric; v_brand jsonb;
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
      'contract','platform_catalogue_publish_v4');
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
    -- open / commercial-redistribution imagery
    select storage_ref into v_image from public.product_image_assets
      where product_id=p_source_product_id and coalesce(is_fixture,false)=false and storage_ref is not null
      order by is_primary desc, created_at desc limit 1;
    v_img_state := case when v_image is not null then 'AUTHORIZED' else 'PENDING_AUTHORIZED_MEDIA' end;
  elsif coalesce(v_img_cleared,false) is true and coalesce((v_img_rights->>'research_only_count')::int,0) > 0 then
    -- NEW: authorized research-reference display (cached, REFERENCE_ONLY, authenticated subscribers only)
    select storage_ref into v_image from public.product_image_assets
      where product_id=p_source_product_id and coalesce(is_fixture,false)=false and storage_ref is not null
        and coalesce(cache_state,'')='CACHED'
        and public.fn_asset_rights_class(rights_state, source_provider, coalesce(provenance,'{}'::jsonb))
            in ('RESEARCH_REFERENCE_ONLY','AUTHORIZED_FOR_AI_REFERENCE')
      order by is_primary desc, created_at desc limit 1;
    v_img_state := case when v_image is not null then 'AUTHORIZED_RESEARCH_REFERENCE' else 'PENDING_AUTHORIZED_MEDIA' end;
  else v_image := null; v_img_state := 'PENDING_AUTHORIZED_MEDIA'; end if;
  insert into public.platform_catalogue
    (source_product_id, source_provider, market, currency, title, category, opportunity_band, decision, opportunity_score, evidence_confidence, coverage, freshness_as_of, is_stale, image_ref, image_state, provenance, rights_basis, published_by, published_at, updated_at, withdrawn_at)
  values
    (p_source_product_id, v_src, v_mkt, v_ccy, v_prod.title, coalesce(v_prod.extended->>'fastmoss_category', v_prod.category),
     v_band, v_decision, v_score, v_conf, v_cov, v_prod.last_observed_at,
     (v_prod.last_observed_at is not null and v_prod.last_observed_at < now()-interval '336 hours'),
     v_image, v_img_state,
     jsonb_build_object('source_provider',v_src,'market',v_mkt,'first_observed_at',v_prod.first_observed_at,'rights_basis','display_derived_cleared','brand_screen','GENERIC_OK',
       'image_authority', case when v_img_state='AUTHORIZED_RESEARCH_REFERENCE' then 'REFERENCE_ONLY' when v_img_state='AUTHORIZED' then 'PUBLISHABLE' else 'NONE' end),
     'DISPLAY_DERIVED_CLEARED', coalesce(p_published_by,'platform'), now(), now(), null)
  on conflict (source_product_id, market) do update set
     currency=excluded.currency, title=excluded.title, category=excluded.category,
     opportunity_band=excluded.opportunity_band, decision=excluded.decision, opportunity_score=excluded.opportunity_score,
     evidence_confidence=excluded.evidence_confidence, coverage=excluded.coverage, freshness_as_of=excluded.freshness_as_of,
     is_stale=excluded.is_stale, image_ref=excluded.image_ref, image_state=excluded.image_state,
     provenance=excluded.provenance, updated_at=now(), withdrawn_at=null;
  return jsonb_build_object('status','PUBLISHED','market',v_mkt,'source_provider',v_src,'image_state',v_img_state,
    'image_authority', case when v_img_state='AUTHORIZED_RESEARCH_REFERENCE' then 'REFERENCE_ONLY' when v_img_state='AUTHORIZED' then 'PUBLISHABLE' else 'NONE' end,
    'opportunity_band',v_band,'decision',v_decision,'brand_screen','GENERIC_OK','contract','platform_catalogue_publish_v4');
end; $function$;

-- (b) browse v3: no raw founder-path leak -------------------------------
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
      -- image_available drives the FE to request a short-lived signed URL via the catalogue reader (catalogue_id);
      -- the raw image_ref is returned ONLY for open/publishable imagery, never the private research storage path.
      'image_available', CASE WHEN coalesce(r.display_cache_images_cleared,false)
                               AND c.image_state IN ('AUTHORIZED','AUTHORIZED_RESEARCH_REFERENCE')
                               AND c.image_ref IS NOT NULL THEN true ELSE false END,
      'image_authority', CASE WHEN c.image_state='AUTHORIZED_RESEARCH_REFERENCE' THEN 'REFERENCE_ONLY'
                              WHEN c.image_state='AUTHORIZED' THEN 'PUBLISHABLE' ELSE 'NONE' END,
      'image_ref',   CASE WHEN coalesce(r.display_cache_images_cleared,false) AND c.image_state='AUTHORIZED' THEN c.image_ref ELSE NULL END,
      'attribution', c.source_provider,
      'freshness_as_of',c.freshness_as_of,'is_stale',c.is_stale,'source_provider',c.source_provider) AS row
    FROM public.platform_catalogue c
    JOIN public.catalogue_source_rights r ON r.source_provider=c.source_provider
    WHERE c.market=v_mkt AND c.withdrawn_at IS NULL AND coalesce(r.display_derived_cleared,false)=true
      AND (p_search IS NULL OR c.title ILIKE '%'||p_search||'%')
    ORDER BY c.opportunity_score DESC NULLS LAST, c.title
    LIMIT v_ps OFFSET (v_pg-1)*v_ps) z;
  RETURN jsonb_build_object('status','ok','market',v_mkt,'total',v_total,'page',v_pg,'pagesize',v_ps,'items',v_items,
    'contract','platform_catalogue_browse_v3',
    'note','platform-owned shared catalogue; cross-customer; approved display fields only; research-reference images delivered only via short-lived signed URL (catalogue reader), never the raw private path; current source rights re-checked at read time; browsing consumes no research allowance');
END; $function$;

-- (c) catalogue-scoped signed-ref reader --------------------------------
CREATE OR REPLACE FUNCTION public.fn_catalogue_image_signed_ref(p_catalogue_id uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_active boolean; c public.platform_catalogue%rowtype; v_cleared boolean; v_bucket text; v_authz boolean;
BEGIN
  -- caller must be an entitled subscriber OR the founder OR an internal/service caller (edge/selftest)
  IF v_uid IS NOT NULL THEN
    IF public.fn_is_founder() THEN v_authz := true;
    ELSE
      SELECT public.fn_entitlement_active(status,current_period_end) INTO v_active FROM public.account_entitlement WHERE auth_user_id=v_uid;
      v_authz := coalesce(v_active,false);
    END IF;
  ELSE
    v_authz := coalesce(auth.role(),'') <> 'anon';  -- service-role/internal (edge, selftest)
  END IF;
  IF NOT coalesce(v_authz,false) THEN RETURN jsonb_build_object('status','forbidden','note','active subscription required'); END IF;

  SELECT * INTO c FROM public.platform_catalogue WHERE id=p_catalogue_id AND withdrawn_at IS NULL;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_withdrawn'); END IF;
  -- read-time source rights re-check (image caching must still be cleared)
  SELECT display_cache_images_cleared INTO v_cleared FROM public.catalogue_source_rights WHERE source_provider=c.source_provider;
  IF coalesce(v_cleared,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','rights_revoked'); END IF;
  IF c.image_state NOT IN ('AUTHORIZED','AUTHORIZED_RESEARCH_REFERENCE') OR coalesce(c.image_ref,'')='' THEN
    RETURN jsonb_build_object('status','no_asset','image_state',c.image_state); END IF;
  v_bucket := split_part(c.image_ref,'/',1);
  RETURN jsonb_build_object('status','ok','bucket',v_bucket,'storage_ref',c.image_ref,
    'image_state',c.image_state,
    'authority', CASE WHEN c.image_state='AUTHORIZED_RESEARCH_REFERENCE' THEN 'REFERENCE_ONLY' ELSE 'PUBLISHABLE' END,
    'commercial_use', CASE WHEN c.image_state='AUTHORIZED_RESEARCH_REFERENCE' THEN 'NOT_CLEARED_REFERENCE_ONLY' ELSE 'PUBLISHABLE' END,
    'attribution', c.source_provider,
    'note','catalogue-scoped: resolves ONLY a published platform_catalogue row''s image; never exposes arbitrary founder-private assets; short-lived signed URL minted by the edge; reference-only never ads/storefront/commercial creative',
    'contract','pulse_catalogue_image_signed_ref_v1');
END; $function$;

REVOKE ALL ON FUNCTION public.fn_catalogue_image_signed_ref(uuid) FROM PUBLIC, anon;

-- (e) self-cleaning verification selftest -------------------------------
CREATE OR REPLACE FUNCTION public.fn_catalogue_publication_image_selftest()
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_pid uuid; v_mkt text := 'US'; v_pub jsonb; v_cat_id uuid; v_read jsonb; v_browse jsonb;
  v_read_withdrawn jsonb; checks jsonb := '[]'::jsonb; v_all boolean := true; v_had_row boolean;
BEGIN
  -- pick one eligible cached generic Kalodata product in US (garbage bags etc.)
  SELECT cp.id INTO v_pid FROM public.commerce_products cp
  WHERE cp.extended->>'provider_product_native'='KALODATA' AND cp.extended->>'market'='US'
    AND not coalesce((public.fn_is_branded_or_ip_sensitive(cp.title)->>'flagged')::boolean,false)
    AND exists(select 1 from public.product_image_assets a where a.product_id=cp.id and a.cache_state='CACHED')
  ORDER BY cp.created_at LIMIT 1;
  IF v_pid IS NULL THEN RETURN jsonb_build_object('status','NO_ELIGIBLE_CACHED_KALODATA_US'); END IF;
  SELECT EXISTS(SELECT 1 FROM public.platform_catalogue WHERE source_product_id=v_pid AND market=v_mkt) INTO v_had_row;

  -- publish (transient test; deleted below — not a founder-approved shared publication)
  v_pub := public.fn_catalogue_publish(v_pid, v_mkt, 'I1_SELFTEST');
  SELECT id INTO v_cat_id FROM public.platform_catalogue WHERE source_product_id=v_pid AND market=v_mkt;
  v_all := v_all AND (v_pub->>'image_state'='AUTHORIZED_RESEARCH_REFERENCE') AND (v_pub->>'image_authority'='REFERENCE_ONLY');
  checks := checks || jsonb_build_array(jsonb_build_object('check','publish_image_state','pass',(v_pub->>'image_state'='AUTHORIZED_RESEARCH_REFERENCE'),'got',v_pub->>'image_state'));

  -- reader resolves (internal/service path) + storage_ref matches the cached asset
  v_read := public.fn_catalogue_image_signed_ref(v_cat_id);
  v_all := v_all AND (v_read->>'status'='ok') AND (v_read->>'authority'='REFERENCE_ONLY') AND (v_read->>'storage_ref' like 'pulse-research-reference/%');
  checks := checks || jsonb_build_array(jsonb_build_object('check','reader_resolves','pass',(v_read->>'status'='ok' AND v_read->>'authority'='REFERENCE_ONLY'),'got',v_read->>'status'));

  -- browse must NOT leak the raw private path; must flag image_available + catalogue_id
  v_browse := public.fn_catalogue_browse(v_mkt, 'ALL', left((select title from public.commerce_products where id=v_pid),20), 1, 50);
  v_all := v_all AND NOT (v_browse::text like '%pulse-research-reference/%');
  checks := checks || jsonb_build_array(jsonb_build_object('check','browse_no_private_path_leak','pass',NOT (v_browse::text like '%pulse-research-reference/%')));

  -- withdrawn row denies
  UPDATE public.platform_catalogue SET withdrawn_at=now() WHERE id=v_cat_id;
  v_read_withdrawn := public.fn_catalogue_image_signed_ref(v_cat_id);
  v_all := v_all AND (v_read_withdrawn->>'status'='not_found_or_withdrawn');
  checks := checks || jsonb_build_array(jsonb_build_object('check','withdrawn_denies','pass',(v_read_withdrawn->>'status'='not_found_or_withdrawn'),'got',v_read_withdrawn->>'status'));

  -- cleanup: remove the transient test row entirely (nothing remains published)
  IF NOT v_had_row THEN DELETE FROM public.platform_catalogue WHERE id=v_cat_id; END IF;

  RETURN jsonb_build_object('status','ok','all_pass',v_all,'product_id',v_pid,'catalogue_id',v_cat_id,'checks',checks,
    'note','transient test publication was deleted; no shared catalogue row remains; founder approval still required to publish for real',
    'contract','pulse_catalogue_publication_image_selftest_v1');
EXCEPTION WHEN OTHERS THEN
  BEGIN IF NOT coalesce(v_had_row,true) AND v_cat_id IS NOT NULL THEN DELETE FROM public.platform_catalogue WHERE id=v_cat_id; END IF; EXCEPTION WHEN OTHERS THEN NULL; END;
  RETURN jsonb_build_object('status','ERROR','all_pass',false,'error',SQLERRM,'checks',checks);
END; $function$;
