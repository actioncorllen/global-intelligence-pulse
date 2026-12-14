-- mig_484_l04a_eligibility_defect_corrections
-- L04-A: correct two DEMONSTRATED discovery-eligibility screening failures surfaced by the
-- 14 Dec filtered-cycle evaluation (§P5-L03 / BE570), reusing the existing engines only.
--
-- Defect 1 (brand-registry coverage gap): "Hulken Large Rolling Tote Bag" and the coined
--   seller brand "KOACKL" were returned GENERIC_OK by fn_is_branded_or_ip_sensitive because
--   neither token is in commerce_product_brand_registry. Fix = seed the two tokens (same
--   sanctioned pattern as U1's WagSaucer/Aoonar/Anqtovp seed; mig_480). No engine change.
--
-- Defect 2 (regulatory fail-OPEN): "KOACKL Propane Torch ... Kitchen Torch ... 2462°F" was
--   classified LOW_REGULATORY_RISK (store+advertising allowed) by fn_compliance_pregate because
--   it matched the benign category token "kitchen" and the restricted/elevated term lists held
--   NO flammable-fuel / dangerous-goods vocabulary. A propane blow torch is a dangerous good
--   (flammable compressed gas, open flame, carrier-restricted). Fix = extend ONLY the existing
--   re_restricted alternation with a tightly-scoped dangerous-goods term set so such items are
--   classified RESTRICTED_OR_UNSUITABLE *before* the benign-category clearance. This is strictly
--   more conservative (fail-safe): it can never clear anything it did not clear before.
--   The term set is fuel/gas-noun anchored (propane, butane, "blow torch", kerosene, gasoline,
--   "gas canister", "compressed gas", ...) and deliberately omits the bare word "torch" so a UK
--   "LED torch" (flashlight) is NOT caught. Verified against all 73 filtered-cycle candidates +
--   retained A/B/C: exactly ONE match (the KOACKL propane torch), zero false positives.
--
-- No duplicate screening engine; no permanent founder-dependent manual screening; legitimate
-- seasonal and sub-$20 generic products are untouched (guarded by the selftest).

BEGIN;

-- ---------------------------------------------------------------------------
-- (1) Brand-registry coverage seed (reuse existing table + fn_is_branded_or_ip_sensitive)
-- ---------------------------------------------------------------------------
INSERT INTO public.commerce_product_brand_registry (brand_token, brand_name, brand_category, confidence, active, source, notes)
SELECT v.brand_token, v.brand_name, 'BRAND', 'HIGH', true, 'assignment_L04_title_inspection', v.notes
FROM (VALUES
  ('hulken','Hulken','Hulken — registered brand of the folding rolling tote bag; surfaced GENERIC_OK in the 14 Dec cycle'),
  ('koackl','KOACKL','KOACKL — coined seller brand token (propane torch); regulatory restriction is the primary exclusion, this is belt-and-suspenders')
) AS v(brand_token, brand_name, notes)
WHERE NOT EXISTS (
  SELECT 1 FROM public.commerce_product_brand_registry b WHERE b.brand_token = v.brand_token
);

-- ---------------------------------------------------------------------------
-- (2) Regulatory classifier: add dangerous-goods / flammable-fuel terms to re_restricted ONLY.
--     Full body reproduced verbatim from the live definition; the single functional change is
--     the appended alternation in re_restricted (marked below).
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_compliance_pregate(p_product jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
DECLARE
  v_hay text := ' '||lower(coalesce(p_product->>'title','')||' '||coalesce(p_product->>'title_original','')||' '
              ||coalesce(p_product->>'name','')||' '||coalesce(p_product->>'category','')||' '
              ||coalesce(p_product->>'product_type','')||' '||coalesce(p_product->>'description',''))||' ';
  -- word-boundary regex alternations (avoid substring false positives e.g. pill vs pillow, ems vs items)
  -- mig_484: appended flammable-fuel / dangerous-goods terms (propane..soldering torch) — fuel/gas-noun
  -- anchored, NO bare "torch" (keeps UK "LED torch" flashlight generic); strictly more conservative.
  re_restricted text := '\y(supplement|pills?|capsule|gummies?|probiotic|collagen powder|protein powder|tincture|cbd|hemp oil|melatonin|creatine|nootropic|ingestible|edible|pepper spray|stun gun|taser|switchblade|butterfly knife|machete|crossbow|firearm|ammunition|brass knuckle|vape|vaping|e-liquid|nicotine|cigarette|tobacco|cannabis|kratom|poppers|pesticide|fireworks|prescription|medical-grade|propane|butane|blow\s*torch|blowtorch|flamethrower|kerosene|gasoline|lighter fluid|lamp oil|gas canister|gas cartridge|compressed gas|flammable gas|pressuri[sz]ed gas|fuel canister|camping gas|welding torch|soldering torch)\y';
  re_elevated text := '\y(therapy|therapeutic|tens|ems|muscle stimulator|infrared|red light|led therapy|clinically|dermatologist|acne treatment|pain relief|posture corrector|blood pressure|oximeter|thermometer|nebuli[sz]er|ecg|photon|microcurrent|microneedle|derma roller|derma pen|ipl|laser|uv light|ozone|high frequency wand|space heater|electric blanket|power bank|lithium|18650|e-bike|hoverboard|mains powered|baby|infant|newborn|crib|cot|car seat|pacifier|teether|toddler|respirator|n95|ffp2|ffp3|safety helmet|hard hat|safety harness|bulletproof|stab vest)\y';
  benign_cat text[] := ARRAY['home','garden','storage','kitchen','pet','office','cleaning','organizer','organiser',
    'outdoor','bathroom','stationery','apparel','clothing','textile','accessories','decor','homeware','travel',
    'bedding','lighting','electronics','photo frame','picture frame'];
  v_cat text := lower(coalesce(p_product->>'category','')||' '||coalesce(p_product->>'product_type',''));
  v_m text[]; v_reason text;
BEGIN
  IF btrim(v_hay) = '' THEN
    RETURN jsonb_build_object('risk_class','UNKNOWN','confidence','LOW','risk_reasons',jsonb_build_array('no_product_text'),
      'required_evidence',jsonb_build_array('product_identity'),'research_allowed',true,'supplier_validation_allowed',true,
      'store_allowed',false,'advertising_allowed',false,'claim_restrictions',jsonb_build_array(),
      'scope','RESEARCH_RISK_PREGATE_ONLY','not','legal_opinion|certification|declaration_of_compliance_or_safety',
      'provenance',jsonb_build_object('method','deterministic_wordboundary','source','product_metadata'));
  END IF;

  v_m := regexp_match(v_hay, re_restricted);
  IF v_m IS NOT NULL THEN
    RETURN jsonb_build_object('risk_class','RESTRICTED_OR_UNSUITABLE','confidence','HIGH',
      'risk_reasons',jsonb_build_array('restricted:'||v_m[1]),
      'required_evidence',jsonb_build_array('excluded_from_founder_dropshipping_beta_pending_policy_review'),
      'research_allowed',false,'supplier_validation_allowed',false,'store_allowed',false,'advertising_allowed',false,
      'claim_restrictions',jsonb_build_array('category_restricted_for_this_tournament'),
      'scope','RESEARCH_RISK_PREGATE_ONLY','not','legal_opinion|certification|declaration_of_compliance_or_safety',
      'provenance',jsonb_build_object('method','deterministic_wordboundary','source','product_metadata','note','risk pre-screen; not a legality determination'));
  END IF;

  v_m := regexp_match(v_hay, re_elevated);
  IF v_m IS NOT NULL THEN
    RETURN jsonb_build_object('risk_class','ELEVATED_EVIDENCE_REQUIRED','confidence','MEDIUM',
      'risk_reasons',jsonb_build_array('elevated:'||v_m[1]),
      'required_evidence',jsonb_build_array('product_safety_evidence','applicable_conformity_or_certification_evidence','claim_substantiation_if_health_related','intended_use_and_configuration'),
      'research_allowed',true,'supplier_validation_allowed',true,'store_allowed',false,'advertising_allowed',false,
      'claim_restrictions',jsonb_build_array('no_medical_or_therapeutic_claims_without_substantiation','no_cure_treat_heal_disease_claims','no_clinically_proven_or_regulator_approved_claims_without_evidence','cosmetic_or_appearance_positioning_only_where_generally_permissible'),
      'scope','RESEARCH_RISK_PREGATE_ONLY','not','legal_opinion|certification|declaration_of_compliance_or_safety',
      'provenance',jsonb_build_object('method','deterministic_wordboundary','source','product_metadata','note','elevated risk; TEST/store/advertising fail closed until required critical evidence verified'));
  END IF;

  IF EXISTS (SELECT 1 FROM unnest(benign_cat) c WHERE v_cat LIKE '%'||c||'%' OR v_hay LIKE '%'||c||'%') THEN
    RETURN jsonb_build_object('risk_class','LOW_REGULATORY_RISK','confidence','MEDIUM',
      'risk_reasons',jsonb_build_array('ordinary_commodity_category_no_elevated_or_restricted_signal'),
      'required_evidence',jsonb_build_array(),'research_allowed',true,'supplier_validation_allowed',true,
      'store_allowed',true,'advertising_allowed',true,'claim_restrictions',jsonb_build_array('avoid_unsubstantiated_performance_claims'),
      'scope','RESEARCH_RISK_PREGATE_ONLY','not','legal_opinion|certification|declaration_of_compliance_or_safety',
      'provenance',jsonb_build_object('method','deterministic_wordboundary','source','product_metadata'));
  END IF;

  RETURN jsonb_build_object('risk_class','UNKNOWN','confidence','LOW',
    'risk_reasons',jsonb_build_array('insufficient_category_signal'),'required_evidence',jsonb_build_array('product_category_and_characteristics'),
    'research_allowed',true,'supplier_validation_allowed',true,'store_allowed',false,'advertising_allowed',false,
    'claim_restrictions',jsonb_build_array('no_unsubstantiated_claims'),
    'scope','RESEARCH_RISK_PREGATE_ONLY','not','legal_opinion|certification|declaration_of_compliance_or_safety',
    'provenance',jsonb_build_object('method','deterministic_wordboundary','source','product_metadata','note','category signal insufficient; cheap research may continue but spend/store/ads fail closed'));
END;
$function$;

-- ---------------------------------------------------------------------------
-- (3) Selftest: lock the two corrections AND guard against over-restriction,
--     the UK "torch"=flashlight false positive, seasonal preservation, and the
--     sub-$20 non-exclusion principle. Reuses the production engines only.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.fn_l04_eligibility_rescreen_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
DECLARE
  v_checks jsonb := '[]'::jsonb; v_pass int; v_fail int;
  koackl_full CONSTANT text := 'KOACKL Propane Torch, 24"CSA Kitchen Torch, 2462°F Adjustable Flame Blow Torch, BBQ Searing, Melts Ice; Campfires Starter, Gift for Man (Propane Tank Not Included)';
  function_rc text;  -- risk_class helper
  function_br boolean; -- branded helper
  function_rc2 text;
BEGIN
  -- Defect 2: the demonstrated propane torch is now RESTRICTED (not LOW/benign-kitchen)
  function_rc := public.fn_compliance_pregate(jsonb_build_object('title', koackl_full))->>'risk_class';
  v_checks := v_checks || jsonb_build_object('check','KOACKL_PROPANE_TORCH_RESTRICTED','ok', function_rc = 'RESTRICTED_OR_UNSUITABLE','detail', function_rc);

  -- the restricted verdict must also fail-close store + advertising
  v_checks := v_checks || jsonb_build_object('check','PROPANE_TORCH_STORE_ADS_CLOSED',
    'ok', (public.fn_compliance_pregate(jsonb_build_object('title', koackl_full))->>'store_allowed')::boolean = false
      AND (public.fn_compliance_pregate(jsonb_build_object('title', koackl_full))->>'advertising_allowed')::boolean = false,
    'detail', public.fn_compliance_pregate(jsonb_build_object('title', koackl_full))->>'store_allowed');

  -- fuel/gas DG terms win over the benign "kitchen" token (both propane and butane)
  function_rc := public.fn_compliance_pregate(jsonb_build_object('title','Propane Blow Torch for Kitchen BBQ Searing'))->>'risk_class';
  v_checks := v_checks || jsonb_build_object('check','PROPANE_BLOWTORCH_KITCHEN_RESTRICTED','ok', function_rc = 'RESTRICTED_OR_UNSUITABLE','detail', function_rc);
  function_rc := public.fn_compliance_pregate(jsonb_build_object('title','Butane Culinary Kitchen Torch Refillable'))->>'risk_class';
  v_checks := v_checks || jsonb_build_object('check','BUTANE_CULINARY_TORCH_RESTRICTED','ok', function_rc = 'RESTRICTED_OR_UNSUITABLE','detail', function_rc);

  -- Defect 1: Hulken + KOACKL are now brand-flagged
  v_checks := v_checks || jsonb_build_object('check','HULKEN_BRANDED',
    'ok', (public.fn_is_branded_or_ip_sensitive('Hulken Large Rolling Tote Bag')->>'flagged')::boolean = true,
    'detail', public.fn_is_branded_or_ip_sensitive('Hulken Large Rolling Tote Bag')->>'brand_name');
  v_checks := v_checks || jsonb_build_object('check','KOACKL_BRANDED',
    'ok', (public.fn_is_branded_or_ip_sensitive(koackl_full)->>'flagged')::boolean = true,
    'detail', public.fn_is_branded_or_ip_sensitive(koackl_full)->>'brand_name');

  -- Over-restriction guard: an ordinary kitchen organizer stays benign (NOT restricted) + generic
  function_rc := public.fn_compliance_pregate(jsonb_build_object('title','Stainless Steel Kitchen Utensil Holder Organizer'))->>'risk_class';
  function_br := (public.fn_is_branded_or_ip_sensitive('Stainless Steel Kitchen Utensil Holder Organizer')->>'flagged')::boolean;
  v_checks := v_checks || jsonb_build_object('check','KITCHEN_ORGANIZER_NOT_RESTRICTED_AND_GENERIC',
    'ok', function_rc <> 'RESTRICTED_OR_UNSUITABLE' AND function_br = false,'detail', function_rc);

  -- UK "LED torch" (flashlight) must NOT be caught by the DG terms (no bare "torch")
  function_rc := public.fn_compliance_pregate(jsonb_build_object('title','LED Torch Rechargeable Flashlight 1000 Lumens Waterproof'))->>'risk_class';
  v_checks := v_checks || jsonb_build_object('check','LED_TORCH_FLASHLIGHT_NOT_RESTRICTED','ok', function_rc <> 'RESTRICTED_OR_UNSUITABLE','detail', function_rc);

  -- Seasonal preservation: a legitimate Christmas item is not excluded by the screens
  function_rc := public.fn_compliance_pregate(jsonb_build_object('title','Christmas Tree Ornament Set Hanging Decorations'))->>'risk_class';
  function_br := (public.fn_is_branded_or_ip_sensitive('Christmas Tree Ornament Set Hanging Decorations')->>'flagged')::boolean;
  v_checks := v_checks || jsonb_build_object('check','SEASONAL_CHRISTMAS_PRESERVED','ok', function_rc <> 'RESTRICTED_OR_UNSUITABLE' AND function_br = false,'detail', function_rc);

  -- Diffuser C (retained lead) stays non-restricted
  function_rc := public.fn_compliance_pregate(jsonb_build_object('title','Aromatherapy Essential Oil Diffuser 550ml Ultrasonic Humidifier'))->>'risk_class';
  v_checks := v_checks || jsonb_build_object('check','DIFFUSER_C_NOT_RESTRICTED','ok', function_rc <> 'RESTRICTED_OR_UNSUITABLE','detail', function_rc);

  -- Sub-$20 non-exclusion principle: a cheap generic sock stays generic + not restricted
  -- (price is NOT a screening gate; economics is assessed separately by fn_high_potential_eligibility)
  function_rc := public.fn_compliance_pregate(jsonb_build_object('title','Womens Leopard Print Fuzzy Cuff Non-Slip Soft Socks'))->>'risk_class';
  function_br := (public.fn_is_branded_or_ip_sensitive('Womens Leopard Print Fuzzy Cuff Non-Slip Soft Socks')->>'flagged')::boolean;
  v_checks := v_checks || jsonb_build_object('check','SUB20_GENERIC_SOCK_ELIGIBLE','ok', function_rc <> 'RESTRICTED_OR_UNSUITABLE' AND function_br = false,'detail', function_rc);

  SELECT count(*) FILTER (WHERE (c->>'ok')::boolean), count(*) FILTER (WHERE NOT (c->>'ok')::boolean)
    INTO v_pass, v_fail FROM jsonb_array_elements(v_checks) c;
  RETURN jsonb_build_object('ok', v_fail=0,'passed',v_pass,'failed',v_fail,'total',v_pass+v_fail,
    'checks',v_checks,'contract','pulse_l04_eligibility_rescreen_selftest_v1','generated_at',now());
END;
$function$;

COMMIT;
