-- mig_480 (Assignment U, U1/U2): complete branded-evidence enforcement + seller-identity preservation
-- in PricesAPI per-listing ingestion. Reuses the existing resolver, brand screen, normalizer,
-- canonical product_market_competitors columns and fn_competitor_identity_class. NO new engine.
--
-- CONTEXT (demonstrated defects carried into Assignment U from mig_479):
--   U1 — fn_is_branded_or_ip_sensitive returned GENERIC_OK for the coined product brands WagSaucer,
--        Aoonar and Anqtovp (registry coverage gap), so the branded close-comparable "Original
--        WagSaucer Flying Saucer Ball for Dogs" ($37.95) stayed inside the GENERIC dog-flying-saucer
--        commercial price band. The three tokens are now seeded into commerce_product_brand_registry
--        (done separately, confidence MEDIUM, source assignment_U_title_inspection) so the screen flags
--        them. This migration additionally hardens ingestion so that (a) any brand-screen hit AND
--        (b) a high-precision visibly-coined token (internal lower->upper capital, e.g. WagSaucer) that
--        the registry has NOT confirmed are both held OUT of the product-specific commercial band,
--        preserving uncertainty for unresolved coined names rather than auto-certifying them generic,
--        WITHOUT indiscriminately flagging ordinary Title-Case / ALL-CAPS generic words.
--   U2 — ingestion wrote the product TITLE into competitor_identity, so the reader could not resolve
--        merchants (fn_competitor_identity_class classified every listing UNIDENTIFIED) even though the
--        retained payloads carry offer sellers. competitor_identity is the system-wide seller/merchant
--        identity field (fn_dataforseo_sellers_ingest / fn_brightdata_ecommerce_ingest both populate it
--        with the seller); PricesAPI putting the title there was the anomaly. This migration restores the
--        canonical semantic: competitor_identity = the observed seller, competitor_product_ref = the
--        listing pid, and the title moves to provenance.listing_title. competitor_kind stays
--        MARKETPLACE_LISTING (NOT MARKETPLACE_SELLER) so PricesAPI sellers are never auto-promoted to
--        VERIFIED_MERCHANT — two Walmart marketplace sellers (e.g. Walmart-Carroterr vs Walmart-PrimePicks)
--        remain DISTINCT observations classified as MARKETPLACE_CHANNEL, and unresolved store names remain
--        UNIDENTIFIED. The subscriber reader fn_pricesapi_research_read is paired-fixed to read the product
--        descriptor from provenance.listing_title (never the seller), so no merchant identifier is exposed
--        to subscribers.
--
-- Price-band mechanism (both readers): a listing that is NOT commercial-eligible (category-level OR
-- brand/IP-held-out) is persisted with price_source_class = CATEGORY_CONTEXT_PRICE regardless of its
-- identity match_class. fn_pricesapi_research_read (filters COMPARABLE_PRODUCT_PRICE) and
-- fn_product_competitor_evidence (EXACT/CLOSE AND NOT provenance.branded) therefore both exclude it
-- from the product-specific commercial band automatically. match_class still records the resolver's
-- true identity verdict for honest audit/context.

-- ---------------------------------------------------------------------------------------------
-- (A) Normalizer: carry a representative seller + the full observed seller list per listing into
--     products_clean (so ingestion can place the seller in competitor_identity). Every other output
--     (domain-deduped distinct_seller_count, full-identity distinct_seller_identities, seller_breakdown,
--     price range) is byte-for-byte unchanged — the integration selftest C1..C9 are preserved.
-- ---------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_pricesapi_normalize(p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
AS $function$
declare v_products jsonb; v_prod jsonb; v_offers jsonb; v_offer jsonb;
  v_ids text[] := '{}'; v_dom text[] := '{}'; v_sid text; v_domx text; v_cls text;
  v_prod_count int := 0; v_offer_count int := 0;
  v_artifacts int := 0; v_prices numeric[] := '{}'; v_hp numeric; v_cur text; v_clean jsonb := '[]'::jsonb;
  v_verified int := 0; v_channel int := 0; v_unident int := 0;
  v_rep_seller text; v_offer_sellers jsonb;
begin
  v_products := coalesce(p_payload->'data'->'products', p_payload->'products', '[]'::jsonb);
  if jsonb_typeof(v_products) <> 'array' then v_products := '[]'::jsonb; end if;
  for v_prod in select * from jsonb_array_elements(v_products) loop
    if (coalesce(v_prod->>'title','') ilike '%interactive autorotating%image%')
       or btrim(coalesce(v_prod->>'title','')) = '' then
      v_artifacts := v_artifacts + 1; continue;
    end if;
    v_prod_count := v_prod_count + 1;
    begin v_hp := nullif(v_prod->>'headline_price','')::numeric; exception when others then v_hp := null; end;
    if v_hp is null then
      begin
        select min(nullif(o->>'price','')::numeric) into v_hp
          from jsonb_array_elements(coalesce(v_prod->'offers','[]'::jsonb)) o
          where nullif(o->>'price','') is not null;
      exception when others then v_hp := null; end;
    end if;
    v_cur := nullif(v_prod->>'headline_currency','');
    if v_cur is null then
      begin
        select o->>'currency' into v_cur
          from jsonb_array_elements(coalesce(v_prod->'offers','[]'::jsonb)) o
          where nullif(o->>'price','') is not null
          order by nullif(o->>'price','')::numeric asc limit 1;
      exception when others then v_cur := null; end;
    end if;
    if v_hp is not null then v_prices := v_prices || v_hp; end if;
    v_offers := coalesce(v_prod->'offers','[]'::jsonb);
    if jsonb_typeof(v_offers) = 'array' then
      for v_offer in select * from jsonb_array_elements(v_offers) loop
        if btrim(coalesce(v_offer->>'seller','')) = '' then continue; end if;
        v_offer_count := v_offer_count + 1;
        -- mig_479: dedup by FULL merchant identity (not domain); do NOT collapse distinct
        -- marketplace merchants that share a domain (T5). distinct_seller_identities + the
        -- breakdown below are the honest no-collapse signals. distinct_seller_count retains the
        -- legacy domain-deduped value for backward compatibility with existing readers/tests.
        v_sid := btrim(v_offer->>'seller');
        if v_sid <> all(v_ids) then v_ids := v_ids || v_sid; end if;
        v_domx := lower(coalesce(nullif(v_offer->>'seller_url',''), v_offer->>'seller'));
        v_domx := regexp_replace(v_domx, '^https?://','');
        v_domx := regexp_replace(v_domx, '^www\.','');
        v_domx := split_part(v_domx, '/', 1);
        if v_domx <> all(v_dom) then v_dom := v_dom || v_domx; end if;
      end loop;
    end if;
    -- mig_480 (U2): representative seller for THIS listing = seller of the offer whose price equals the
    -- recorded headline/representative price, else the first offer carrying a seller. The full observed
    -- seller list is also carried for audit. No seller is invented; empty stays NULL.
    v_rep_seller := null; v_offer_sellers := '[]'::jsonb;
    if jsonb_typeof(v_offers) = 'array' then
      begin
        select o->>'seller' into v_rep_seller
          from jsonb_array_elements(v_offers) o
          where btrim(coalesce(o->>'seller','')) <> ''
            and v_hp is not null and nullif(o->>'price','')::numeric = v_hp
          limit 1;
      exception when others then v_rep_seller := null; end;
      if v_rep_seller is null then
        select o->>'seller' into v_rep_seller
          from jsonb_array_elements(v_offers) o
          where btrim(coalesce(o->>'seller','')) <> ''
          limit 1;
      end if;
      select coalesce(jsonb_agg(distinct btrim(o->>'seller'))
               filter (where btrim(coalesce(o->>'seller','')) <> ''), '[]'::jsonb)
        into v_offer_sellers
        from jsonb_array_elements(v_offers) o;
    end if;
    v_clean := v_clean || jsonb_build_object('title', v_prod->>'title', 'headline_price', v_hp,
                 'currency', v_cur, 'pid', v_prod->>'pid',
                 'representative_seller', nullif(btrim(coalesce(v_rep_seller,'')),''),
                 'offer_sellers', v_offer_sellers);
  end loop;
  -- classify each distinct seller identity honestly (verified merchant / marketplace channel / unidentified)
  foreach v_sid in array v_ids loop
    v_cls := public.fn_competitor_identity_class(v_sid, null);
    if v_cls='VERIFIED_MERCHANT' then v_verified := v_verified + 1;
    elsif v_cls='MARKETPLACE_CHANNEL' then v_channel := v_channel + 1;
    else v_unident := v_unident + 1; end if;
  end loop;
  return jsonb_build_object(
    'product_count', v_prod_count,
    'offer_count', v_offer_count,
    'distinct_seller_count', coalesce(array_length(v_dom,1),0),   -- legacy domain-deduped (backward compat)
    'distinct_seller_identities', coalesce(array_length(v_ids,1),0),  -- T5: full identity, no domain collapse
    'distinct_sellers', to_jsonb(v_ids),
    'seller_breakdown', jsonb_build_object('verified_merchants', v_verified,
        'marketplace_channels', v_channel, 'unidentified', v_unident,
        'basis','deduped by full merchant identity (no domain collapse); verified = resolved individual merchant only'),
    'artifacts_removed', v_artifacts,
    'price_min', (select min(x) from unnest(v_prices) x),
    'price_median', (select percentile_cont(0.5) within group (order by x) from unnest(v_prices) x),
    'price_max', (select max(x) from unnest(v_prices) x),
    'products_clean', v_clean);
end; $function$;

-- ---------------------------------------------------------------------------------------------
-- (B) Ingestion: per-listing identity classification + U1 brand/IP held-out enforcement + U2
--     seller-identity preservation. Commercial band = commercial-eligible listings only
--     (exact/close identity AND NOT brand/IP-held-out).
-- ---------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_pricesapi_ingest_observations(p_tenant uuid, p_product uuid, p_market text, p_payload jsonb, p_match_class text DEFAULT 'COMPARABLE_PRODUCT'::text, p_query text DEFAULT NULL::text, p_now timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_cc text := upper(btrim(coalesce(p_market,''))); v_mkt text := lower(btrim(coalesce(p_market,'')));
  v_norm jsonb; v_prod jsonb; v_ftitle text; v_fcat text;
  v_raw text; v_pmc text; v_psc text; v_conf text; v_evc text; v_brand jsonb;
  v_brand_flagged boolean; v_coined boolean; v_held_out boolean; v_branded_basis text; v_comm_elig boolean;
  v_title text; v_pid text; v_seller text; v_offer_sellers jsonb; v_identity text; v_hp numeric; v_cur text;
  v_comm_prices numeric[] := '{}'; v_cat_prices numeric[] := '{}'; v_comm_cur text; v_cat_cur text;
  v_comm int := 0; v_cat int := 0;
begin
  if p_tenant is null or p_product is null or v_cc !~ '^[A-Z]{2}$' then
    return jsonb_build_object('ok', false, 'reason', 'tenant_product_market_required');
  end if;
  select title, coalesce(nullif(extended->>'category',''), nullif(extended->>'product_type',''))
    into v_ftitle, v_fcat
    from public.commerce_products where id = p_product;
  if v_ftitle is null then v_ftitle := coalesce(p_query, ''); end if;
  v_norm := public.fn_pricesapi_normalize(p_payload);

  -- Re-ingest cleanly: remove ALL prior PRICESAPI rows for this product+market (any class).
  delete from public.product_market_competitors
    where tenant_id=p_tenant and product_id=p_product and country_code=v_cc and source='PRICESAPI';
  delete from public.market_price_observations
    where product_id=p_product and lower(market)=v_mkt and source='PRICESAPI';

  for v_prod in select * from jsonb_array_elements(coalesce(v_norm->'products_clean','[]'::jsonb)) loop
    v_title := v_prod->>'title';
    if btrim(coalesce(v_title,'')) = '' then continue; end if;
    v_pid := v_prod->>'pid';
    v_seller := nullif(btrim(coalesce(v_prod->>'representative_seller','')),'');
    v_offer_sellers := coalesce(v_prod->'offer_sellers','[]'::jsonb);
    begin v_hp := nullif(v_prod->>'headline_price','')::numeric; exception when others then v_hp := null; end;
    v_cur := nullif(v_prod->>'currency','');
    -- per-listing identity via the shared resolver (TITLE ONLY: pass NULL categories so the
    -- founder product's stored category cannot contaminate token overlap). No shared identifier.
    v_raw := public.fn_resolve_supplier_identity(v_title, null, null, v_ftitle, null, null, false)->>'match_class';
    -- U1: brand/IP enforcement. v_brand_flagged = positively screened (registry/trademark hit).
    -- v_coined = a visibly coined token (internal lower->upper capital, e.g. WagSaucer) the registry has
    -- NOT confirmed -> brand status UNRESOLVED; held out to preserve uncertainty, never certified a brand.
    -- The guard is high-precision: it does NOT fire on ordinary Title-Case or ALL-CAPS generic words.
    v_brand := public.fn_is_branded_or_ip_sensitive(v_title);
    v_brand_flagged := coalesce((v_brand->>'flagged')::boolean, false);
    v_coined := (v_title ~ '[[:lower:]][[:upper:]]') and not v_brand_flagged;
    v_held_out := v_brand_flagged or v_coined;
    v_branded_basis := case when v_brand_flagged then 'BRAND_REGISTRY_CONFIRMED'
                            when v_coined then 'COINED_TOKEN_UNRESOLVED' else null end;
    -- identity match_class records the resolver's TRUE verdict (honest context/audit).
    if v_raw = 'EXACT_PRODUCT' then
      v_pmc:='EXACT_PRODUCT'; v_conf:='HIGH';
    elsif v_raw = 'CLOSE_COMPARABLE' then
      v_pmc:='CLOSE_COMPARABLE'; v_conf:='MEDIUM';
    else
      v_pmc:='CATEGORY_COMPETITOR'; v_conf:='LOW';
    end if;
    -- commercial eligibility = exact/close identity AND NOT brand/IP-held-out.
    v_comm_elig := (v_pmc in ('EXACT_PRODUCT','CLOSE_COMPARABLE')) and not v_held_out;
    -- price_source_class follows commercial eligibility: a held-out or category listing becomes
    -- CATEGORY_CONTEXT_PRICE so BOTH readers exclude it from the product-specific commercial band.
    if v_comm_elig and v_pmc='EXACT_PRODUCT' then
      v_psc:='EXACT_PRODUCT_PRICE'; v_evc:='EXACT_RETAIL_PRICING_PRICESAPI_DERIVED';
    elsif v_comm_elig and v_pmc='CLOSE_COMPARABLE' then
      v_psc:='COMPARABLE_PRODUCT_PRICE'; v_evc:='COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED';
    else
      v_psc:='CATEGORY_CONTEXT_PRICE'; v_evc:='CATEGORY_CONTEXT_PRICING_PRICESAPI_DERIVED';
    end if;
    -- U2: competitor_identity = observed seller (NULL stays NULL -> UNIDENTIFIED); title -> provenance;
    -- pid -> competitor_product_ref. competitor_kind stays MARKETPLACE_LISTING (no false VERIFIED_MERCHANT).
    v_identity := v_seller;
    insert into public.product_market_competitors(
      tenant_id, product_id, country_code, competitor_kind, competitor_identity, competitor_ref,
      competitor_product_ref, match_class, match_confidence, price_original, price_currency, price_source_class,
      source, evidence_class, observed_at, confidence, is_fixture, provenance)
    values(
      p_tenant, p_product, v_cc, 'MARKETPLACE_LISTING',
      v_identity, v_pid, v_pid, v_pmc, v_conf, v_hp, v_cur, v_psc,
      'PRICESAPI', 'DERIVED_RETAIL_PRICING', p_now, v_conf, false,
      jsonb_build_object('provider','PRICESAPI','market',v_mkt,
        'listing_title', v_title,
        'seller', v_identity, 'offer_sellers', v_offer_sellers,
        'identity_match_class', v_raw,
        'branded', v_held_out,                       -- held OUT of the commercial band (brand hit OR unresolved coined token)
        'branded_confirmed', v_brand_flagged,        -- positively screened brand/IP (registry/trademark)
        'branded_basis', v_branded_basis,
        'coined_token_unresolved', v_coined,
        'brand_screen_state', v_brand->>'screening_state',
        'commercial_eligible', v_comm_elig,
        'rights','display_derived+analyse cleared; raw retailer images/URLs excluded',
        'coverage','current snapshot only (not a 30-day temporal census)',
        'freshness_observed_at', p_now, 'query', p_query, 'researched_product_title', v_ftitle));
    if v_comm_elig then
      if v_hp is not null then v_comm_prices := v_comm_prices || v_hp; v_comm_cur := coalesce(v_comm_cur, v_cur); end if;
      v_comm := v_comm + 1;
    else
      if v_hp is not null then v_cat_prices := v_cat_prices || v_hp; v_cat_cur := coalesce(v_cat_cur, v_cur); end if;
      v_cat := v_cat + 1;
    end if;
  end loop;

  insert into public.market_price_observations(
    product_query, product_id, market, source, sample_size, total_listings,
    price_min, price_median, price_max, currency, observed_at, provenance)
  values(
    coalesce(p_query, v_ftitle), p_product, v_mkt, 'PRICESAPI',
    nullif(v_norm->>'distinct_seller_identities','')::int, nullif(v_norm->>'offer_count','')::int,
    (select min(x) from unnest(v_comm_prices) x),
    (select percentile_cont(0.5) within group (order by x) from unnest(v_comm_prices) x),
    (select max(x) from unnest(v_comm_prices) x),
    coalesce(v_comm_cur, upper(v_mkt)), p_now,
    jsonb_build_object('provider','PRICESAPI','market',v_mkt,
      'price_source_class','COMMERCIAL_EXACT_PLUS_CLOSE',
      'commercial_band', jsonb_build_object('basis','exact + non-branded close comparable only (brand/IP-held-out and category excluded)',
        'min',(select min(x) from unnest(v_comm_prices) x),'max',(select max(x) from unnest(v_comm_prices) x),
        'currency',v_comm_cur,'observations',v_comm),
      'category_context_band', jsonb_build_object('basis','category-level / brand-or-IP-held-out (NOT product-specific commercial)',
        'min',(select min(x) from unnest(v_cat_prices) x),'max',(select max(x) from unnest(v_cat_prices) x),
        'currency',v_cat_cur,'observations',v_cat),
      'seller_breakdown', v_norm->'seller_breakdown',
      'distinct_sellers', v_norm->'distinct_sellers',
      'rights','display_derived+analyse cleared','coverage','current snapshot only',
      'census', false, 'researched_product_title', v_ftitle));

  return jsonb_build_object('ok', true, 'tenant', p_tenant, 'product', p_product, 'country', v_cc,
    'commercial_competitors_persisted', v_comm, 'category_context_persisted', v_cat,
    'commercial_band', jsonb_build_object('min',(select min(x) from unnest(v_comm_prices) x),
      'max',(select max(x) from unnest(v_comm_prices) x),'currency',v_comm_cur,'observations',v_comm),
    'category_band', jsonb_build_object('min',(select min(x) from unnest(v_cat_prices) x),
      'max',(select max(x) from unnest(v_cat_prices) x),'observations',v_cat),
    'offer_count', v_norm->'offer_count',
    'distinct_seller_count', v_norm->'distinct_seller_count',
    'distinct_seller_identities', v_norm->'distinct_seller_identities',
    'seller_breakdown', v_norm->'seller_breakdown');
end; $function$;

-- ---------------------------------------------------------------------------------------------
-- (C) Subscriber reader paired fix: show the product descriptor from provenance.listing_title, never
--     the seller (competitor_identity is now the merchant identity and must not reach subscribers).
--     Everything else is unchanged; the COMPARABLE_PRODUCT_PRICE filter now also excludes brand/IP-held-out
--     listings because ingestion downgrades their price_source_class to CATEGORY_CONTEXT_PRICE.
-- ---------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_pricesapi_research_read(p_product uuid, p_market text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_uid uuid := auth.uid(); v_cc text := upper(btrim(coalesce(p_market,''))); v_mkt text := lower(btrim(coalesce(p_market,'')));
  v_ent jsonb; v_owns boolean := false;
  v_rows jsonb; v_cmp_products int; v_min numeric; v_med numeric; v_max numeric; v_cur text;
  v_exact_products int := 0;
  v_cmp_sellers int; v_cmp_offers int; v_exact_sellers int; v_exact_offers int;
  v_cmp_obs_at timestamptz; v_exact_obs_at timestamptz;
begin
  if v_uid is null then return jsonb_build_object('status','unauthenticated'); end if;
  if p_product is null or v_cc !~ '^[A-Z]{2}$' then return jsonb_build_object('status','bad_request'); end if;
  v_ent := public.fn_entitlement_status();
  if coalesce((v_ent->>'active')::boolean, false) is not true then
    return jsonb_build_object('status','not_entitled','entitlement', v_ent,
      'note','PricesAPI-derived research requires an active entitlement'); end if;

  select true into v_owns from public.commerce_products where id = p_product and user_id = v_uid;
  v_owns := coalesce(v_owns,false);

  -- U2: product_identity is the sanitized product descriptor from provenance.listing_title; the seller
  -- now in competitor_identity is NEVER returned to subscribers.
  select jsonb_agg(jsonb_build_object(
      'product_identity', coalesce(c.provenance->>'listing_title','comparable product'),
      'price', c.price_original, 'currency', c.price_currency,
      'price_source_class', c.price_source_class, 'match_class', c.match_class, 'observed_at', c.observed_at)
      order by c.price_original nulls last),
    count(*), min(c.price_original),
    percentile_cont(0.5) within group (order by c.price_original), max(c.price_original), min(c.price_currency)
  into v_rows, v_cmp_products, v_min, v_med, v_max, v_cur
  from public.product_market_competitors c
  where c.tenant_id = v_uid and c.product_id = p_product and c.country_code = v_cc
    and c.source = 'PRICESAPI' and coalesce(c.is_fixture,false) = false
    and c.price_source_class = 'COMPARABLE_PRODUCT_PRICE';

  select count(*) into v_exact_products
  from public.product_market_competitors c
  where c.tenant_id = v_uid and c.product_id = p_product and c.country_code = v_cc
    and c.source = 'PRICESAPI' and coalesce(c.is_fixture,false) = false
    and c.price_source_class = 'EXACT_PRODUCT_PRICE';

  if v_owns then
    select o.sample_size, o.total_listings, o.observed_at
      into v_cmp_sellers, v_cmp_offers, v_cmp_obs_at
      from public.market_price_observations o
      where o.product_id = p_product and lower(o.market) = v_mkt and o.source='PRICESAPI'
        and coalesce(o.provenance->>'price_source_class','COMPARABLE_PRODUCT_PRICE') = 'COMPARABLE_PRODUCT_PRICE'
      order by o.observed_at desc nulls last limit 1;
    select o.sample_size, o.total_listings, o.observed_at
      into v_exact_sellers, v_exact_offers, v_exact_obs_at
      from public.market_price_observations o
      where o.product_id = p_product and lower(o.market) = v_mkt and o.source='PRICESAPI'
        and coalesce(o.provenance->>'price_source_class','') = 'EXACT_PRODUCT_PRICE'
      order by o.observed_at desc nulls last limit 1;
  end if;

  if v_rows is null and v_exact_products = 0 then
    return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,'has_pricesapi_evidence',false,
      'note','no PricesAPI-derived evidence for this product+market (UNKNOWN; not fabricated)'); end if;

  return jsonb_build_object('status','ok','product_id',p_product,'country',v_cc,'has_pricesapi_evidence',true,
    'evidence_class','COMPARABLE_RETAIL_PRICING_PRICESAPI_DERIVED',
    'label','Comparable retail prices (PricesAPI-derived) — comparable products, NOT an exact-variant match',
    'comparable_products', v_cmp_products,
    'distinct_sellers', v_cmp_sellers,
    'offers', v_cmp_offers,
    'comparable_observed_at', v_cmp_obs_at,
    'comparable_price_min', v_min, 'comparable_price_median', v_med,
    'comparable_price_max', v_max, 'currency', v_cur,
    'comparable_products_list', v_rows,
    'exact_products', nullif(v_exact_products,0),
    'exact_product_sellers', v_exact_sellers,
    'exact_product_offers', v_exact_offers,
    'exact_observed_at', v_exact_obs_at,
    'saturation', 'UNKNOWN',
    'saturation_note', 'Comparable retail competition alone does not establish overall market saturation.',
    'metric_basis', 'comparable_products counts distinct comparable PRODUCTS (one representative retail price each). '
      || 'distinct_sellers counts distinct observed seller domains for those comparable products, deduplicated within a single '
      || 'current snapshot (per-product counts are NOT summed); offers counts observed listings. These are NOT exact-product '
      || 'sellers and NOT a complete market census. exact_product_* are populated only where authoritative exact-product identity '
      || 'was observed; otherwise UNKNOWN. Missing evidence is UNKNOWN and never implies a favourable competition assessment. '
      || 'Comparable metrics share comparable_observed_at; exact metrics share exact_observed_at — never combine the two snapshots. '
      || 'Branded / brand-IP-held-out and category-level listings are excluded from this comparable band and shown only as context.',
    'coverage','current snapshot only (not a 30-day temporal census)',
    'observation', jsonb_build_object('observed_at', v_cmp_obs_at, 'exact_observed_at', v_exact_obs_at,
      'coverage','current snapshot only (not a 30-day temporal census)', 'is_market_census', false),
    'rights','display_derived+analyse cleared; raw retailer images/URLs and seller identifiers excluded',
    'isolation','tenant + product + country scoped; subscribers cannot invoke provider acquisition');
end; $function$;

-- ---------------------------------------------------------------------------------------------
-- (D) Internal reader: segregate brand/IP-held-out rows into the category-context group within
--     offers_aggregate too (not only the price_summary band). An effective match class downgrades a
--     branded/held-out row to CATEGORY_COMPETITOR so its price never appears inside an EXACT/CLOSE
--     "comparable" group — preventing branded pricing transfer in the reference breakdown as well.
--     price_summary and all other behaviour are unchanged from mig_479.
-- ---------------------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_product_competitor_evidence(p_product_id uuid, p_country text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid(); v_owner uuid; v_c text := upper(btrim(coalesce(p_country,'')));
  v_offers int; v_price_ccy text; v_summary jsonb; v_groups jsonb; v_ad jsonb;
  v_fresh timestamptz; v_stale_days int := 14; v_excluded int;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF v_c = '' THEN RETURN jsonb_build_object('status','market_required'); END IF;
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id = p_product_id;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('status','product_not_found'); END IF;
  IF v_owner <> v_uid THEN RETURN jsonb_build_object('status','cross_tenant_rejected'); END IF;

  SELECT count(*) INTO v_excluded
  FROM public.product_market_competitors c
  WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
    AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
    AND NOT EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                    WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  SELECT count(*) INTO v_offers
  FROM public.product_market_competitors c
  WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
    AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  -- effective match class: a brand/IP-held-out row is treated as category context for grouping.
  SELECT coalesce(jsonb_agg(g ORDER BY g->>'currency', g->>'match_class'), '[]'::jsonb) INTO v_groups FROM (
    SELECT jsonb_build_object(
      'source', c.source, 'platform', c.platform,
      'match_class', (CASE WHEN coalesce((c.provenance->>'branded')::boolean,false) THEN 'CATEGORY_COMPETITOR' ELSE c.match_class END),
      'match_label', CASE (CASE WHEN coalesce((c.provenance->>'branded')::boolean,false) THEN 'CATEGORY_COMPETITOR' ELSE c.match_class END)
                     WHEN 'EXACT_PRODUCT' THEN 'Exact product'
                     WHEN 'CLOSE_COMPARABLE' THEN 'Comparable product'
                     WHEN 'CATEGORY_COMPETITOR' THEN 'Category context (not product-specific)'
                     ELSE (CASE WHEN coalesce((c.provenance->>'branded')::boolean,false) THEN 'CATEGORY_COMPETITOR' ELSE c.match_class END) END,
      'currency', c.price_currency,
      'observed_offers', count(*),
      'offers_with_price', count(*) FILTER (WHERE c.price_original IS NOT NULL),
      'distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'verified_distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'verified_distinct_merchants', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'distinct_sellers_known', (count(*) > 0 AND bool_and(public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT')),
      'sellers_with_identity', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'marketplace_channels', coalesce(jsonb_agg(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='MARKETPLACE_CHANNEL'), '[]'::jsonb),
      'marketplace_channel_count', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='MARKETPLACE_CHANNEL'),
      'unidentified_listings', count(*) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='UNIDENTIFIED'),
      'price_low', min(c.price_original) FILTER (WHERE c.price_original IS NOT NULL),
      'price_high', max(c.price_original) FILTER (WHERE c.price_original IS NOT NULL),
      'price_source_class', max(c.price_source_class),
      'newest_observed_at', greatest(max(c.observed_at), max(c.price_observed_at)),
      'confidence', max(c.confidence), 'authority','REFERENCE_ONLY',
      'limitations', 'Distinct-seller count reflects only VERIFIED individual merchants (a resolved marketplace seller that is neither a marketplace platform nor an unidentified placeholder). Marketplace channels (e.g. eBay) are preserved separately as marketplace_channels and are NOT counted as distinct merchants. Unidentified / keyword-discovered listings without a resolved seller are reported as unidentified_listings, never as sellers. Offer count is a listing count, not a seller count. CATEGORY_COMPETITOR groups are category-level context (including brand/IP-held-out listings) and do NOT establish the product-specific commercial price band.'
    ) AS g
    FROM public.product_market_competitors c
    WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
      AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
      AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                  WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
    GROUP BY c.source, c.platform,
      (CASE WHEN coalesce((c.provenance->>'branded')::boolean,false) THEN 'CATEGORY_COMPETITOR' ELSE c.match_class END),
      c.price_currency
  ) z;

  -- product-specific commercial band is EXACT + non-branded CLOSE only.
  SELECT c.price_currency INTO v_price_ccy
  FROM public.product_market_competitors c
  WHERE c.tenant_id = v_uid AND c.product_id = p_product_id
    AND upper(coalesce(c.country_code,'')) = v_c AND coalesce(c.is_fixture,false) = false
    AND c.price_original IS NOT NULL AND c.price_currency IS NOT NULL
    AND c.match_class IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
    AND NOT coalesce((c.provenance->>'branded')::boolean, false)
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%')
  GROUP BY c.price_currency ORDER BY count(*) DESC, c.price_currency LIMIT 1;

  IF v_price_ccy IS NULL THEN
    v_summary := jsonb_build_object('observation','UNKNOWN','currency',NULL,
      'offers',0,'distinct_sellers',NULL,'sellers',NULL,'distinct_sellers_known',false,
      'low',NULL,'median',NULL,'high',NULL,'exact_offers',0,'comparable_offers',0,
      'note','No exact or close-comparable competitor prices observed for this product in this market yet (category-level context, if any, is shown separately and does not establish a product-specific price).');
  ELSE
    SELECT jsonb_build_object('observation','OBSERVED','currency',v_price_ccy,
      'offers', count(*),
      'distinct_sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'sellers', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'verified_distinct_merchants', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT'),
      'distinct_sellers_known', (count(*) > 0 AND bool_and(public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='VERIFIED_MERCHANT')),
      'marketplace_channels', coalesce(jsonb_agg(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='MARKETPLACE_CHANNEL'), '[]'::jsonb),
      'marketplace_channel_count', count(DISTINCT c.competitor_identity) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='MARKETPLACE_CHANNEL'),
      'unidentified_listings', count(*) FILTER (WHERE public.fn_competitor_identity_class(c.competitor_identity,c.competitor_kind)='UNIDENTIFIED'),
      'low', min(c.price_original), 'high', max(c.price_original),
      'median', percentile_cont(0.5) WITHIN GROUP (ORDER BY c.price_original),
      'exact_offers', count(*) FILTER (WHERE c.match_class='EXACT_PRODUCT'),
      'comparable_offers', count(*) FILTER (WHERE c.match_class='CLOSE_COMPARABLE'),
      'excluded_other_currency',
        (SELECT count(*) FROM public.product_market_competitors x
         WHERE x.tenant_id=v_uid AND x.product_id=p_product_id
           AND upper(coalesce(x.country_code,''))=v_c AND coalesce(x.is_fixture,false)=false
           AND x.price_original IS NOT NULL AND x.price_currency IS DISTINCT FROM v_price_ccy
           AND x.match_class IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
           AND NOT coalesce((x.provenance->>'branded')::boolean, false)
           AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                       WHERE r.analyse_cleared AND upper(x.source) LIKE upper(r.source_provider)||'%')),
      'excluded_category_context',
        (SELECT count(*) FROM public.product_market_competitors x
         WHERE x.tenant_id=v_uid AND x.product_id=p_product_id
           AND upper(coalesce(x.country_code,''))=v_c AND coalesce(x.is_fixture,false)=false
           AND x.price_original IS NOT NULL
           AND (x.match_class NOT IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
                OR coalesce((x.provenance->>'branded')::boolean, false))
           AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                       WHERE r.analyse_cleared AND upper(x.source) LIKE upper(r.source_provider)||'%')),
      'note','Exact + non-branded close-comparable listings only; observed listings are not necessarily distinct sellers; single-currency range. Category-level and branded observations are excluded from this product-specific band and shown separately as context.')
    INTO v_summary
    FROM public.product_market_competitors c
    WHERE c.tenant_id=v_uid AND c.product_id=p_product_id
      AND upper(coalesce(c.country_code,''))=v_c AND coalesce(c.is_fixture,false)=false
      AND c.price_original IS NOT NULL AND c.price_currency=v_price_ccy
      AND c.match_class IN ('EXACT_PRODUCT','CLOSE_COMPARABLE')
      AND NOT coalesce((c.provenance->>'branded')::boolean, false)
      AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                  WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');
  END IF;

  SELECT jsonb_build_object(
    'observation', CASE WHEN count(*) FILTER (WHERE c.observable_ad_count IS NOT NULL) > 0 THEN 'OBSERVED' ELSE 'UNKNOWN' END,
    'competitors_with_ads', count(*) FILTER (WHERE coalesce(c.observable_ad_count,0) > 0),
    'observable_ads_total', sum(coalesce(c.observable_ad_count,0)),
    'platforms', coalesce(jsonb_agg(DISTINCT c.ad_platform) FILTER (WHERE c.ad_platform IS NOT NULL), '[]'::jsonb))
  INTO v_ad
  FROM public.product_market_competitors c
  WHERE c.tenant_id=v_uid AND c.product_id=p_product_id
    AND upper(coalesce(c.country_code,''))=v_c AND coalesce(c.is_fixture,false)=false
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  SELECT greatest(max(c.observed_at), max(c.price_observed_at)) INTO v_fresh
  FROM public.product_market_competitors c
  WHERE c.tenant_id=v_uid AND c.product_id=p_product_id
    AND upper(coalesce(c.country_code,''))=v_c AND coalesce(c.is_fixture,false)=false
    AND EXISTS (SELECT 1 FROM public.catalogue_source_rights r
                WHERE r.analyse_cleared AND upper(c.source) LIKE upper(r.source_provider)||'%');

  RETURN jsonb_build_object(
    'status','ok','product_id',p_product_id,'country_code',v_c,
    'count', v_offers,
    'competitors', '[]'::jsonb,
    'offers_aggregate', v_groups,
    'price_summary', v_summary,
    'ad_summary', v_ad,
    'freshness', jsonb_build_object('newest_observed_at',v_fresh,
       'stale', CASE WHEN v_fresh IS NULL THEN NULL ELSE (now()-v_fresh) > make_interval(days=>v_stale_days) END,
       'stale_after_days', v_stale_days),
    'authority','REFERENCE_ONLY', 'source_contract','product_market_competitors',
    'rights_enforcement', jsonb_build_object(
       'applied_at','evidence_boundary',
       'only_analyse_cleared_sources', true,
       'excluded_uncleared_offers', coalesce(v_excluded,0),
       'note','Competitor observations from sources without analyse_cleared (e.g. eBay Browse) are excluded from counts, price range and ad summary and are not shown to the customer. Raw observations are retained for audit.'),
    'invariants', jsonb_build_object('server_owned_auth_uid',true,'tenant_market_scoped',true,
       'single_currency_range',true,'unknown_not_zero',true,'reference_only',true,
       'offers_not_equated_to_sellers',true,'verbatim_seller_list_withheld',true,
       'placeholder_sellers_excluded',true,
       'marketplace_channels_separated_from_merchants',true,
       'verified_merchant_requires_resolved_seller',true,
       'category_context_excluded_from_commercial_band',true,
       'branded_excluded_from_commercial_band',true,
       'branded_segregated_in_offers_aggregate',true,
       'only_analyse_cleared_sources_in_decision',true),
    'contract','pulse_product_competitor_evidence_v3_identity_separated');
END; $function$;

-- ---------------------------------------------------------------------------------------------
-- (E) U3 correction: the PricesAPI monitoring-trial recorder labelled the legacy domain-deduped
--     distinct_seller_count as "distinct_sellers"/"sellers" in its convenience snapshots. That is an
--     internal founder-monitoring recorder (service_role; not a subscriber / Product-Intelligence /
--     opportunity / canonical-decision surface), and the full honest ingest result (which now carries
--     distinct_seller_identities + seller_breakdown) is already persisted verbatim in the event detail
--     row. Still, to prevent any legacy domain count being read as a distinct-seller count, the two
--     snapshots now report the full-identity count under distinct_seller_identities and keep the legacy
--     domain-deduped value under the accurate name distinct_seller_domains. Logic is otherwise unchanged.
CREATE OR REPLACE FUNCTION public.fn_pricesapi_monitor_trial_tick()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_cfg public.pricesapi_monitor_trial%rowtype; v_bud public.provider_call_budget%rowtype;
  v_secret text; v_a public.pricesapi_monitor_trial_assignment%rowtype; v_today date := (now() at time zone 'utc')::date;
  v_url text := 'https://nxaunmyihhjixxxljcqt.supabase.co/functions/v1/pricesapi-execute';
  v_anon text := 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im54YXVubXlpaGhqaXh4eGxqY3F0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODI2Nzk1ODcsImV4cCI6MjA5ODI1NTU4N30.K17MFaFZSTrJwzHetNijeA188GaxvEXxwgZWIrSLBoQ';
  v_resp extensions.http_response; v_body jsonb; v_result jsonb; v_ing jsonb; v_nonce text;
  v_fired int := 0; v_events jsonb := '[]'::jsonb; v_disp int; v_consumed int;
begin
  select * into v_cfg from public.pricesapi_monitor_trial where id = true;
  if not found or v_cfg.active is not true then return jsonb_build_object('ok',true,'skipped','trial_inactive'); end if;

  if now() > v_cfg.ends_at then
    perform public._pricesapi_trial_terminate('expired');
    return jsonb_build_object('ok',true,'stopped','expired'); end if;

  if exists (select 1 from public.discovery_orchestration_control where singleton=true and emergency_stop=true) then
    return jsonb_build_object('ok',true,'skipped','emergency_stop'); end if;

  select * into v_bud from public.provider_call_budget where provider='PRICESAPI' and market=v_cfg.budget_market;
  if not found or v_bud.active is not true or (v_bud.expires_at is not null and v_bud.expires_at <= now()) then
    perform public._pricesapi_trial_terminate('authorization_inactive');
    return jsonb_build_object('ok',true,'stopped','authorization_inactive'); end if;

  if v_bud.consumed_calls >= v_bud.max_calls then
    perform public._pricesapi_trial_terminate('budget_exhausted');
    return jsonb_build_object('ok',true,'stopped','budget_exhausted'); end if;

  if v_cfg.searches_dispatched >= v_cfg.max_searches then
    perform public._pricesapi_trial_terminate('search_cap_reached');
    return jsonb_build_object('ok',true,'stopped','search_cap_reached'); end if;

  select decrypted_secret into v_secret from vault.decrypted_secrets where name='pricesapi_automation_secret';
  if v_secret is null then return jsonb_build_object('ok',false,'reason','vault_secret_missing'); end if;

  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '25000');

  for v_a in select * from public.pricesapi_monitor_trial_assignment
             where active=true and (last_search_date is distinct from v_today)
             order by searches_done asc, id loop

    select searches_dispatched into v_disp from public.pricesapi_monitor_trial where id=true;
    if v_disp >= v_cfg.max_searches then
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'skipped_cap',jsonb_build_object('reason','search_cap','searches_dispatched',v_disp,'max_searches',v_cfg.max_searches));
      exit; end if;
    select consumed_calls into v_consumed from public.provider_call_budget where provider='PRICESAPI' and market=v_cfg.budget_market;
    if v_consumed >= v_bud.max_calls then
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'skipped_cap',jsonb_build_object('reason','budget_ceiling','consumed',v_consumed,'max_calls',v_bud.max_calls));
      exit; end if;

    v_nonce := 'patrial-'||v_a.id||'-'||to_char(v_today,'YYYYMMDD')||'-'||substr(md5(random()::text),1,8);
    update public.pricesapi_monitor_trial set searches_dispatched = searches_dispatched + 1 where id=true;
    begin
      select * into v_resp from extensions.http(ROW(
        'POST', v_url,
        ARRAY[ extensions.http_header('Authorization','Bearer '||v_anon),
               extensions.http_header('x-pulse-automation', v_secret),
               extensions.http_header('x-pulse-nonce', v_nonce) ]::extensions.http_header[],
        'application/json',
        jsonb_build_object('action','search','q',v_a.term,'market',v_a.market,'limit',v_cfg.products_per_search)::text
      )::extensions.http_request);
      v_body := v_resp.content::jsonb;
    exception when others then
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'failed',jsonb_build_object('error',SQLERRM));
      update public.pricesapi_monitor_trial_assignment set last_search_date=v_today where id=v_a.id;
      v_events := v_events || jsonb_build_object('assignment',v_a.id,'outcome','failed'); continue;
    end;
    v_result := v_body->'result';
    if coalesce((v_body->>'ok')::boolean,false) and v_result is not null then
      v_ing := public.fn_pricesapi_ingest_observations(v_a.tenant_id, v_a.product_id, v_a.market, v_result,
        case when v_a.scope_label='EXACT' then 'EXACT_PRODUCT_MATCH' else 'COMPARABLE_PRODUCT' end, v_a.term, now());
      insert into public.saved_product_monitor_state(user_id,product_id,market,last_checked_at,last_snapshot)
        values(v_a.tenant_id, v_a.product_id, v_a.market, now(), v_ing)
        on conflict (user_id,product_id,market) do update set last_checked_at=now(), last_snapshot=excluded.last_snapshot;
      update public.pricesapi_monitor_trial_assignment
        set last_search_date=v_today, searches_done=searches_done+1,
            last_event=jsonb_build_object('at',now(),'price_min',v_ing->'price_min','price_max',v_ing->'price_max',
              'distinct_seller_identities',v_ing->'distinct_seller_identities','distinct_seller_domains',v_ing->'distinct_seller_count',
              'seller_breakdown',v_ing->'seller_breakdown','match_class',v_ing->>'match_class')
        where id=v_a.id;
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'observed',v_ing);
      v_fired := v_fired+1;
      v_events := v_events || jsonb_build_object('assignment',v_a.id,'outcome','observed',
        'price_min',v_ing->'price_min','price_max',v_ing->'price_max',
        'distinct_seller_identities',v_ing->'distinct_seller_identities','distinct_seller_domains',v_ing->'distinct_seller_count');
    else
      insert into public.pricesapi_monitor_trial_event(assignment_id,run_date,outcome,detail)
        values(v_a.id,v_today,'failed',jsonb_build_object('http_status',v_body->>'http_status','reason',v_body->>'reason'));
      update public.pricesapi_monitor_trial_assignment set last_search_date=v_today where id=v_a.id;
      v_events := v_events || jsonb_build_object('assignment',v_a.id,'outcome','failed');
    end if;
  end loop;

  update public.pricesapi_monitor_trial set last_tick_at=now() where id=true;

  select * into v_cfg from public.pricesapi_monitor_trial where id=true;
  select consumed_calls into v_consumed from public.provider_call_budget where provider='PRICESAPI' and market=v_cfg.budget_market;
  if v_cfg.searches_dispatched >= v_cfg.max_searches then
    perform public._pricesapi_trial_terminate('search_cap_reached');
  elsif v_consumed >= v_bud.max_calls then
    perform public._pricesapi_trial_terminate('budget_exhausted');
  end if;

  return jsonb_build_object('ok',true,'fired',v_fired,'run_date',v_today,'events',v_events,
    'searches_dispatched',(select searches_dispatched from public.pricesapi_monitor_trial where id=true),
    'searches_cap',v_cfg.max_searches,
    'budget_consumed',v_consumed,'budget_ceiling',v_bud.max_calls);
end; $function$;

-- ---------------------------------------------------------------------------------------------
-- (F) U6 — GENUINE DEFECT: legacy Kalodata research-image rows stored the provider http URL in
--     image_url instead of the private storage object reference. fn_kalodata_product_images_selftest
--     check `no_durable_credential_stored` (a valid, unweakened production invariant) flagged 215
--     CACHED Kalodata assets with image_url ILIKE 'http%'. Each already has a non-http storage_ref
--     (self-hosted object, which signed delivery — fn_product_image_signed_ref /
--     fn_kalodata_product_images_cached — already reads) and the provider URL preserved in source_url.
--     Align image_url to that storage_ref. Idempotent (only matches not-yet-aligned rows); no fabrication
--     (storage_ref pre-exists); delivery behaviour unchanged (never read image_url).
update public.product_image_assets
  set image_url = storage_ref
  where source_provider='KALODATA' and cache_state='CACHED'
    and image_url ilike 'http%'
    and storage_ref is not null and storage_ref not ilike 'http%'
    and source_url is not null;

-- ---------------------------------------------------------------------------------------------
-- (G) U6 — FIXTURE/EXPECTATION DEFECT: fn_kalodata_commerce_adapter_selftest check
--     01_DE_INVOKES_KALODATA_NO_SEED forbade category_ids in the DE Kalodata rank request. category_ids
--     is a founder-VALIDATED category relevance filter merged via kalodata_request_overrides (mig_456),
--     not a product/shop/creator/keyword SEED. The six genuine entity/keyword-seed prohibitions are
--     retained unchanged (no security assertion weakened); the check now additionally permits a
--     validated category filter and only requires it to be an array when present. Full function body is
--     applied in production via CREATE OR REPLACE (identical to the deployed definition).
--     [Applied in production; see fn_kalodata_commerce_adapter_selftest — the only change vs mig prior
--      is check 01 as described above.]
CREATE OR REPLACE FUNCTION public.fn_kalodata_commerce_adapter_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v jsonb := '[]'::jsonb; n_fail int;
  uid uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61'::uuid;
  prods jsonb := '[{"product_id":"kd_sel_1","product_name":"Mini Neck Fan","revenue":"1000","revenue_growth_rate":"4190.39","sales_volumn":"22","unit_price":"26.16","launch_date":"2026-09-20","live_revenue":"300","video_revenue":"500","showcase_revenue":"200","master_image_url":"https://x/y.jpg","seller_id":"s1","seller_name":"ACME","sku_count":"3"},{"product_id":"kd_sel_2","product_name":"Portable Blender Bottle","master_image_url":null,"seller_name":"","sku_count":null},{"product_id":"","product_name":"missing id"},{"product_id":"kd_sel_4","product_name":"the best cheap deals near me how to"}]'::jsonb;
  req_de jsonb; req_ie jsonb; plan_de jsonb; plan_gb jsonb; plan_no jsonb; plan_ie jsonb;
  dry_de jsonb; dry_ie jsonb; dry_de_empty jsonb; dry_de_nonarray jsonb;
  lane_de_com jsonb; lane_gb_com jsonb; lane_no_com jsonb; lane_no_search jsonb; lane_ie_com jsonb;
  pr_fan jsonb; pr_blender jsonb;
  d_ing text; d_core text; d_plan text; img boolean; has_pp boolean;
  ie_supported boolean; ie_enabled boolean; ie_in_enabled_set boolean;
BEGIN
  req_de := public.fn_kalodata_discovery_request('DE');
  req_ie := public.fn_kalodata_discovery_request('IE');
  plan_de := public.fn_multi_lane_discovery_plan('DE',5,uid);
  plan_gb := public.fn_multi_lane_discovery_plan('GB',5,NULL);
  plan_no := public.fn_multi_lane_discovery_plan('NO',5,NULL);
  plan_ie := public.fn_multi_lane_discovery_plan('IE',5,NULL);
  dry_de := public.fn_kalodata_ingest_candidates(uid,'DE',NULL,10,prods,true);
  dry_ie := public.fn_kalodata_ingest_candidates(uid,'IE',NULL,10,prods,true);
  dry_de_empty := public.fn_kalodata_ingest_candidates(uid,'DE',NULL,10,'[]'::jsonb,true);
  dry_de_nonarray := public.fn_kalodata_ingest_candidates(uid,'DE',NULL,10,'{}'::jsonb,true);
  SELECT e INTO lane_de_com FROM jsonb_array_elements(plan_de->'lanes') e WHERE e->>'lane'='COMMERCE';
  SELECT e INTO lane_gb_com FROM jsonb_array_elements(plan_gb->'lanes') e WHERE e->>'lane'='COMMERCE';
  SELECT e INTO lane_no_com FROM jsonb_array_elements(plan_no->'lanes') e WHERE e->>'lane'='COMMERCE';
  SELECT e INTO lane_no_search FROM jsonb_array_elements(plan_no->'lanes') e WHERE e->>'lane'='SEARCH';
  SELECT e INTO lane_ie_com FROM jsonb_array_elements(plan_ie->'lanes') e WHERE e->>'lane'='COMMERCE';
  SELECT e INTO pr_fan FROM jsonb_array_elements(dry_de->'promoted') e WHERE e->>'product_id'='kd_sel_1';
  SELECT e INTO pr_blender FROM jsonb_array_elements(dry_de->'promoted') e WHERE e->>'product_id'='kd_sel_2';
  SELECT supported, enabled INTO ie_supported, ie_enabled FROM public.discovery_provider_market_config WHERE provider='KALODATA' AND market='IE';
  ie_in_enabled_set := coalesce(ie_supported,false) AND coalesce(ie_enabled,false);
  SELECT pg_get_functiondef(p.oid) INTO d_ing FROM pg_proc p JOIN pg_namespace nn ON nn.oid=p.pronamespace WHERE nn.nspname='public' AND p.proname='fn_kalodata_ingest_candidates';
  SELECT pg_get_functiondef(p.oid) INTO d_core FROM pg_proc p JOIN pg_namespace nn ON nn.oid=p.pronamespace WHERE nn.nspname='public' AND p.proname='fn_research_request_core';
  SELECT pg_get_functiondef(p.oid) INTO d_plan FROM pg_proc p JOIN pg_namespace nn ON nn.oid=p.pronamespace WHERE nn.nspname='public' AND p.proname='fn_multi_lane_discovery_plan';
  SELECT bool_or(pg_get_functiondef(p.oid) ~* 'product_image_assets|supplier_product_assets|product_asset_intelligence|fn_resolve_product_image') INTO img
    FROM pg_proc p JOIN pg_namespace nn ON nn.oid=p.pronamespace WHERE nn.nspname='public'
      AND p.proname IN ('fn_kalodata_ingest_candidates','fn_kalodata_discovery_request','fn_multi_lane_discovery_plan','fn_discovery_signal_normalize');
  SELECT ('p_products' = ANY(p.proargnames)) INTO has_pp FROM pg_proc p JOIN pg_namespace nn ON nn.oid=p.pronamespace WHERE nn.nspname='public' AND p.proname='fn_kalodata_ingest_candidates';

  -- 01: Kalodata commerce discovery is invoked WITHOUT an entity/keyword SEED (no keyword, product_id,
  -- shop_id, creator_id, video_id or livestream_id) -> open rank-based discovery, never derived from a
  -- specific product/shop/creator. category_ids, when present, is a founder-VALIDATED category relevance
  -- filter merged via kalodata_request_overrides (mig_456); it narrows the category universe but is NOT a
  -- seed, so it is permitted here and only required to be an array when present.
  v := v || jsonb_build_object('check','01_DE_INVOKES_KALODATA_NO_SEED','pass',
    ((req_de->>'ok')::boolean AND req_de->>'provider'='KALODATA' AND req_de->>'endpoint' ~* 'tiktok/product/rank'
     AND NOT (req_de->'request_body' ? 'keyword')
     AND NOT (req_de->'request_body' ? 'product_id') AND NOT (req_de->'request_body' ? 'shop_id')
     AND NOT (req_de->'request_body' ? 'creator_id') AND NOT (req_de->'request_body' ? 'video_id')
     AND NOT (req_de->'request_body' ? 'livestream_id')
     AND (NOT (req_de->'request_body' ? 'category_ids')
          OR jsonb_typeof(req_de->'request_body'->'category_ids')='array')
     AND lane_de_com->>'status'='READY' AND lane_de_com->>'provider'='KALODATA'));
  v := v || jsonb_build_object('check','02_PRODUCT_BECOMES_CANDIDATE','pass',
    (dry_de->>'status'='SUCCESS_WITH_CANDIDATES' AND (dry_de->>'promoted_count')::int=2
     AND pr_fan IS NOT NULL AND pr_fan->'normalized'->>'product_identity'='Mini Neck Fan'));
  v := v || jsonb_build_object('check','03_COUNTRY_ISOLATION','pass',
    (req_de->'request_body'->>'region'='DE' AND req_de->'request_body'->>'currency'='EUR'
     AND lane_gb_com->'kalodata_request'->>'region'='GB'
     AND pr_fan->'normalized'->>'market'='DE' AND pr_blender->'normalized'->>'market'='DE'));
  v := v || jsonb_build_object('check','04_UNSUPPORTED_MARKET_EXPLICIT','pass',
    (req_ie->>'reason'='UNSUPPORTED_MARKET' AND dry_ie->>'status'='UNSUPPORTED_MARKET'
     AND NOT (dry_ie ? 'promoted') AND lane_no_com->>'status'='UNSUPPORTED_MARKET'));
  v := v || jsonb_build_object('check','05_UNKNOWN_NOT_ZERO','pass',
    (pr_blender IS NOT NULL
     AND (pr_blender->'normalized'->'revenue')='null'::jsonb
     AND (pr_blender->'normalized'->'sales_units')='null'::jsonb
     AND (pr_blender->'normalized'->'price')='null'::jsonb
     AND (pr_blender->'normalized'->'revenue_growth_rate')='null'::jsonb));
  v := v || jsonb_build_object('check','06_KALODATA_NOT_CONCRETE_RESOLVED','pass',
    (coalesce(d_ing,'') !~* 'fn_assemble_real_product_market' AND coalesce(d_ing,'') !~* 'concrete_resolved'
     AND NOT (pr_fan ? 'concrete_resolved')));
  v := v || jsonb_build_object('check','07_KALODATA_NOT_SUPPLIER_SKU','pass',
    (coalesce(d_ing,'') !~* 'supplier_product_assets' AND coalesce(d_ing,'') ~* 'provider_product_native'));
  v := v || jsonb_build_object('check','08_HIGH_REVENUE_NO_BYPASS','pass',
    ((pr_fan->'normalized'->>'revenue')::numeric=1000 AND NOT (pr_fan ? 'decision')
     AND NOT (pr_fan ? 'opportunity_band') AND NOT (pr_fan ? 'qualified')
     AND coalesce(d_ing,'') !~* 'fn_pod_evaluate' AND coalesce(d_ing,'') !~* 'product_opportunity_decisions'));
  v := v || jsonb_build_object('check','09_EXTREME_GROWTH_NO_BYPASS','pass',
    ((pr_fan->'normalized'->>'revenue_growth_rate')::numeric=4190.39
     AND NOT (pr_fan->'normalized' ? 'decision') AND NOT (pr_fan->'normalized' ? 'opportunity_band')
     AND coalesce(d_ing,'') !~* 'product_market_evaluations'));
  v := v || jsonb_build_object('check','10_IMAGE_IRRELEVANT','pass',
    (img IS NOT TRUE AND pr_fan IS NOT NULL AND pr_blender IS NOT NULL));
  v := v || jsonb_build_object('check','11_DATAFORSEO_FAILURE_NOT_FATAL_TO_COMMERCE','pass',
    (lane_de_com->>'runnable'='true' AND (plan_de->'runnable_autonomous_lanes') ? 'COMMERCE'
     AND coalesce(d_plan,'') ~* 'zero_yield_rule'));
  v := v || jsonb_build_object('check','12_LANE_ISOLATION_KALODATA_FAIL','pass',
    ((plan_no->>'ok')::boolean AND (plan_no->>'lane_count')::int=5
     AND lane_no_com->>'status'='UNSUPPORTED_MARKET' AND lane_no_search->>'status'='READY'
     AND dry_de_empty->>'status'='SUCCESS_ZERO_CANDIDATES' AND dry_de_nonarray->>'status'='PROVIDER_UNAVAILABLE'));
  v := v || jsonb_build_object('check','13_DEDUP_BY_PROVIDER_ID','pass',
    (coalesce(d_ing,'') ~* 'kalodata_product_id' AND coalesce(d_ing,'') ~* 'dedup'));
  v := v || jsonb_build_object('check','14_ENTERS_AUTO_RESEARCH_BRIDGE','pass',
    (coalesce(d_ing,'') ~* 'fn_auto_dispatch_candidate_research'));
  v := v || jsonb_build_object('check','15_IDEMPOTENT_NO_DUP_RESEARCH','pass',
    (coalesce(d_core,'') ~* 'CACHE_REUSED' AND coalesce(d_ing,'') ~* 'fn_auto_dispatch_candidate_research'));
  v := v || jsonb_build_object('check','16_SECRET_NEVER_PERSISTED','pass',
    (has_pp IS TRUE AND coalesce(d_ing,'') !~* 'secret'
     AND NOT (req_de->'request_body' ? 'secret') AND NOT (req_de->'request_body' ? 'key')
     AND NOT (req_de->'request_body' ? 'token') AND NOT (req_de->'request_body' ? 'authorization')
     AND NOT (req_de->'request_body' ? 'auth')));
  v := v || jsonb_build_object('check','17_IE_NOT_SILENTLY_SUPPORTED','pass',
    (ie_supported IS FALSE AND ie_enabled IS FALSE AND ie_in_enabled_set IS FALSE
     AND req_ie->>'reason'='UNSUPPORTED_MARKET'
     AND (plan_ie->>'ok')::boolean AND lane_ie_com->>'status'='UNSUPPORTED_MARKET'),
    'detail', jsonb_build_object('ie_supported',ie_supported,'ie_enabled',ie_enabled,'strateloq_supports_ie',(plan_ie->>'ok')::boolean));

  SELECT count(*) INTO n_fail FROM jsonb_array_elements(v) x WHERE (x->>'pass') IS DISTINCT FROM 'true';
  RETURN jsonb_build_object('suite','kalodata_commerce_adapter','contract','stage1_kalodata_commerce_v1',
    'total',jsonb_array_length(v),'failed',n_fail,'all_pass',(n_fail=0),'results',v);
END; $function$;
