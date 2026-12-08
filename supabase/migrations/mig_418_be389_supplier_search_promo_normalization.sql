-- BE389 — Permanent supplier-search normalization (promotional-noise + head-noun defect).
-- Smallest safe correction within the existing Unified Supplier Architecture:
--   * ONE shared helper fn_strip_promo_noise() (no duplicate normalization engine).
--   * Wired into the single shared fn_derive_concrete_product_identity() at the 3 title->token/phrase
--     seams, so BOTH the live retrieval plan (fn_stage2_cj_retrieval_plan ->
--     fn_stage2_supplier_search_queries) AND the stored cached lookup
--     (fn_supplier_candidate_lookup_stored) benefit, for CJ + AliExpress + any future supplier.
-- Preserves: product type, specs, dimensions, quantities, material, power source, brand, variant tokens,
--            parenthetical spec blocks "(...)", and the ORIGINAL market-specific product evidence
--            (cp.title is never mutated; identity_fingerprint + evidence_sources unchanged).
-- Removes:   bracketed promo blocks [ ... ] / fullwidth bracket blocks, plus a curated set of
--            promotional / shipping-offer / discount marketing phrases and standalone tokens.
-- No provider calls. Idempotent CREATE OR REPLACE.

create or replace function public.fn_strip_promo_noise(p_text text)
returns text
language sql
immutable
set search_path to ''
as $body$
  select btrim(regexp_replace(
    regexp_replace(
      regexp_replace(
        regexp_replace(lower(coalesce(p_text,'')),
          -- 1) remove bracketed promo blocks: 【…】 〔…〕 ［…］ and ASCII [ … ]  (parentheses "(...)" are PRESERVED: they carry specs/dimensions/variants)
          '【[^】]*】|〔[^〕]*〕|［[^］]*］|\[[^\]]*\]', ' ', 'g'),
        -- 2) remove curated marketing / shipping-offer / discount PHRASES (word-boundaried)
        '\m(black\s*friday|cyber\s*monday|free\s*(shipping|delivery)|fast\s*shipping|worldwide\s*shipping|live\s*deal|flash\s*sale|hot\s*sale|big\s*sale|mega\s*sale|super\s*sale|clearance|limited\s*time|best\s*sell(er)?|bestseller|new\s*arrival|ready\s*stock|official\s*store|pre[\s-]*order|buy\s*\d+\s*(get|free)\s*\d+\s*(free)?|\d+\s*%\s*off|promo(tion)?|giveaway)\M',
        ' ', 'g'),
      -- 3) remove standalone promotional tokens (conservative: never strips spec/material/power/variant words)
      '\m(sale|deal|deals|offer|offers|discount|exclusive|preorder|clearance|hotsale|blackfriday|freeshipping)\M', ' ', 'g'),
    -- 4) collapse whitespace
    '\s+', ' ', 'g'));
$body$;

comment on function public.fn_strip_promo_noise(text) is
  'BE389: shared supplier-search text normalizer. Strips bracketed promo blocks + curated marketing/shipping/discount phrases and tokens; preserves product type, specs, dimensions, quantities, material, power source, brand and variant characteristics (and "(...)" spec blocks). Used by fn_derive_concrete_product_identity so the live retrieval plan + stored candidate lookup share one normalization path across suppliers.';

-- Re-create the shared identity derivation with the normalizer applied at the 3 title seams (only change vs prior def).
create or replace function public.fn_derive_concrete_product_identity(p_tenant uuid, p_product_id uuid, p_market text)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
DECLARE
  v_mkt text := upper(coalesce(p_market,''));
  cp record; v_total int; v_noun text[]; v_subs text[]; v_attrs text[]; v_excl text[];
  v_dom_form text; v_dom_support numeric; v_state text; v_fp text; v_samples jsonb;
  v_pn_count int; v_pn_providers text[]; v_phrase text; v_pntoks text[];
  v_conf text; v_spec jsonb; v_ident jsonb;
  v_idtoks text[]; v_canon jsonb; v_can_dist text[]; v_can_surfaces text[]; v_covered boolean; v_can_eligible boolean; v_canj jsonb;
BEGIN
  SELECT title, category, product_identity INTO cp FROM public.commerce_products WHERE id=p_product_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok',false,'error','product_not_found'); END IF;

  v_noun := ARRAY(SELECT tok FROM unnest(public.fn_text_tokens(public.fn_strip_promo_noise(cp.title))) tok
                  WHERE tok NOT IN ('cool','mist','warm','ultrasonic','red','light','therapy','led',
                                    'digital','picture','photo','frame') AND length(tok)>2);
  IF cardinality(v_noun)=0 THEN v_noun := public.fn_text_tokens(public.fn_strip_promo_noise(cp.title)); END IF;

  -- EBAY MARKETPLACE PATH (unchanged)
  WITH t AS (
    SELECT regexp_replace(lower(coalesce(value->>'title','')),'night[ -]?light','nightlight','g') AS ttl
    FROM public.commerce_signals
    WHERE product_id=p_product_id AND signal_type='MARKETPLACE_ACTIVITY'
      AND upper(coalesce(value->>'market',''))=v_mkt AND coalesce(value->>'title','')<>''
  ),
  tot AS (SELECT count(*) AS n FROM t),
  lex(term,kind) AS (VALUES
      ('ultrasonic','form'),('cool mist','form'),('warm mist','altform'),('evaporative','altform'),
      ('rain cloud','altform'),('raindrop','altform'),('flame','altform'),('ufo','altform'),('volcano','altform'),
      ('red light','form'),('infrared','form'),('photon','attr'),('near infrared','attr'),('7 color','attr'),
      ('digital','form'),('wifi','attr'),('touchscreen','attr'),('calendar','attr'),('alarm clock','attr'),('wooden','altform'),
      ('nightlight','attr'),('quiet','attr'),('aromatherapy','attr'),('essential oil','attr'),
      ('bedroom','attr'),('baby','attr'),('portable','attr'),('handheld','altform'),('rechargeable','attr')),
  sup AS (
    SELECT l.term, l.kind,
      round((SELECT count(*) FROM t WHERE position(l.term in t.ttl)>0)::numeric
            / greatest((SELECT n FROM tot),1), 3) AS support
    FROM lex l)
  SELECT
    (SELECT n FROM tot),
    ARRAY(SELECT term FROM sup WHERE kind='form'    AND support>=0.30 ORDER BY support DESC),
    ARRAY(SELECT term FROM sup WHERE kind='attr'    AND support>=0.30 ORDER BY support DESC),
    ARRAY(SELECT term FROM sup WHERE kind='altform' AND support< 0.08 ORDER BY term),
    (SELECT term FROM sup WHERE kind='form' ORDER BY support DESC LIMIT 1),
    (SELECT coalesce(max(support),0) FROM sup WHERE kind='form'),
    (SELECT coalesce(jsonb_agg(x.ttl),'[]'::jsonb) FROM (SELECT ttl FROM t LIMIT 6) x)
  INTO v_total, v_subs, v_attrs, v_excl, v_dom_form, v_dom_support, v_samples;

  -- PRODUCT-NATIVE EVIDENCE (additive; authoritative observed product; provider-independent)
  SELECT count(*) INTO v_pn_count FROM public.commerce_signals
    WHERE product_id=p_product_id AND signal_type='COMMERCE_PRODUCT_NATIVE' AND upper(coalesce(value->>'market',''))=v_mkt;
  SELECT ARRAY(SELECT DISTINCT lower(value->>'source') FROM public.commerce_signals
    WHERE product_id=p_product_id AND signal_type='COMMERCE_PRODUCT_NATIVE' AND upper(coalesce(value->>'market',''))=v_mkt
      AND coalesce(value->>'source','')<>'') INTO v_pn_providers;
  v_phrase := public.fn_product_search_identity(public.fn_strip_promo_noise(cp.title))->>'search_query';
  v_pntoks := public.fn_text_tokens(lower(coalesce(v_phrase,'')));

  IF v_total >= 5 THEN
    v_idtoks := v_noun || coalesce(v_subs, ARRAY[]::text[]) || coalesce(v_attrs, ARRAY[]::text[]);
    v_canon := public.fn_canonical_concepts(array_to_string(v_idtoks,' '));
    v_can_dist := ARRAY(SELECT x FROM jsonb_array_elements_text(coalesce(v_canon->'distinguishing','[]'::jsonb)) x);
    v_can_surfaces := ARRAY(SELECT x FROM jsonb_array_elements_text(coalesce(v_canon->'surfaces','[]'::jsonb)) x);
    v_covered := (cardinality(coalesce(v_idtoks,ARRAY[]::text[]))=0)
      OR (SELECT bool_and(EXISTS(SELECT 1 FROM unnest(v_can_surfaces) sf WHERE position(tok in sf)>0)) FROM unnest(v_idtoks) tok);
    v_can_eligible := coalesce(v_covered,false) AND cardinality(v_can_dist) >= 2;
    v_canj := CASE WHEN v_can_eligible THEN to_jsonb(v_can_dist) ELSE '[]'::jsonb END;

    v_state := CASE WHEN coalesce(v_dom_support,0) >= 0.30 OR cardinality(v_subs) >= 1 THEN 'CONCRETE_RESOLVED' ELSE 'CONCRETE_PRODUCT_AMBIGUOUS' END;
    v_conf := 'MULTI_SOURCE_CORROBORATED_IDENTITY';
    v_fp := md5(lower(array_to_string(v_noun,' ')||'|'||array_to_string(coalesce(v_subs,'{}'),',')||'|'||array_to_string(coalesce(v_attrs,'{}'),',')));
    v_spec := jsonb_build_object('product_noun', to_jsonb(v_noun),
      'required_subtype_any', to_jsonb(coalesce(v_subs, ARRAY[]::text[])),
      'required_attr_all', '[]'::jsonb,
      'excluded_subtype', to_jsonb(coalesce(v_excl, ARRAY[]::text[])), 'category', cp.category,
      'canonical_noun', v_canj, 'canonical_attr_all', v_canj, 'canonical_cross_language', v_can_eligible);
    v_ident := jsonb_build_object('canonical_name', cp.title, 'category', cp.category,
      'subtype', coalesce(v_subs, ARRAY[]::text[]), 'distinguishing_attributes', coalesce(v_attrs, ARRAY[]::text[]),
      'variant_attributes', ARRAY[]::text[],
      'canonical_attributes', v_canj, 'source_language_tokens', to_jsonb(coalesce(v_idtoks, ARRAY[]::text[])),
      'evidence_sources', jsonb_build_object('primary','EBAY_BROWSE','marketplace_listing_titles', v_total,'market',v_mkt,'sample_titles',v_samples,'product_native_observations',v_pn_count,'product_native_providers',to_jsonb(coalesce(v_pn_providers,ARRAY[]::text[]))),
      'identity_confidence', v_conf, 'identity_fingerprint', v_fp);
  ELSIF cardinality(v_pntoks) >= 3 AND coalesce(v_pn_count,0) >= 1 THEN
    v_idtoks := v_pntoks;
    v_canon := public.fn_canonical_concepts(array_to_string(v_idtoks,' '));
    v_can_dist := ARRAY(SELECT x FROM jsonb_array_elements_text(coalesce(v_canon->'distinguishing','[]'::jsonb)) x);
    v_can_surfaces := ARRAY(SELECT x FROM jsonb_array_elements_text(coalesce(v_canon->'surfaces','[]'::jsonb)) x);
    v_covered := (cardinality(coalesce(v_idtoks,ARRAY[]::text[]))=0)
      OR (SELECT bool_and(EXISTS(SELECT 1 FROM unnest(v_can_surfaces) sf WHERE position(tok in sf)>0)) FROM unnest(v_idtoks) tok);
    v_can_eligible := coalesce(v_covered,false) AND cardinality(v_can_dist) >= 2;
    v_canj := CASE WHEN v_can_eligible THEN to_jsonb(v_can_dist) ELSE '[]'::jsonb END;

    v_state := 'CONCRETE_RESOLVED';
    v_conf := CASE WHEN cardinality(coalesce(v_pn_providers,ARRAY[]::text[])) >= 2 THEN 'MULTI_SOURCE_CORROBORATED_IDENTITY' ELSE 'SINGLE_AUTHORITATIVE_PRODUCT_OBSERVATION' END;
    v_fp := md5(lower(coalesce(v_phrase,'')));
    v_spec := jsonb_build_object('product_noun', to_jsonb(v_pntoks),
      'required_subtype_any', '[]'::jsonb,
      'required_attr_all', to_jsonb(v_pntoks),
      'excluded_subtype', '[]'::jsonb, 'category', cp.category,
      'canonical_noun', v_canj, 'canonical_attr_all', v_canj, 'canonical_cross_language', v_can_eligible);
    v_ident := jsonb_build_object('canonical_name', cp.title, 'category', cp.category,
      'concrete_phrase', v_phrase,
      'subtype', ARRAY[]::text[], 'distinguishing_attributes', to_jsonb(v_pntoks),
      'variant_attributes', ARRAY[]::text[],
      'canonical_attributes', v_canj, 'source_language_tokens', to_jsonb(coalesce(v_idtoks, ARRAY[]::text[])),
      'evidence_sources', jsonb_build_object('primary','PRODUCT_NATIVE','product_native_observations',v_pn_count,'product_native_providers',to_jsonb(coalesce(v_pn_providers,ARRAY[]::text[])),'marketplace_listing_titles', v_total,'market',v_mkt),
      'identity_confidence', v_conf, 'identity_fingerprint', v_fp);
  ELSE
    v_state := 'NO_CONCRETE_EVIDENCE';
    v_conf := 'INSUFFICIENT';
    v_fp := md5(lower(cp.title));
    v_spec := jsonb_build_object('product_noun', to_jsonb(v_noun),
      'required_subtype_any','[]'::jsonb,'required_attr_all','[]'::jsonb,
      'excluded_subtype', to_jsonb(coalesce(v_excl, ARRAY[]::text[])), 'category', cp.category,
      'canonical_noun','[]'::jsonb,'canonical_attr_all','[]'::jsonb,'canonical_cross_language', false);
    v_ident := jsonb_build_object('canonical_name', cp.title, 'category', cp.category,
      'subtype', ARRAY[]::text[], 'distinguishing_attributes', ARRAY[]::text[], 'variant_attributes', ARRAY[]::text[],
      'canonical_attributes','[]'::jsonb,
      'evidence_sources', jsonb_build_object('primary',CASE WHEN v_total>0 THEN 'EBAY_BROWSE_PARTIAL' ELSE 'NONE' END,'marketplace_listing_titles', v_total,'product_native_observations',v_pn_count,'market',v_mkt,'sample_titles',v_samples),
      'identity_confidence', v_conf, 'identity_fingerprint', v_fp);
  END IF;

  RETURN jsonb_build_object('ok', true, 'concrete_state', v_state, 'concrete_identity', v_ident, 'match_spec', v_spec);
END; $function$;
