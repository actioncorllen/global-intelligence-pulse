-- mig_462: Commercial-comparability guard for supplier-backed matches (Assignment D §2).
--
-- The attribute-token (mig_458) and category-contamination (mig_459) fixes are accepted. A
-- residual class of CLOSE_COMPARABLE matches is still not COMMERCIALLY valid because the demand's
-- defining qualifier differs from the supplier, even though a product-type phrase overlaps:
--   * craft photo frame            vs "wifi digital picture frame"   (supplier lacks wifi+digital)
--   * sewing-machine light         vs "red light therapy led mask"   (supplier lacks therapy; shares only red+light)
--   * projector SCREEN / accessory vs "mini projector portable"      (supplier is an accessory, not the product)
--
-- Smallest safe correction (reuse the resolver; NO new taxonomy platform): a bounded, testable
-- helper that DOWNGRADES a CLOSE_COMPARABLE to an honest RELATED_UNVERIFIED class — to be EXCLUDED
-- from demand-validated commercial candidate counts — when EITHER:
--   (a) accessory mismatch: the supplier title is dominated by an accessory/complement head-word
--       (screen/mount/tripod/refill/slide/...) that the demand did not ask for; OR
--   (b) functional-class mismatch: the demand carries a functional/capability discriminator
--       (wifi/digital/smart/electric/bluetooth/therapy/rechargeable/...) and the supplier shares
--       NONE of the demand's functional discriminators.
-- The guard only ever DOWNGRADES (never upgrades); EXACT (shared identifier) is always comparable;
-- UNRELATED/CATEGORY are unaffected. It distinguishes, e.g., a genuine red/blue light-THERAPY
-- device (shares "therapy") from a sewing-machine light (shares only red+light). "Uncertain" is
-- classified honestly as RELATED_UNVERIFIED and excluded from validated counts, never silently kept.

CREATE OR REPLACE FUNCTION public.fn_supplier_comparable_class(p_demand text, p_supplier_title text, p_match_class text)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
DECLARE
  dt text[]; st text[]; mc text := upper(btrim(coalesce(p_match_class,'')));
  demand_func text[]; func_shared int; acc_hit boolean; func_missing boolean;
  comparable boolean; cls text; reason text;
  functional_arr text[] := ARRAY[
    'wifi','digital','smart','electric','electrical','electronic','bluetooth','therapy',
    'rechargeable','wireless','cordless','motorized','motorised','heated','laser','infrared',
    'ultrasonic','robotic','automatic','programmable','gps','solar','projector','projection','humidifier'];
  accessory_arr text[] := ARRAY[
    'screen','mount','bracket','tripod','cable','adapter','pouch','lanyard','sleeve','refill',
    'slide','slides','strap','stand','holster','case','cover'];
BEGIN
  IF mc = 'EXACT_PRODUCT' THEN
    RETURN jsonb_build_object('commercial_comparable',true,'class','EXACT','reason','shared_identifier');
  END IF;
  IF mc <> 'CLOSE_COMPARABLE' THEN
    RETURN jsonb_build_object('commercial_comparable',false,'class',coalesce(nullif(mc,''),'UNRELATED'),'reason','not_close');
  END IF;
  dt := public.fn_text_tokens(p_demand);
  st := public.fn_text_tokens(p_supplier_title);
  -- functional discriminators present in the DEMAND (exclude 'projector'/'projection'/'humidifier'
  -- product-noun entries from the "demand must share" test below; they are kept in the array only
  -- so that an accessory sharing them is still caught by (a), not to force (b)).
  SELECT array_agg(tok) INTO demand_func
    FROM (SELECT unnest(dt) tok INTERSECT SELECT unnest(functional_arr)) d
    WHERE tok <> ALL (ARRAY['projector','projection','humidifier']);
  demand_func := coalesce(demand_func, ARRAY[]::text[]);
  SELECT count(*) INTO func_shared
    FROM (SELECT unnest(demand_func) t INTERSECT SELECT unnest(st)) x;
  -- (a) accessory head-word in supplier not requested by demand
  acc_hit := EXISTS (SELECT 1 FROM unnest(st) s(tok)
                     WHERE tok = ANY(accessory_arr) AND tok <> ALL (dt));
  -- (b) demand has >=1 functional discriminator and supplier shares none
  func_missing := (cardinality(demand_func) > 0 AND func_shared = 0);
  IF acc_hit THEN
    comparable := false; cls := 'RELATED_UNVERIFIED'; reason := 'accessory_or_complement_mismatch';
  ELSIF func_missing THEN
    comparable := false; cls := 'RELATED_UNVERIFIED'; reason := 'functional_class_discriminator_absent:'||array_to_string(demand_func,'+');
  ELSE
    comparable := true; cls := 'CLOSE_COMPARABLE'; reason := 'comparable';
  END IF;
  RETURN jsonb_build_object('commercial_comparable',comparable,'class',cls,'reason',reason,
    'demand_functional', to_jsonb(demand_func), 'functional_shared', func_shared, 'accessory_mismatch', acc_hit);
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_supplier_comparable_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
DECLARE
  cases jsonb := '[]'::jsonb; rec record; ev jsonb; ok boolean; passed boolean := true; nfail int := 0;
  fixtures jsonb := jsonb_build_array(
    -- BAD: must be RELATED_UNVERIFIED (excluded from validated counts)
    jsonb_build_object('id','BAD_craftframe_wififrame','expect','EXCLUDE',
      'demand','wifi digital picture frame','sup','Pom-pom Photo Frame Craft Kit For Kids'),
    jsonb_build_object('id','BAD_sewinglight_therapymask','expect','EXCLUDE',
      'demand','red light therapy led mask','sup','Sewing Machine Light Red-green Reticle'),
    jsonb_build_object('id','BAD_projectorscreen_projector','expect','EXCLUDE',
      'demand','mini projector portable','sup','Tripod Projector Screen With Stand 60 Inch 4K HD Projector'),
    jsonb_build_object('id','BAD_slide_refill_projector','expect','EXCLUDE',
      'demand','kids star projector night light','sup','Star Projector Random Slides Refill English Packaging'),
    -- GENUINE: must remain CLOSE_COMPARABLE (commercial_comparable)
    jsonb_build_object('id','GOOD_real_projector','expect','KEEP',
      'demand','mini projector portable','sup','Portable 4K High-Lumen PTZ Mini Projector'),
    jsonb_build_object('id','GOOD_therapy_device','expect','KEEP',
      'demand','red light therapy led mask','sup','LED Light Therapy Device Portable Red And Blue Light Therapy'),
    jsonb_build_object('id','GOOD_wifi_frame','expect','KEEP',
      'demand','wifi digital picture frame','sup','WiFi Digital Picture Frame 10 inch Smart Cloud Photo'),
    jsonb_build_object('id','GOOD_dashcam','expect','KEEP',
      'demand','dash cam front and rear 4k','sup','3 Channel Dash Cam 360-degree Dash Camera HD 4K 1080P 3 Lens'),
    jsonb_build_object('id','GOOD_star_projector','expect','KEEP',
      'demand','kids star projector night light','sup','USB Projection Lamp For Children Dual-mode Starry-sky Projector Night Light')
  );
BEGIN
  FOR rec IN SELECT * FROM jsonb_array_elements(fixtures) f LOOP
    ev := public.fn_supplier_comparable_class(rec.value->>'demand', rec.value->>'sup', 'CLOSE_COMPARABLE');
    IF rec.value->>'expect' = 'EXCLUDE' THEN
      ok := (ev->>'commercial_comparable')::boolean = false AND (ev->>'class') = 'RELATED_UNVERIFIED';
    ELSE
      ok := (ev->>'commercial_comparable')::boolean = true AND (ev->>'class') = 'CLOSE_COMPARABLE';
    END IF;
    IF NOT ok THEN passed := false; nfail := nfail + 1; END IF;
    cases := cases || jsonb_build_object('id',rec.value->>'id','expect',rec.value->>'expect',
      'class',ev->>'class','reason',ev->>'reason','pass',ok);
  END LOOP;
  RETURN jsonb_build_object('passed',passed,'failures',nfail,'contract','pulse_supplier_comparable_selftest_v1','cases',cases);
END; $function$;
