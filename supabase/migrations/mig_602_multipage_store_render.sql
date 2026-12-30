-- mig_602 (APPLIED 2026-12-30, P1 multi-page store): premium multi-page store composition + public render +
-- merchant-configurable policies. Reconciliation: store management (commerce_hosted_stores, fn_hosted_store_*) and
-- single-product render (fn_public_storefront_render) existed; multi-page composition (homepage/collections/navigation/
-- SEO/responsive) did not. fn_public_store_render assembles a PUBLISHED-only, authorized-media-only, public-safe premium
-- store model (Still&Form / Restwell / Arcwave editorial design system) via the canonical PAL storefront_display gate;
-- products with no authorized image are excluded; tenant-isolated by store owner; no secrets; checkout stays a safe
-- non-transacting state. No publish, no payment, no network.
CREATE OR REPLACE FUNCTION public.fn_public_store_render(p_store_slug text DEFAULT NULL, p_store_id uuid DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE
  s record; v_owner uuid; v_pages jsonb; v_collections jsonb; v_home jsonb; v_seo jsonb;
  v_brand jsonb; v_ds jsonb; v_nav jsonb; v_cart jsonb; v_resp jsonb; v_store_name text; v_store_url text;
BEGIN
  IF p_store_id IS NOT NULL THEN SELECT * INTO s FROM public.commerce_hosted_stores WHERE id=p_store_id;
  ELSIF p_store_slug IS NOT NULL THEN SELECT * INTO s FROM public.commerce_hosted_stores WHERE slug=p_store_slug;
  ELSIF auth.uid() IS NOT NULL THEN SELECT * INTO s FROM public.commerce_hosted_stores WHERE user_id=auth.uid() ORDER BY is_default DESC NULLS LAST, created_at ASC LIMIT 1;
  END IF;
  IF s.id IS NULL THEN RETURN jsonb_build_object('status','NOT_FOUND'); END IF;
  v_owner := s.user_id;
  v_brand := coalesce(s.brand_settings,'{}'::jsonb);
  v_store_name := coalesce(v_brand->>'store_name', s.slug, 'Strateloq Store');
  v_store_url := coalesce(s.public_route, '/'||coalesce(s.slug,''));

  SELECT coalesce(jsonb_agg(x ORDER BY x->>'title'), '[]'::jsonb) INTO v_pages FROM (
    SELECT jsonb_build_object(
      'slug', coalesce(sp.slug, 'p'||left(replace(p.id::text,'-',''),12)),
      'route', coalesce(sp.public_route, '/product/'||coalesce(sp.slug, left(replace(p.id::text,'-',''),12))),
      'title', coalesce(p.page_model->>'product_title','Untitled'),
      'category', coalesce(nullif(p.page_model->>'category',''),'All Products'),
      'price', coalesce(p.selling_price, nullif(p.page_model->>'selling_price','')::numeric),
      'currency', coalesce(p.display_currency,'USD'),
      'primary_image', (ag.gallery->>0),
      'image_count', jsonb_array_length(ag.gallery),
      'summary', coalesce(p.page_model->'hero'->>'subheadline', p.page_model->>'short_description','')
    ) AS x
    FROM public.commerce_product_pages p
    LEFT JOIN public.commerce_store_projects sp ON sp.product_page_id=p.id
    CROSS JOIN LATERAL (
      SELECT coalesce(jsonb_agg(g->>'source_url') FILTER (WHERE (public.fn_asset_use_eligibility(
        p.product_id, p.country_code, g->>'rights_state',
        coalesce(g->>'original_source', p.supplier_asset_refs->>'fulfilment_supplier','cjdropshipping'),
        p.supplier_asset_refs->>'supplier_product_id',
        g->>'source_url', coalesce(g->'provenance','{}'::jsonb))->'uses'->'storefront_display'->>'allowed')='true'), '[]'::jsonb) AS gallery
      FROM jsonb_array_elements(coalesce(p.page_model->'assets_runtime'->'gallery','[]'::jsonb)) g
    ) ag
    WHERE p.user_id=v_owner AND upper(coalesce(p.publication_state,''))='PUBLISHED' AND jsonb_array_length(ag.gallery) > 0
  ) q;

  SELECT coalesce(jsonb_agg(jsonb_build_object(
     'slug','c-'||lower(regexp_replace(cat,'[^a-zA-Z0-9]+','-','g')),
     'title', cat, 'product_count', jsonb_array_length(prods), 'products', prods) ORDER BY cat), '[]'::jsonb)
    INTO v_collections
  FROM (SELECT e->>'category' AS cat, jsonb_agg(e) AS prods FROM jsonb_array_elements(v_pages) e GROUP BY e->>'category') c;

  v_ds := jsonb_build_object(
    'benchmark_profile','STILL_FORM__RESTWELL__ARCWAVE',
    'ethos','editorial, generous whitespace, refined type scale, muted premium palette, large considered imagery, restrained motion',
    'palette', coalesce(s.theme_settings->'palette', jsonb_build_object('bg','#FBFAF8','surface','#FFFFFF','ink','#1A1A1A','muted','#6B6B6B','accent','#2E2A26','line','#E8E4DE')),
    'type', jsonb_build_object('display','clamp(2.6rem,5vw,4.4rem)','h1','clamp(2rem,3.2vw,3rem)','h2','1.5rem','body','1.0625rem','mono_meta','0.8125rem','family_display','"Fraunces", Georgia, serif','family_text','"Inter", system-ui, sans-serif'),
    'spacing', jsonb_build_array(4,8,12,16,24,32,48,64,96,128),
    'radius', jsonb_build_object('card','14px','control','10px'),
    'grid', jsonb_build_object('max_width','1240px','columns',12,'gutter','24px'),
    'motion', jsonb_build_object('reveal','fade-up 520ms cubic-bezier(.2,.7,.2,1)','hover','scale 1.02'));

  v_nav := jsonb_build_object(
    'home', jsonb_build_object('label','Home','route','/'),
    'primary', coalesce((SELECT jsonb_agg(jsonb_build_object('label',c->>'title','route','/collection/'||(c->>'slug'))) FROM jsonb_array_elements(v_collections) c),'[]'::jsonb),
    'utility', jsonb_build_array(jsonb_build_object('label','Cart','route','/cart'),jsonb_build_object('label','Search','route','/search')),
    'policies', jsonb_build_array('shipping','returns','privacy','contact'));

  v_home := jsonb_build_object('sections', jsonb_build_array(
    jsonb_build_object('type','HERO_EDITORIAL','headline', coalesce(v_brand->>'tagline', v_store_name),'subcopy', v_brand->>'subtagline',
       'media', (v_pages->0->>'primary_image'),'cta', jsonb_build_object('label','Shop the collection','route','/collection/'||coalesce(v_collections->0->>'slug',''))),
    jsonb_build_object('type','FEATURED_COLLECTION','collection', (v_collections->0)),
    jsonb_build_object('type','PRODUCT_GRID','layout','editorial-3col','products', v_pages),
    jsonb_build_object('type','EDITORIAL_TRUST','copy', coalesce(v_brand->>'trust_statement','Considered products, honest descriptions, careful fulfilment.')),
    jsonb_build_object('type','POLICY_BAND','policies', coalesce(v_brand->'policies','{}'::jsonb))));

  v_seo := jsonb_build_object('robots','index,follow',
    'structured_data', (jsonb_build_array(
        jsonb_build_object('@context','https://schema.org','@type','Organization','name',v_store_name,'url',v_store_url),
        jsonb_build_object('@context','https://schema.org','@type','WebSite','name',v_store_name,'url',v_store_url),
        jsonb_build_object('@context','https://schema.org','@type','BreadcrumbList','itemListElement', jsonb_build_array(jsonb_build_object('@type','ListItem','position',1,'name','Home','item',v_store_url))))
      || coalesce((SELECT jsonb_agg(jsonb_build_object('@context','https://schema.org','@type','ItemList','name',c->>'title','numberOfItems',(c->>'product_count')::int)) FROM jsonb_array_elements(v_collections) c),'[]'::jsonb)),
    'sitemap', (SELECT coalesce(jsonb_agg(e->>'route'),'[]'::jsonb) FROM jsonb_array_elements(v_pages) e));

  v_cart := jsonb_build_object('state','ENABLED',
     'line_item_contract', jsonb_build_object('fields', jsonb_build_array('product_slug','variant_sku','qty','unit_price','currency')),
     'checkout', jsonb_build_object('state','CHECKOUT_NOT_CONFIGURED','safe',true,'note','No live payment processor configured; checkout is a safe non-transacting journey.'));

  v_resp := jsonb_build_object('strategy','fluid-clamp','breakpoints', jsonb_build_object('sm',640,'md',768,'lg',1024,'xl',1280),'grid','12-col fluid','images','responsive srcset with lazy load');

  RETURN jsonb_build_object('status', CASE WHEN jsonb_array_length(v_pages)=0 THEN 'OK_EMPTY_STORE' ELSE 'OK' END,
    'store', jsonb_build_object('name',v_store_name,'slug',s.slug,'route',v_store_url,'mode',s.store_mode,'status',s.status),
    'design_system', v_ds, 'navigation', v_nav,
    'pages', jsonb_build_object('home', v_home, 'collections', v_collections,
       'product_refs', (SELECT coalesce(jsonb_agg(jsonb_build_object('slug',e->>'slug','title',e->>'title','route',e->>'route')),'[]'::jsonb) FROM jsonb_array_elements(v_pages) e)),
    'cart', v_cart, 'policies', coalesce(v_brand->'policies','{}'::jsonb), 'seo', v_seo, 'responsive', v_resp,
    'counts', jsonb_build_object('collections', jsonb_array_length(v_collections),'products', jsonb_array_length(v_pages)));
END; $fn$;

CREATE OR REPLACE FUNCTION public.fn_store_set_policies(p_store_id uuid, p_policies jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v_me uuid := auth.uid(); s record;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','FORBIDDEN_FOUNDER_ONLY'); END IF;
  SELECT * INTO s FROM public.commerce_hosted_stores WHERE id=p_store_id;
  IF s.id IS NULL THEN RETURN jsonb_build_object('status','STORE_NOT_FOUND'); END IF;
  IF s.user_id <> v_me THEN RETURN jsonb_build_object('status','DENIED_CROSS_TENANT'); END IF;
  UPDATE public.commerce_hosted_stores SET brand_settings = jsonb_set(coalesce(brand_settings,'{}'::jsonb), '{policies}', coalesce(p_policies,'{}'::jsonb), true), updated_at=now() WHERE id=p_store_id;
  RETURN jsonb_build_object('status','ok','policies', p_policies);
END; $fn$;

REVOKE ALL ON FUNCTION public.fn_public_store_render(text,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.fn_public_store_render(text,uuid) TO anon, authenticated;
REVOKE ALL ON FUNCTION public.fn_store_set_policies(uuid,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_store_set_policies(uuid,jsonb) TO authenticated;
