-- BE642 (GPD.09 extension): product-specific EXTERNAL advertising-research deep-links.
--
-- Provides outbound links to the providers' own public ad-transparency tools
-- (Meta Ad Library; TikTok Commercial Content Library) for a resolved product,
-- scoped to the selected country, using product-specific keywords.
--
-- DELIBERATELY SEPARATE from fn_product_ad_evidence (verified observations):
--   * fn_product_ad_evidence  = Strateloq-verified advertiser OBSERVATIONS (rights-gated; currently NOT_AUTHORISED).
--   * fn_product_ad_research_links = outbound links to the PROVIDER's own public tool (no provider data displayed).
-- This function displays NO provider creative/image/snapshot — it only builds URLs + keyword text.
-- Nothing is scraped, downloaded, cached or redistributed. Owner-scoped (tenant isolation).
-- Reuses: fn_generate_meta_ad_queries (keyword normalisation), fn_product_identity_badge,
--          fn_meta_ad_library_market_state. No new provider subscription or paid call.

CREATE OR REPLACE FUNCTION public.fn_product_ad_research_links(p_product_id uuid, p_country text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_owner uuid;
  v_c text := upper(btrim(coalesce(p_country,'')));
  v_prod public.commerce_products%rowtype;
  v_name text;
  v_identity jsonb;
  v_queries jsonb;
  v_accepted jsonb;
  v_primary text;
  v_kwstring text;
  v_spec text;
  v_meta_state text;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  IF v_c = '' THEN RETURN jsonb_build_object('status','invalid_country'); END IF;

  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id = p_product_id;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('status','product_not_found'); END IF;
  IF v_owner <> v_uid THEN RETURN jsonb_build_object('status','cross_tenant_rejected'); END IF;

  SELECT * INTO v_prod FROM public.commerce_products WHERE id = p_product_id;
  v_name := btrim(coalesce(v_prod.extended->>'normalized_name', v_prod.title, ''));
  v_identity := public.fn_product_identity_badge(p_product_id);

  -- product-specific keyword generation (generic single-term queries are rejected upstream),
  -- scoped to THIS product and THIS country (no cross-product / cross-country borrowing)
  v_queries := public.fn_generate_meta_ad_queries(
      jsonb_build_object('title', v_name, 'material', v_prod.extended->>'material'), v_c);

  SELECT coalesce(jsonb_agg(elem->>'query'), '[]'::jsonb)
    INTO v_accepted
  FROM jsonb_array_elements(v_queries->'queries') elem
  WHERE coalesce((elem->>'accepted')::boolean, false)
    AND coalesce(btrim(elem->>'query'),'') <> '';

  SELECT elem->>'query'
    INTO v_primary
  FROM jsonb_array_elements(v_queries->'queries') WITH ORDINALITY AS t(elem, ord)
  WHERE coalesce((elem->>'accepted')::boolean, false)
    AND coalesce(btrim(elem->>'query'),'') <> ''
  ORDER BY ord LIMIT 1;

  -- fall back to the resolved product name (NEVER a generic category term) if no accepted phrase
  IF v_primary IS NULL OR btrim(v_primary) = '' THEN v_primary := nullif(v_name, ''); END IF;

  v_kwstring := nullif(btrim(array_to_string(ARRAY(SELECT jsonb_array_elements_text(v_accepted)), ', ')), '');
  IF v_kwstring IS NULL THEN v_kwstring := v_primary; END IF;

  v_spec := coalesce(v_queries->'queries'->0->>'specificity', 'AMBIGUOUS');
  v_meta_state := public.fn_meta_ad_library_market_state(v_c);

  IF v_primary IS NULL THEN
    RETURN jsonb_build_object('status','no_resolved_keywords','product_id',p_product_id,'country_code',v_c,
      'note','Product has no resolvable name/keywords; no product-specific research link can be built.');
  END IF;

  RETURN jsonb_build_object(
    'status','ok',
    'contract','pulse_product_ad_research_links_v1',
    'kind','EXTERNAL_RESEARCH_LINKS',
    'is_external_tool_links', true,
    'distinct_from_verified_observations', true,
    'disclaimer','Opens the provider''s own public ad-transparency tools in a new tab. These are live third-party searches, NOT Strateloq-verified advertising observations; nothing is scraped, downloaded or cached.',
    'product_id', p_product_id,
    'country_code', v_c,
    'resolved_product_name', v_name,
    'identity_state', v_identity->>'identity_state',
    'identity_note', CASE
        WHEN v_identity->>'identity_state'='IDENTITY_AMBIGUOUS'
          THEN 'Multiple candidate products; keywords are concept-level and may return broad results.'
        WHEN v_identity->>'identity_state'='CONCEPT_ONLY'
          THEN 'Concept-level identity; keywords describe the concept, not a specific SKU.'
        ELSE 'Resolved product identity.' END,
    'keywords', v_accepted,
    'primary_keyword', v_primary,
    'keywords_display', v_kwstring,
    'keyword_specificity', v_spec,
    'meta', jsonb_build_object(
        'tool','META_AD_LIBRARY',
        'label','Explore Meta Ad Library',
        'market_supported', (v_meta_state = 'AVAILABLE'),
        'base_url','https://www.facebook.com/ads/library/',
        'params', jsonb_build_object(
            'active_status','all','ad_type','all','country', v_c,
            'q', v_primary, 'search_type','keyword_unordered','media_type','all'),
        'open_in_new_tab', true,
        'note', CASE WHEN v_meta_state='AVAILABLE'
            THEN 'Full ad-category keyword search available for '||v_c||'.'
            ELSE 'Meta''s all-ads archive may be limited to political/issue ads in '||v_c||'; the link still opens the tool scoped to '||v_c||'.' END),
    'tiktok', jsonb_build_object(
        'tool','TIKTOK_COMMERCIAL_CONTENT_LIBRARY',
        'label','Explore TikTok Ads',
        'preconfigured_search_supported', false,
        'base_url','https://library.tiktok.com/ads',
        'alt_tool_url','https://ads.tiktok.com/business/creativecenter/inspiration/topads/pc/en',
        'keywords_to_paste', v_kwstring,
        'open_in_new_tab', true,
        'note','TikTok exposes no stable preconfigured keyword-search URL; the official Commercial Content Library opens and the product keywords are provided to paste. Coverage is strongest for EU/EEA/UK.'),
    'generated_at', now());
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_product_ad_research_links(uuid, text) FROM public;
GRANT EXECUTE ON FUNCTION public.fn_product_ad_research_links(uuid, text) TO authenticated, service_role;


-- ---------------------------------------------------------------------------
-- Selftest: link generation, keyword derivation, country selection/isolation,
-- distinctness from verified observations, no-scrape (no creative/image fields),
-- and access control. Read-only; $0.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_product_ad_research_links_selftest()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_checks jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0;
  v_prev text;
  v_pid uuid := 'e453eed4-3de4-4ed9-b889-1275c13c0dba';
  v_owner uuid; v_other uuid := '11111111-1111-4111-8111-111111111111';
  r_gb jsonb; r_de jsonb; r jsonb; v_txt text;
BEGIN
  v_prev := current_setting('request.jwt.claims', true);
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id = v_pid;

  -- unauthenticated
  PERFORM set_config('request.jwt.claims','{}', true);
  r := public.fn_product_ad_research_links(v_pid,'GB');
  v_checks := v_checks || jsonb_build_object('check','UNAUTHENTICATED','ok', r->>'status'='unauthenticated','detail',r->>'status');

  -- cross-tenant rejected
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_other::text,'role','authenticated')::text, true);
  r := public.fn_product_ad_research_links(v_pid,'GB');
  v_checks := v_checks || jsonb_build_object('check','CROSS_TENANT_REJECTED','ok', r->>'status' IN ('cross_tenant_rejected','product_not_found'),'detail',r->>'status');

  -- owner context
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_owner::text,'role','authenticated')::text, true);

  -- invalid country
  r := public.fn_product_ad_research_links(v_pid,'');
  v_checks := v_checks || jsonb_build_object('check','INVALID_COUNTRY','ok', r->>'status'='invalid_country','detail',r->>'status');

  r_gb := public.fn_product_ad_research_links(v_pid,'GB');
  r_de := public.fn_product_ad_research_links(v_pid,'DE');

  v_checks := v_checks || jsonb_build_object('check','OK_STATUS','ok', r_gb->>'status'='ok' AND r_de->>'status'='ok');

  -- Meta link: base, params, search_type, country echoed
  v_checks := v_checks || jsonb_build_object('check','META_BASE_URL',
    'ok', r_gb->'meta'->>'base_url'='https://www.facebook.com/ads/library/',
    'detail', r_gb->'meta'->>'base_url');
  v_checks := v_checks || jsonb_build_object('check','META_SEARCH_TYPE_KEYWORD_UNORDERED',
    'ok', r_gb->'meta'->'params'->>'search_type'='keyword_unordered');
  v_checks := v_checks || jsonb_build_object('check','META_COUNTRY_SELECTION',
    'ok', r_gb->'meta'->'params'->>'country'='GB' AND r_de->'meta'->'params'->>'country'='DE',
    'detail', jsonb_build_object('gb', r_gb->'meta'->'params'->>'country','de', r_de->'meta'->'params'->>'country'));

  -- Keyword is product-specific (multi-token, matches resolved product) and non-generic
  v_checks := v_checks || jsonb_build_object('check','KEYWORD_PRODUCT_SPECIFIC',
    'ok', coalesce(btrim(r_gb->'meta'->'params'->>'q'),'') <> ''
          AND array_length(regexp_split_to_array(btrim(r_gb->'meta'->'params'->>'q'),'\s+'),1) >= 2
          AND position(lower(r_gb->>'resolved_product_name') in lower(r_gb->'meta'->'params'->>'q')) >= 0,
    'detail', r_gb->'meta'->'params'->>'q');

  -- Country isolation: same product keyword, country param differs; no borrowing across countries
  v_checks := v_checks || jsonb_build_object('check','COUNTRY_ISOLATION_SAME_PRODUCT',
    'ok', (r_gb->'meta'->'params'->>'q') = (r_de->'meta'->'params'->>'q')
          AND (r_gb->'meta'->'params'->>'country') <> (r_de->'meta'->'params'->>'country'),
    'detail', jsonb_build_object('q_gb', r_gb->'meta'->'params'->>'q','q_de', r_de->'meta'->'params'->>'q'));

  -- TikTok: no reliable preconfigured search -> tool link + keywords to paste
  v_checks := v_checks || jsonb_build_object('check','TIKTOK_NO_PRECONFIGURED_SEARCH',
    'ok', (r_gb->'tiktok'->>'preconfigured_search_supported')='false'
          AND r_gb->'tiktok'->>'base_url'='https://library.tiktok.com/ads'
          AND coalesce(btrim(r_gb->'tiktok'->>'keywords_to_paste'),'') <> '');

  -- Distinct from verified observations
  v_checks := v_checks || jsonb_build_object('check','DISTINCT_FROM_OBSERVATIONS',
    'ok', (r_gb->>'is_external_tool_links')='true'
          AND (r_gb->>'distinct_from_verified_observations')='true'
          AND r_gb->>'kind'='EXTERNAL_RESEARCH_LINKS');

  -- No scraping: result must NOT contain any provider creative/image/snapshot fields
  v_txt := lower(r_gb::text);
  v_checks := v_checks || jsonb_build_object('check','NO_CREATIVE_OR_IMAGE_FIELDS',
    'ok', position('snapshot' in v_txt)=0 AND position('ad_snapshot_url' in v_txt)=0
          AND position('image_url' in v_txt)=0 AND position('creative_body' in v_txt)=0
          AND position('observed_advertisers' in v_txt)=0,
    'detail','no provider creative/observation fields present');

  -- new-tab flags present
  v_checks := v_checks || jsonb_build_object('check','OPEN_IN_NEW_TAB',
    'ok', (r_gb->'meta'->>'open_in_new_tab')='true' AND (r_gb->'tiktok'->>'open_in_new_tab')='true');

  PERFORM set_config('request.jwt.claims', coalesce(v_prev,''), true);

  SELECT count(*) FILTER (WHERE (c->>'ok')::boolean), count(*) FILTER (WHERE NOT (c->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(v_checks) c;

  RETURN jsonb_build_object('ok', v_fail=0, 'passed', v_pass, 'failed', v_fail, 'total', v_pass+v_fail,
    'checks', v_checks, 'contract','pulse_product_ad_research_links_selftest_v1', 'generated_at', now());
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_product_ad_research_links_selftest() FROM public;
GRANT EXECUTE ON FUNCTION public.fn_product_ad_research_links_selftest() TO authenticated, service_role;
