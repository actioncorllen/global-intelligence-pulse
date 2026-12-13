-- mig_458: Correct fn_supplier_backed_scan's demonstrated false CLOSE_COMPARABLE matches.
--
-- Demonstrated defect (Assignment C §1): fn_supplier_backed_scan surfaced cross-category
-- "comparable" matches that are clearly wrong, e.g.
--   * neck massager  <-> "cordless tire inflator portable"   (shared: cordless, portable)
--   * grass trimmer  <-> "electric spin scrubber cordless"    (shared: electric, cordless)
--   * electric kettle<-> "pet water fountain stainless steel" (shared: stainless, steel, water)
--
-- Root cause (verified empirically, not assumed): the scan itself is correct to rely on the
-- canonical resolver; the defect is INSIDE fn_resolve_supplier_identity:
--   (a) generic_arr listed materials/placement/form words but OMITTED power/connectivity
--       attribute words (cordless, electric, wireless, rechargeable, battery, bluetooth, ...).
--       Two unrelated products that merely share such attributes therefore produced a
--       spurious NON-GENERIC shared token and passed the CLOSE_COMPARABLE bar.
--   (b) the CLOSE bar accepted a SINGLE non-generic shared token at overlap>=0.5. Because the
--       scan passes the (short) demand query as the candidate, overlap = shared/query_len hits
--       0.5 trivially (2 shared out of a 4-token query). A lone incidental noun ("water") then
--       validated unrelated products.
--
-- Smallest safe correction (reuse the existing canonical resolver, do not fork a parallel matcher):
--   1. Extend generic_arr with power/connectivity/operation ATTRIBUTE descriptors. These never
--      identify a specific product; "cordless X" and "cordless Y" are not the same product.
--      (usb/led/mini/set/kit/pack are already dropped by fn_text_tokens, so they are not repeated.)
--   2. Require a single non-generic shared token (ngshared=1) to clear a HIGHER overlap (>=0.67);
--      two or more non-generic shared tokens keep the existing >=0.5 bar. This removes the
--      incidental-noun false positives while preserving genuine same-product / same-category
--      comparables (e.g. "wireless earbuds" <-> wireless earbuds; record player <-> turntable).
--
-- Direction of change is strictly MORE CONSERVATIVE (fewer CLOSE matches, never more), which is
-- aligned with "never force an exact match; uncertain -> review". The EXACT_PRODUCT path
-- (shared identifier) and the CATEGORY_MATCH path are unchanged.
--
-- A regression selftest (fn_resolve_supplier_identity_selftest) locks the demonstrated bad pairs
-- to NOT-CLOSE and the genuine pairs to CLOSE/EXACT.

CREATE OR REPLACE FUNCTION public.fn_resolve_supplier_identity(
  p_cand_title text, p_cand_category text, p_cand_ident text,
  p_sup_title text, p_sup_category text, p_sup_ref text,
  p_shared_identifier boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
DECLARE
  ct text[]; st text[]; inter int; ngshared int; base int; overlap numeric;
  cls text; conf text; cn text; sn text; min_overlap numeric;
  -- Generic tokens: container/storage/holder words, bundling words, generic
  -- placement/location words, form/size descriptors, materials, AND power/
  -- connectivity/operation attribute descriptors. These commonly appear in
  -- keyword-stuffed supplier titles and category strings and DO NOT identify a
  -- specific product. A shared token drawn only from this set is category /
  -- attribute co-occurrence, never product identity.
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
    -- power / connectivity / operation attributes (mig_458): never a product head-noun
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
  -- A single non-generic shared token is weak evidence, so it must clear a higher overlap.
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
  RETURN jsonb_build_object('match_class', cls, 'match_confidence', conf,
    'matching_evidence', jsonb_build_object(
      'token_overlap', overlap, 'shared_tokens', inter, 'nongeneric_shared_tokens', ngshared,
      'min_overlap_required', min_overlap,
      'shared_identifier', p_shared_identifier,
      'candidate_ref', p_cand_ident, 'supplier_product_ref', p_sup_ref,
      'note','EXACT requires a shared product identifier; CLOSE requires >=2 shared tokens AND >=1 shared NON-GENERIC (product-discriminating) token AND token_overlap>=min_overlap (0.5 when >=2 non-generic shared, else 0.67); generic category/material/placement/attribute co-occurrence is not product identity'));
END; $function$;

-- Regression selftest: demonstrated bad pairs must NOT be CLOSE/EXACT; genuine pairs must be CLOSE/EXACT.
CREATE OR REPLACE FUNCTION public.fn_resolve_supplier_identity_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
DECLARE
  cases jsonb := '[]'::jsonb; rec record; mc text; ev jsonb; ok boolean; passed boolean := true; nfail int := 0;
  fixtures jsonb := jsonb_build_array(
    -- demonstrated false positives (must be rejected): candidate = demand query, supplier = real CJ title
    jsonb_build_object('id','BAD_massager_tireinflator','expect','NOT_CLOSE',
      'cand','cordless tire inflator portable',
      'sup','Electric EMS Mini Cervical Neck Massager Nacken Und Korpermassagegerat Cordless Portable USB Rechargeable Remote Control Masssage For Neck Back Shoulders Waist Legs Pain Relief'),
    jsonb_build_object('id','BAD_trimmer_scrubber','expect','NOT_CLOSE',
      'cand','electric spin scrubber cordless',
      'sup','24V Electric Cordless Grass Trimmer Strimmer Garden Edger Cutter With 2 Battery'),
    jsonb_build_object('id','BAD_kettle_petfountain','expect','NOT_CLOSE',
      'cand','pet water fountain stainless steel',
      'sup','Electric Kettle With Stainless Steel Filter And Inner Lid, 1200W Wide Opening 1.7L Glass Tea Kettle & Hot Water Boiler Black'),
    jsonb_build_object('id','BAD_selfiestick_photoprinter','expect','NOT_CLOSE',
      'cand','portable photo printer',
      'sup','Extendable Selfie Stick Tripod With Wireless Remote Phone Holder Portable Phone Tripod For Group Selfie Live Streaming Video Rec'),
    -- genuine comparables (must be preserved as CLOSE or EXACT)
    jsonb_build_object('id','GOOD_recordplayer_turntable','expect','CLOSE_OR_EXACT',
      'cand','bluetooth turntable record player',
      'sup','Vinyl Record Player Integrated Bluetooth Audio Retro Ornaments'),
    jsonb_build_object('id','GOOD_wireless_earbuds','expect','CLOSE_OR_EXACT',
      'cand','wireless earbuds',
      'sup','TWS Wireless Earbuds Bluetooth 5.3 Noise Cancelling In-Ear Headphones'),
    jsonb_build_object('id','GOOD_electric_kettle_same','expect','CLOSE_OR_EXACT',
      'cand','electric kettle glass',
      'sup','Electric Kettle Glass 1.7L Tea Boiler Temperature Control'),
    jsonb_build_object('id','GOOD_compact_makeup_mirror','expect','CLOSE_OR_EXACT',
      'cand','folding compact makeup mirror',
      'sup','Cute Coquette Bow Folding Compact Mirror PU Leather Standable Pocket Makeup Mirror Travel Cosmetic Mirror')
  );
BEGIN
  FOR rec IN SELECT * FROM jsonb_array_elements(fixtures) f LOOP
    ev := public.fn_resolve_supplier_identity(rec.value->>'cand', rec.value->>'cand', NULL, rec.value->>'sup', NULL, 'selftest', false);
    mc := ev->>'match_class';
    IF rec.value->>'expect' = 'NOT_CLOSE' THEN
      ok := mc NOT IN ('CLOSE_COMPARABLE','EXACT_PRODUCT');
    ELSE
      ok := mc IN ('CLOSE_COMPARABLE','EXACT_PRODUCT');
    END IF;
    IF NOT ok THEN passed := false; nfail := nfail + 1; END IF;
    cases := cases || jsonb_build_object('id', rec.value->>'id', 'expect', rec.value->>'expect',
      'match_class', mc, 'nongeneric_shared', (ev->'matching_evidence'->>'nongeneric_shared_tokens')::int,
      'token_overlap', (ev->'matching_evidence'->>'token_overlap'), 'pass', ok);
  END LOOP;
  -- EXACT path sanity: shared identifier forces EXACT regardless of token content
  ev := public.fn_resolve_supplier_identity('anything a','x', NULL, 'anything b','y','selftest', true);
  ok := (ev->>'match_class') = 'EXACT_PRODUCT';
  IF NOT ok THEN passed := false; nfail := nfail + 1; END IF;
  cases := cases || jsonb_build_object('id','EXACT_shared_identifier','expect','EXACT','match_class', ev->>'match_class','pass', ok);
  RETURN jsonb_build_object('passed', passed, 'failures', nfail, 'contract','pulse_resolver_selftest_v1', 'cases', cases);
END; $function$;
