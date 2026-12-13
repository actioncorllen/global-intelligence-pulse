-- mig_474_r1 — Product comparability integrity (Assignment R §1/§2)
-- Root cause (Assignment Q dash-cam defect): fn_resolve_supplier_identity classed a
-- 1080P front+inside dash cam (CJ 2097970332511297538) as CLOSE_COMPARABLE to a
-- "dash cam front and rear 4K" market observation ($85.99) on shared generic-ish tokens
-- (dash, cam, front) with overlap 0.75, and the comparability guard (which only checks
-- accessory/complement + a demand-side functional token the supplier lacks) passed it as
-- commercial_comparable. Neither the resolver nor the guard detected CONTRADICTORY values
-- of the same material discriminator dimension (4K vs 1080P resolution; rear vs inside
-- second-camera view). fn_text_tokens also drops short tokens like "4k" (<3 chars), so the
-- resolution discriminator was invisible to the token path.
--
-- Smallest generalizable correction (no separate scoring/identity engine): add a
-- discriminator-contradiction layer to the EXISTING shared resolver (the single chokepoint
-- that the scan, canonical assembly, PricesAPI bind, image resolution and identity-multi all
-- call). A heuristic CLOSE_COMPARABLE is downgraded to CATEGORY_MATCH (LOW) when, for a
-- category-appropriate discriminator dimension, BOTH sides declare a value and the values are
-- disjoint. The rule is symmetric and conservative: it NEVER fires when one side is silent
-- (missing spec stays honest/unresolved), so it does not require every product to possess
-- irrelevant attributes, and it does not touch the authoritative shared-identifier EXACT path.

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
  -- RESOLUTION (display/camera; raw-regex so short tokens like 4k/2k survive tokenisation)
  av := ARRAY(SELECT DISTINCT (regexp_matches(a,'(720p|1080p|1296p|1440p|2160p|2k|4k|5k|8k)','g'))[1]);
  bv := ARRAY(SELECT DISTINCT (regexp_matches(b,'(720p|1080p|1296p|1440p|2160p|2k|4k|5k|8k)','g'))[1]);
  IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
    RETURN jsonb_build_object('conflict',true,'dimension','resolution','demand',to_jsonb(av),'supplier',to_jsonb(bv));
  END IF;

  is_cam := (a ~ '(dash\s*cam|dashcam|dvr|camera|\mcam\M)') AND (b ~ '(dash\s*cam|dashcam|dvr|camera|\mcam\M)');
  IF is_cam THEN
    -- CAMERA SECOND-VIEW TARGET (generic 'front' excluded; cabin/interior == inside)
    av := ARRAY(SELECT DISTINCT CASE WHEN x IN ('cabin','interior') THEN 'inside' ELSE x END
                  FROM (SELECT (regexp_matches(a,'(rear|inside|cabin|interior)','g'))[1] x) s);
    bv := ARRAY(SELECT DISTINCT CASE WHEN x IN ('cabin','interior') THEN 'inside' ELSE x END
                  FROM (SELECT (regexp_matches(b,'(rear|inside|cabin|interior)','g'))[1] x) s);
    IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
      RETURN jsonb_build_object('conflict',true,'dimension','camera_view','demand',to_jsonb(av),'supplier',to_jsonb(bv));
    END IF;
    -- CHANNEL COUNT (explicit "N channel" only; "dual lens" is NOT a channel count)
    av := ARRAY(SELECT DISTINCT (regexp_matches(a,'([1-9])\s*-?\s*channel','g'))[1]);
    bv := ARRAY(SELECT DISTINCT (regexp_matches(b,'([1-9])\s*-?\s*channel','g'))[1]);
    IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
      RETURN jsonb_build_object('conflict',true,'dimension','channel','demand',to_jsonb(av),'supplier',to_jsonb(bv));
    END IF;
  END IF;

  -- PACK / MULTIPLICITY (explicit count + unit; single vs multipack / different pack sizes)
  av := ARRAY(SELECT DISTINCT (regexp_matches(a,'([0-9]{1,4})\s*-?\s*(?:pack|packs|pcs|piece|pieces|count|ct)\M','g'))[1]);
  bv := ARRAY(SELECT DISTINCT (regexp_matches(b,'([0-9]{1,4})\s*-?\s*(?:pack|packs|pcs|piece|pieces|count|ct)\M','g'))[1]);
  IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
    RETURN jsonb_build_object('conflict',true,'dimension','pack_count','demand',to_jsonb(av),'supplier',to_jsonb(bv));
  END IF;

  -- CAPACITY VOLUME (normalise litres->ml; different capacities)
  av := ARRAY(SELECT DISTINCT (CASE WHEN m[2] IN ('l','litre','liter') THEN (m[1]::numeric*1000) ELSE m[1]::numeric END)::text
                FROM regexp_matches(a,'([0-9]+(?:\.[0-9]+)?)\s*(ml|l|litre|liter)\M','g') m);
  bv := ARRAY(SELECT DISTINCT (CASE WHEN m[2] IN ('l','litre','liter') THEN (m[1]::numeric*1000) ELSE m[1]::numeric END)::text
                FROM regexp_matches(b,'([0-9]+(?:\.[0-9]+)?)\s*(ml|l|litre|liter)\M','g') m);
  IF cardinality(av)>0 AND cardinality(bv)>0 AND NOT (av && bv) THEN
    RETURN jsonb_build_object('conflict',true,'dimension','capacity_ml','demand',to_jsonb(av),'supplier',to_jsonb(bv));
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
  -- mig_474_r1: a heuristic CLOSE match is NOT product-comparable when a material spec
  -- discriminator contradicts (both sides declare a value in the same dimension and they are
  -- disjoint). Downgrade to CATEGORY_MATCH so NO downstream reader (scan, canonical assembly,
  -- PricesAPI bind, image) treats it as product identity. Shared-identifier EXACT is preserved.
  IF cls = 'CLOSE_COMPARABLE' THEN
    dconf := public.fn_spec_discriminator_conflict(cn, sn);
    IF coalesce((dconf->>'conflict')::boolean,false) THEN
      cls := 'CATEGORY_MATCH'; conf := 'LOW';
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
      'note','EXACT requires a shared product identifier; CLOSE requires >=2 shared tokens AND >=1 shared NON-GENERIC (product-discriminating) token AND token_overlap>=min_overlap (0.5 when >=2 non-generic shared, else 0.67); a material spec-discriminator contradiction (resolution/camera_view/channel/pack_count/capacity/power) downgrades CLOSE->CATEGORY_MATCH (mig_474_r1); generic category/material/placement/attribute co-occurrence is not product identity'));
END; $function$;
