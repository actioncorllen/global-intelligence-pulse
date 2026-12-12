-- mig_457 — Generic-only shared catalogue: fail-closed brand/IP gate at the publication boundary
-- (PKG5-D §1/§3). fn_catalogue_publish previously gated only on source display-rights, so a branded
-- Kalodata TikTok-Shop product (source rights cleared) could be published to the shared subscriber
-- catalogue even though branded products are founder-only. This adds a fail-closed brand/IP screen
-- (reuse fn_is_branded_or_ip_sensitive) before any write to platform_catalogue. Generic products are
-- byte-for-byte unaffected. No new pipeline; preserves per-product + founder-approval release controls.

create or replace function public.fn_catalogue_publish(p_source_product_id uuid, p_market text, p_published_by text default 'platform'::text)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_mkt text := upper(btrim(coalesce(p_market,''))); v_prod public.commerce_products%rowtype;
  v_src text; v_ccy text; v_disp_cleared boolean; v_img_cleared boolean; v_img_rights jsonb; v_image text; v_img_state text;
  v_band text; v_decision text; v_score numeric; v_conf text; v_cov numeric; v_brand jsonb;
begin
  if not exists (select 1 from public.ecommerce_market_universe where country_code=v_mkt and coalesce(ecommerce_eligible,false)=true)
    then return jsonb_build_object('status','UNSUPPORTED_MARKET','market',v_mkt); end if;
  select * into v_prod from public.commerce_products where id=p_source_product_id;
  if not found then return jsonb_build_object('status','PRODUCT_NOT_FOUND'); end if;
  -- PKG5-D: branded/IP-sensitive products are FOUNDER-ONLY and must never enter the shared subscriber
  -- catalogue. Fail-closed brand/IP screen (reuse) at the publication boundary, before any write.
  v_brand := public.fn_is_branded_or_ip_sensitive(coalesce(v_prod.title,''));
  if coalesce((v_brand->>'flagged')::boolean, false) then
    return jsonb_build_object('status','BRANDED_OR_IP_BLOCKED','product_id',p_source_product_id,
      'brand_name', v_brand->>'brand_name', 'brand_evidence', v_brand->'brand_evidence',
      'note','branded/IP-sensitive products are founder-only and excluded from the shared subscriber catalogue (fail-closed; generic-only commercial model)',
      'contract','platform_catalogue_publish_v3');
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
  else v_image := null; v_img_state := 'PENDING_AUTHORIZED_MEDIA'; end if;
  insert into public.platform_catalogue
    (source_product_id, source_provider, market, currency, title, category, opportunity_band, decision, opportunity_score, evidence_confidence, coverage, freshness_as_of, is_stale, image_ref, image_state, provenance, rights_basis, published_by, published_at, updated_at, withdrawn_at)
  values
    (p_source_product_id, v_src, v_mkt, v_ccy, v_prod.title, coalesce(v_prod.extended->>'fastmoss_category', v_prod.category),
     v_band, v_decision, v_score, v_conf, v_cov, v_prod.last_observed_at,
     (v_prod.last_observed_at is not null and v_prod.last_observed_at < now()-interval '336 hours'),
     v_image, v_img_state,
     jsonb_build_object('source_provider',v_src,'market',v_mkt,'first_observed_at',v_prod.first_observed_at,'rights_basis','display_derived_cleared','brand_screen','GENERIC_OK'),
     'DISPLAY_DERIVED_CLEARED', coalesce(p_published_by,'platform'), now(), now(), null)
  on conflict (source_product_id, market) do update set
     currency=excluded.currency, title=excluded.title, category=excluded.category,
     opportunity_band=excluded.opportunity_band, decision=excluded.decision, opportunity_score=excluded.opportunity_score,
     evidence_confidence=excluded.evidence_confidence, coverage=excluded.coverage, freshness_as_of=excluded.freshness_as_of,
     is_stale=excluded.is_stale, image_ref=excluded.image_ref, image_state=excluded.image_state,
     provenance=excluded.provenance, updated_at=now(), withdrawn_at=null;
  return jsonb_build_object('status','PUBLISHED','market',v_mkt,'source_provider',v_src,'image_state',v_img_state,
    'opportunity_band',v_band,'decision',v_decision,'brand_screen','GENERIC_OK','contract','platform_catalogue_publish_v3');
end; $function$;
