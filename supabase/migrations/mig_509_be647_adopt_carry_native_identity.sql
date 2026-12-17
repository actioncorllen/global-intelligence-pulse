-- mig_509_be647_adopt_carry_native_identity.sql
-- =============================================================================
-- BE647-FINAL §2 — Adoption metadata defect: carry the verified native product
-- identity (and provider metrics) from the ORIGINAL source record into the
-- adopted copy, through the existing adoption architecture (zero-cost, reuse).
-- -----------------------------------------------------------------------------
-- Root cause: fn_catalogue_adopt built the adopted copy's `extended` minimally
-- (catalogue linkage + market + category only) and DROPPED the source product's
-- authoritative native identity (e.g. kalodata_product_id, provider_product_native)
-- and provider metrics. So an adopted Kalodata product (e.g. Kit Perso & Trousse
-- 0faaa80e: source fe991083 carries kalodata_product_id=1729966808434579975 +
-- kalodata_metrics) lost its native id in the adopting tenant.
--
-- Fix: at adopt time, and by backfill for existing adopted copies, merge the
-- source record's native-identity + metrics keys into the adopted copy's extended.
-- Catalogue-linkage/market/category keys remain authoritative (merged OVER the
-- native block). Native IDs are PRESERVED and REUSED from the source record only
-- (never invented). Country-specific commercial evidence isolation is preserved:
-- metrics stay with the copy's own market (the FR copy carries FR metrics), and
-- the adopted research DECISION row is unchanged (still RESEARCH / ADOPTED_RESEARCH
-- / confidence NONE) — carrying the native id does NOT upgrade the evaluation, so
-- an adopted-research baseline is never misrepresented as a verified evaluation.
-- Note: a native product id identifies the source listing in its OWN market only;
-- it is not assumed to identify the same listing in another market.
-- (Numbered 509 — next free repo number after 508.)
-- =============================================================================

CREATE OR REPLACE FUNCTION public.fn_catalogue_adopt(p_catalogue_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_active boolean; c public.platform_catalogue%rowtype; v_existing uuid; v_pid uuid; v_cleared boolean; v_carry jsonb; v_adopted boolean; v_img jsonb;
  v_src_ext jsonb; v_native jsonb;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  SELECT public.fn_entitlement_active(status,current_period_end) INTO v_active FROM public.account_entitlement WHERE auth_user_id=v_uid;
  IF coalesce(v_active,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','not_entitled'); END IF;
  SELECT * INTO c FROM public.platform_catalogue WHERE id=p_catalogue_id AND withdrawn_at IS NULL;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_withdrawn'); END IF;
  SELECT display_derived_cleared INTO v_cleared FROM public.catalogue_source_rights WHERE source_provider=c.source_provider;
  IF coalesce(v_cleared,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','rights_revoked','note','source display rights no longer cleared; cannot adopt'); END IF;

  BEGIN
    INSERT INTO public.users(id, email)
    SELECT v_uid, au.email FROM auth.users au WHERE au.id = v_uid
    ON CONFLICT (id) DO NOTHING;
  EXCEPTION WHEN OTHERS THEN NULL; END;

  SELECT id INTO v_existing FROM public.commerce_products
    WHERE user_id=v_uid AND extended->>'catalogue_source_id'=p_catalogue_id::text LIMIT 1;

  IF v_existing IS NOT NULL THEN
    v_pid := v_existing; v_adopted := false;
  ELSE
    -- BE647-FINAL §2: reuse the authoritative native identity + provider metrics from the
    -- ORIGINAL source record (never invent identifiers). Catalogue-linkage keys win on merge.
    SELECT extended INTO v_src_ext FROM public.commerce_products WHERE id = c.source_product_id;
    v_native := coalesce((SELECT jsonb_object_agg(k, val) FROM jsonb_each(coalesce(v_src_ext,'{}'::jsonb)) AS e(k,val)
      WHERE k IN ('kalodata_product_id','provider_product_native','kalodata_seller_id','kalodata_seller_name',
                  'source_store','source_family','candidate_acquisition_method','is_physical_sellable',
                  'kalodata_metrics','provenance','product_type')), '{}'::jsonb);

    INSERT INTO public.commerce_products(id,user_id,product_identity,identity_basis,title,provenance,product_role,visibility,extended,price_currency,first_observed_at,last_observed_at)
    VALUES (gen_random_uuid(), v_uid, 'catalogue:'||p_catalogue_id::text, 'platform_id', c.title,
      jsonb_build_object('src','platform_catalogue','catalogue_id',p_catalogue_id,'source_provider',c.source_provider),
      'candidate','TENANT_PRIVATE',
      v_native || jsonb_build_object('catalogue_source_id',p_catalogue_id::text,'catalogue_source_product_id',c.source_product_id::text,'market',c.market,'source_provider',c.source_provider,'platform_catalogue',true,'category',c.category),
      c.currency, now(), now())
    RETURNING id INTO v_pid;
    v_adopted := true;
    BEGIN
      v_carry := public.fn_adopt_carry_supplier_binding(v_uid, v_pid, c.source_product_id, c.market);
    EXCEPTION WHEN OTHERS THEN v_carry := jsonb_build_object('carried',false,'reason','carry_exception'); END;
  END IF;

  INSERT INTO public.product_opportunity_decisions(
    tenant_id, product_id, country_code, score_version,
    decision, lifecycle_state, opportunity_band, product_opportunity_score,
    coverage, overall_evidence_confidence, product_confidence,
    decision_reasons, provenance, is_fixture)
  VALUES (
    v_uid, v_pid, c.market, 'pod_v1',
    'RESEARCH', 'ADOPTED_RESEARCH', NULL, NULL,
    NULL, 'NONE', NULL,
    jsonb_build_array('Adopted from shared catalogue into private research'),
    jsonb_build_object('src','platform_catalogue_adopt','catalogue_id',p_catalogue_id::text,'source_provider',c.source_provider),
    false)
  ON CONFLICT (tenant_id, product_id, country_code, score_version) DO NOTHING;

  IF NOT EXISTS (SELECT 1 FROM public.product_opportunity_decisions
                 WHERE tenant_id=v_uid AND product_id=v_pid
                   AND country_code=c.market AND score_version='pod_v1') THEN
    RAISE EXCEPTION 'catalogue_adopt_research_decision_missing (product=%, market=%)', v_pid, c.market
      USING errcode='23514';
  END IF;

  BEGIN
    v_img := public.fn_adopt_carry_research_image(v_uid, v_pid, p_catalogue_id);
  EXCEPTION WHEN OTHERS THEN v_img := jsonb_build_object('carried',false,'reason','image_carry_exception'); END;

  IF NOT v_adopted THEN
    RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',false,
      'research_decision_ensured',true,'image_carry',v_img,'contract','platform_catalogue_adopt_v5'); END IF;

  RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',true,
    'supplier_binding_carried', coalesce((v_carry->>'carried')::boolean,false), 'supplier_carry', v_carry,
    'native_identity_carried', (v_native ? 'kalodata_product_id'),
    'research_decision_ensured', true, 'image_carry', v_img,
    'note','account-specific private working copy of a shared catalogue product; appears in My research as INSUFFICIENT_EVIDENCE private research (never auto-promoted); authoritative native identity + provider metrics reused from the source record (never invented); research decision unchanged (ADOPTED_RESEARCH, not a verified evaluation); authorized catalogue research image carried for display (reference-only)',
    'contract','platform_catalogue_adopt_v5');
END; $function$;

-- Backfill existing adopted copies that lost their native identity (KALODATA source only,
-- source record carries a native id, copy does not). Source-native keys merged UNDER the
-- existing extended so catalogue-linkage/market/category stay authoritative.
UPDATE public.commerce_products a
SET extended = coalesce((
      SELECT jsonb_object_agg(k, val) FROM jsonb_each(s.extended) AS e(k,val)
      WHERE k IN ('kalodata_product_id','provider_product_native','kalodata_seller_id','kalodata_seller_name',
                  'source_store','source_family','candidate_acquisition_method','is_physical_sellable',
                  'kalodata_metrics','provenance','product_type')
    ), '{}'::jsonb) || a.extended
FROM public.commerce_products s
WHERE s.id = (a.extended->>'catalogue_source_product_id')::uuid
  AND coalesce(a.extended->>'platform_catalogue','') = 'true'
  AND (a.extended ? 'catalogue_source_product_id')
  AND NOT (a.extended ? 'kalodata_product_id')
  AND coalesce(a.extended->>'source_provider','') = 'KALODATA'
  AND (s.extended ? 'kalodata_product_id');
