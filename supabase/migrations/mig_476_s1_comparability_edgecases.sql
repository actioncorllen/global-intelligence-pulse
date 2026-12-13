-- mig_476 (Assignment S, S1): comparability edge-case hardening.
-- Applied to production 2026-12-13 (supabase migration version 20261213174913).
--
-- Extends the shared spec-discriminator + supplier-identity resolver so that
-- contradictory specs or a contradicted authoritative identifier can never produce
-- a misleading EXACT identity or certified profitability, while legitimate identifier
-- matches without contradiction stay EXACT. Builds on mig_474_r1 (spec discriminator
-- + CLOSE->CATEGORY downgrade). Edge cases closed:
--   (a) capacity volume normalised to INTEGER millilitres so 550ml == 0.55 l
--       (fixes a false conflict caused by numeric->text scale, e.g. "550" vs "550.00");
--   (b) SIZE/DIMENSION dimension added (inch/in/inches -> *25.4, cm -> *10, mm -> *1,
--       compared as integer millimetres);
--   (c) German camera-view tokens normalised (hinten -> rear; innen/innenraum -> inside)
--       and the camera gate recognises the German 'kamera';
--   (d) a shared-identifier EXACT match whose specs CONTRADICT the identifier is set to
--       IDENTIFIER_SPEC_CONFLICT / CONFLICT (explicit unresolved state, never certified),
--       and a heuristic CLOSE match with a contradiction is downgraded to CATEGORY_MATCH.
-- Behaviour is verified by fn_resolve_supplier_identity_selftest and
-- fn_supplier_comparable_selftest (both green) plus the S1 edge-case fixtures.

CREATE OR REPLACE FUNCTION public.fn_spec_discriminator_conflict(p_a text, p_b text)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
DECLARE
  a text := lower(coalesce(p_a,''));
  b text := lower(coalesce(p_b,''));
  is_cam boolean;
  av text[]; bv text[];
BEGIN
  -- RESOLUTION (display/camera; raw regex so short tokens like 4k/2k survive)
  av := ARRAY(SELECT DISTINCT (regexp_matches(a,'(720p|1080p|1296p|1440p|2160p|2k|4k|5k|8k)','g'))[1]);
  bv := ARRAY(SELECT DISTINCT (regexp_matches(b,'(720p|1080p|1296p|1440p|2160p|2k|4k|5k|8k)','g'))[1]);
  IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
    RETURN jsonb_build_object('conflict',true,'dimension','resolution','demand',to_jsonb(av),'supplier',to_jsonb(bv));
  END IF;

  is_cam := (a ~ '(dash\s*cam|dashcam|dvr|camera|kamera|\mcam\M)') AND (b ~ '(dash\s*cam|dashcam|dvr|camera|kamera|\mcam\M)');
  IF is_cam THEN
    -- CAMERA SECOND-VIEW TARGET (generic 'front'/'vorne' excluded; EN+DE synonyms normalised)
    av := ARRAY(SELECT DISTINCT CASE WHEN x IN ('cabin','interior','innen','innenraum') THEN 'inside' WHEN x='hinten' THEN 'rear' ELSE x END
                  FROM (SELECT (regexp_matches(a,'(rear|inside|cabin|interior|hinten|innen|innenraum)','g'))[1] x) s);
    bv := ARRAY(SELECT DISTINCT CASE WHEN x IN ('cabin','interior','innen','innenraum') THEN 'inside' WHEN x='hinten' THEN 'rear' ELSE x END
                  FROM (SELECT (regexp_matches(b,'(rear|inside|cabin|interior|hinten|innen|innenraum)','g'))[1] x) s);
    IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
      RETURN jsonb_build_object('conflict',true,'dimension','camera_view','demand',to_jsonb(av),'supplier',to_jsonb(bv));
    END IF;
    -- CHANNEL COUNT (explicit "N channel" only)
    av := ARRAY(SELECT DISTINCT (regexp_matches(a,'([1-9])\s*-?\s*channel','g'))[1]);
    bv := ARRAY(SELECT DISTINCT (regexp_matches(b,'([1-9])\s*-?\s*channel','g'))[1]);
    IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
      RETURN jsonb_build_object('conflict',true,'dimension','channel','demand',to_jsonb(av),'supplier',to_jsonb(bv));
    END IF;
  END IF;

  -- PACK / MULTIPLICITY (explicit count + unit)
  av := ARRAY(SELECT DISTINCT (regexp_matches(a,'([0-9]{1,4})\s*-?\s*(?:pack|packs|pcs|piece|pieces|count|ct)\M','g'))[1]);
  bv := ARRAY(SELECT DISTINCT (regexp_matches(b,'([0-9]{1,4})\s*-?\s*(?:pack|packs|pcs|piece|pieces|count|ct)\M','g'))[1]);
  IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
    RETURN jsonb_build_object('conflict',true,'dimension','pack_count','demand',to_jsonb(av),'supplier',to_jsonb(bv));
  END IF;

  -- CAPACITY VOLUME (normalise to INTEGER millilitres so 550ml == 0.55 l)
  av := ARRAY(SELECT DISTINCT round(CASE WHEN m[2] IN ('l','litre','liter') THEN m[1]::numeric*1000 ELSE m[1]::numeric END)::bigint::text
                FROM regexp_matches(a,'([0-9]+(?:\.[0-9]+)?)\s*(ml|l|litre|liter)\M','g') m);
  bv := ARRAY(SELECT DISTINCT round(CASE WHEN m[2] IN ('l','litre','liter') THEN m[1]::numeric*1000 ELSE m[1]::numeric END)::bigint::text
                FROM regexp_matches(b,'([0-9]+(?:\.[0-9]+)?)\s*(ml|l|litre|liter)\M','g') m);
  IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
    RETURN jsonb_build_object('conflict',true,'dimension','capacity_ml','demand',to_jsonb(av),'supplier',to_jsonb(bv));
  END IF;

  -- SIZE / DIMENSION (normalise to INTEGER millimetres; inch/in/inches -> *25.4, cm -> *10, mm -> *1)
  av := ARRAY(SELECT DISTINCT round(CASE WHEN m[2] IN ('inch','in','inches') THEN m[1]::numeric*25.4 WHEN m[2]='cm' THEN m[1]::numeric*10 ELSE m[1]::numeric END)::bigint::text
                FROM regexp_matches(a,'([0-9]+(?:\.[0-9]+)?)\s*(inch|inches|in|cm|mm)\M','g') m);
  bv := ARRAY(SELECT DISTINCT round(CASE WHEN m[2] IN ('inch','in','inches') THEN m[1]::numeric*25.4 WHEN m[2]='cm' THEN m[1]::numeric*10 ELSE m[1]::numeric END)::bigint::text
                FROM regexp_matches(b,'([0-9]+(?:\.[0-9]+)?)\s*(inch|inches|in|cm|mm)\M','g') m);
  IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
    RETURN jsonb_build_object('conflict',true,'dimension','size_mm','demand',to_jsonb(av),'supplier',to_jsonb(bv));
  END IF;

  -- POWER (cordless/wireless vs corded/wired)
  IF (a ~ '\m(cordless|wireless)\M' AND b ~ '\m(corded|wired)\M')
     OR (a ~ '\m(corded|wired)\M' AND b ~ '\m(cordless|wireless)\M') THEN
    RETURN jsonb_build_object('conflict',true,'dimension','power',
      'demand',  CASE WHEN a ~ '\m(cordless|wireless)\M' THEN '"cordless"'::jsonb ELSE '"corded"'::jsonb END,
      'supplier',CASE WHEN b ~ '\m(cordless|wireless)\M' THEN '"cordless"'::jsonb ELSE '"corded"'::jsonb END);
  END IF;

  RETURN jsonb_build_object('conflict',false);
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_resolve_supplier_identity(p_cand_title text, p_cand_category text, p_cand_ident text, p_sup_title text, p_sup_category text, p_sup_ref text, p_shared_identifier boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
DECLARE
  ct text[]; st text[]; inter int; ngshared int; base int; overlap numeric;
  cls text; conf text; cn text; sn text; min_overlap numeric; dconf jsonb := NULL;
  generic_arr text[] := ARRAY[
    'holder','stand','organizer','organiser','case','box','tray','rack','storage',
    'mount','bracket','dish','bowl','cover','bag','pouch','basket','bin','caddy',
    'shelf','hook','hanger','clip','strap',
    'set','kit','pack','piece','pieces','pcs','bundle','lot','pair',
    'desk','table','wall','door','floor','car','seat','back','front','side','top',
    'home','office','kitchen','bathroom','bedroom','living','outdoor','indoor','travel','portable',
    'adjustable','foldable','folding','collapsible','mini','small','large','big',
    'multi','multifunction','multifunctional','universal','premium','luxury','deluxe',
    'new','hot','cute','fashion','fashionable','creative','simple','modern','nordic',
    'aluminium','aluminum','steel','stainless','metal','plastic','wooden','wood',
    'silicone','leather','glass','ceramic','fabric','cotton','rubber',
    'cordless','corded','wireless','wired','rechargeable','electric','electrical','electronic',
    'battery','bluetooth','wifi','solar','automatic','digital','smart','waterproof','dustproof','handheld'
  ];
BEGIN
  IF p_cand_title IS NULL OR p_sup_title IS NULL THEN
    RETURN jsonb_build_object('match_class','UNKNOWN','match_confidence','NONE',
      'matching_evidence',jsonb_build_object('reason','missing_title'));
  END IF;
  cn := lower(p_cand_title||' '||coalesce(p_cand_category,''));
  sn := lower(p_sup_title||' '||coalesce(p_sup_category,''));
  cn := regexp_replace(cn, 'night[ -]?light', 'nightlight', 'g'); sn := regexp_replace(sn, 'night[ -]?light', 'nightlight', 'g');
  cn := regexp_replace(cn, 'projection', 'projector', 'g');       sn := regexp_replace(sn, 'projection', 'projector', 'g');
  cn := regexp_replace(cn, 'children|child|toddler|baby', 'kids', 'g'); sn := regexp_replace(sn, 'children|child|toddler|baby', 'kids', 'g');
  ct := public.fn_text_tokens(cn); st := public.fn_text_tokens(sn);
  SELECT count(*) INTO inter    FROM (SELECT unnest(ct) INTERSECT SELECT unnest(st)) x;
  SELECT count(*) INTO ngshared FROM (SELECT unnest(ct) INTERSECT SELECT unnest(st)) y(tok)
    WHERE y.tok <> ALL (generic_arr);
  base := greatest(cardinality(ct),1);
  overlap := round(inter::numeric/base, 3);
  min_overlap := CASE WHEN ngshared >= 2 THEN 0.5 ELSE 0.67 END;
  IF p_shared_identifier THEN
    cls := 'EXACT_PRODUCT'; conf := 'HIGH';
  ELSIF inter >= 2 AND ngshared >= 1 AND overlap >= min_overlap THEN
    cls := 'CLOSE_COMPARABLE'; conf := CASE WHEN overlap>=0.7 THEN 'MEDIUM' ELSE 'LOW' END;
  ELSIF inter >= 2 AND p_cand_category IS NOT NULL AND lower(p_cand_category)=lower(p_sup_category) THEN
    cls := 'CATEGORY_MATCH'; conf := 'LOW';
  ELSE
    cls := 'UNRELATED'; conf := 'NONE';
  END IF;
  -- mig_474_r1 + mig_476_s1: a material spec-discriminator contradiction cannot yield product identity.
  -- For a heuristic CLOSE match -> downgrade to CATEGORY_MATCH. For a shared-identifier EXACT match whose
  -- specs CONTRADICT the identifier -> IDENTIFIER_SPEC_CONFLICT (explicit unresolved/conflict state; never
  -- certified). Legitimate authoritative-identifier matches without a contradiction stay EXACT.
  IF cls IN ('CLOSE_COMPARABLE','EXACT_PRODUCT') THEN
    dconf := public.fn_spec_discriminator_conflict(cn, sn);
    IF coalesce((dconf->>'conflict')::boolean,false) THEN
      IF cls = 'EXACT_PRODUCT' THEN
        cls := 'IDENTIFIER_SPEC_CONFLICT'; conf := 'CONFLICT';
      ELSE
        cls := 'CATEGORY_MATCH'; conf := 'LOW';
      END IF;
    ELSE
      dconf := NULL;
    END IF;
  END IF;
  RETURN jsonb_build_object('match_class', cls, 'match_confidence', conf,
    'matching_evidence', jsonb_build_object(
      'token_overlap', overlap, 'shared_tokens', inter, 'nongeneric_shared_tokens', ngshared,
      'min_overlap_required', min_overlap,
      'shared_identifier', p_shared_identifier,
      'candidate_ref', p_cand_ident, 'supplier_product_ref', p_sup_ref,
      'discriminator_conflict', coalesce(dconf, 'null'::jsonb),
      'note','EXACT requires a shared product identifier; CLOSE requires >=2 shared tokens AND >=1 shared NON-GENERIC token AND token_overlap>=min_overlap; a material spec-discriminator contradiction (resolution/camera_view/channel/pack_count/capacity/size/power) downgrades CLOSE->CATEGORY_MATCH and EXACT->IDENTIFIER_SPEC_CONFLICT (mig_474_r1/mig_476_s1); generic co-occurrence is not product identity'));
END; $function$;
