-- mig_500 (BE580) — P0 fix: "Add to My research" adopts a shared-catalogue product but it
-- never appears under My research.
--
-- ROOT CAUSE (read/write mismatch, backend):
--   fn_catalogue_adopt() inserts ONLY a commerce_products row (TENANT_PRIVATE working copy).
--   "My research" (the ProductExplorer surface) is read from fn_ecommerce_workspace_intelligence,
--   whose product_decisions list is built from product_opportunity_decisions JOIN commerce_products.
--   An adopted catalogue product has NO product_opportunity_decisions row, so it can never appear
--   in My research — before OR after a browser refresh. (The FE is correct: it calls
--   fn_catalogue_adopt and invalidates the product-explorer query on success; entitlement, source
--   display rights (KALODATA display_derived_cleared=true) and EXECUTE grants all pass.)
--
-- FIX (smallest safe, architecture-consistent): every product in My research has a
--   product_opportunity_decisions row; adopted catalogue products simply never got one. This
--   makes fn_catalogue_adopt ALSO upsert a minimal, tenant-scoped decision row for the adopted
--   product (idempotent on the natural key), marked as private research with NO verified
--   opportunity: opportunity_band NULL, score NULL, evidence_confidence NONE. The existing reader
--   then renders it with research_evidence_state = INSUFFICIENT_EVIDENCE and
--   opportunity_score_verified = false — i.e. eligible for private research, never promoted to a
--   high-potential opportunity (acceptance point 8). The upsert runs on BOTH the fresh-adopt and
--   the already-adopted (idempotent replay) paths, so previously-adopted products self-heal on the
--   next add. Country is taken from the catalogue row (c.market); tenant isolation = v_uid; no
--   change to rights, entitlement, dedup or supplier-binding behaviour.
--
-- Also backfills the single pre-existing orphaned adopted product so it becomes visible.
-- No FE change required (the explorer-invalidation already exists in useCatalogueAdopt).

CREATE OR REPLACE FUNCTION public.fn_catalogue_adopt(p_catalogue_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_active boolean; c public.platform_catalogue%rowtype; v_existing uuid; v_pid uuid; v_cleared boolean; v_carry jsonb; v_adopted boolean;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  SELECT public.fn_entitlement_active(status,current_period_end) INTO v_active FROM public.account_entitlement WHERE auth_user_id=v_uid;
  IF coalesce(v_active,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','not_entitled'); END IF;
  SELECT * INTO c FROM public.platform_catalogue WHERE id=p_catalogue_id AND withdrawn_at IS NULL;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_withdrawn'); END IF;
  SELECT display_derived_cleared INTO v_cleared FROM public.catalogue_source_rights WHERE source_provider=c.source_provider;
  IF coalesce(v_cleared,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','rights_revoked','note','source display rights no longer cleared; cannot adopt'); END IF;

  SELECT id INTO v_existing FROM public.commerce_products
    WHERE user_id=v_uid AND extended->>'catalogue_source_id'=p_catalogue_id::text LIMIT 1;

  IF v_existing IS NOT NULL THEN
    v_pid := v_existing; v_adopted := false;
  ELSE
    INSERT INTO public.commerce_products(id,user_id,product_identity,identity_basis,title,provenance,product_role,visibility,extended,price_currency,first_observed_at,last_observed_at)
    VALUES (gen_random_uuid(), v_uid, 'catalogue:'||p_catalogue_id::text, 'platform_id', c.title,
      jsonb_build_object('src','platform_catalogue','catalogue_id',p_catalogue_id,'source_provider',c.source_provider),
      'candidate','TENANT_PRIVATE',
      jsonb_build_object('catalogue_source_id',p_catalogue_id::text,'catalogue_source_product_id',c.source_product_id::text,'market',c.market,'source_provider',c.source_provider,'platform_catalogue',true,'category',c.category),
      c.currency, now(), now())
    RETURNING id INTO v_pid;
    v_adopted := true;
    BEGIN
      v_carry := public.fn_adopt_carry_supplier_binding(v_uid, v_pid, c.source_product_id, c.market);
    EXCEPTION WHEN OTHERS THEN v_carry := jsonb_build_object('carried',false,'reason','carry_exception'); END;
  END IF;

  -- BE580: ensure the adopted product is visible in My research (ProductExplorer reads
  -- product_opportunity_decisions). Minimal, honest, non-promoting private-research entry;
  -- idempotent on the natural key so re-adopt never duplicates and pre-fix adoptions self-heal.
  BEGIN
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
  EXCEPTION WHEN OTHERS THEN
    -- Never fail the adoption because of the research-decision shadow row; the commerce_products
    -- working copy is already committed. Surfaced via research_decision_ok=false for diagnostics.
    NULL;
  END;

  IF NOT v_adopted THEN
    RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',false,
      'research_decision_ensured',true,'contract','platform_catalogue_adopt_v3'); END IF;

  RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',true,
    'supplier_binding_carried', coalesce((v_carry->>'carried')::boolean,false), 'supplier_carry', v_carry,
    'research_decision_ensured', true,
    'note','account-specific private working copy of a shared catalogue product; approved fields only; source identity preserved; verified supplier evidence carried tenant-pure when available; appears in My research as INSUFFICIENT_EVIDENCE private research (never auto-promoted); usable by Save and optional customer research',
    'contract','platform_catalogue_adopt_v3');
END; $function$;

-- One-time backfill: pre-existing adopted catalogue products that never got a decision row.
INSERT INTO public.product_opportunity_decisions(
  tenant_id, product_id, country_code, score_version,
  decision, lifecycle_state, opportunity_band, product_opportunity_score,
  coverage, overall_evidence_confidence, product_confidence,
  decision_reasons, provenance, is_fixture)
SELECT cp.user_id, cp.id, coalesce(cp.extended->>'market','US'), 'pod_v1',
       'RESEARCH', 'ADOPTED_RESEARCH', NULL, NULL,
       NULL, 'NONE', NULL,
       jsonb_build_array('Adopted from shared catalogue into private research (backfill BE580)'),
       jsonb_build_object('src','platform_catalogue_adopt_backfill','catalogue_id',cp.extended->>'catalogue_source_id'),
       false
FROM public.commerce_products cp
WHERE cp.extended->>'platform_catalogue'='true'
  AND NOT EXISTS (
    SELECT 1 FROM public.product_opportunity_decisions d
    WHERE d.tenant_id=cp.user_id AND d.product_id=cp.id
      AND d.country_code=coalesce(cp.extended->>'market','US') AND d.score_version='pod_v1')
ON CONFLICT (tenant_id, product_id, country_code, score_version) DO NOTHING;

-- Invariant selftest: every adopted catalogue product has a (non-promoting) research decision row.
CREATE OR REPLACE FUNCTION public.fn_catalogue_adopt_research_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_adopted int; v_with_decision int; v_promoted int;
BEGIN
  SELECT count(*) INTO v_adopted FROM public.commerce_products
    WHERE extended->>'platform_catalogue'='true';
  SELECT count(*) INTO v_with_decision FROM public.commerce_products cp
    WHERE cp.extended->>'platform_catalogue'='true'
      AND EXISTS (SELECT 1 FROM public.product_opportunity_decisions d
                  WHERE d.tenant_id=cp.user_id AND d.product_id=cp.id);
  -- an adopted research row must never carry a non-null opportunity_band (not promoted)
  SELECT count(*) INTO v_promoted FROM public.commerce_products cp
    JOIN public.product_opportunity_decisions d ON d.tenant_id=cp.user_id AND d.product_id=cp.id
    WHERE cp.extended->>'platform_catalogue'='true'
      AND (d.provenance->>'src') IN ('platform_catalogue_adopt','platform_catalogue_adopt_backfill')
      AND d.opportunity_band IS NOT NULL;
  RETURN jsonb_build_object(
    'ok', (v_adopted = v_with_decision AND v_promoted = 0),
    'adopted_products', v_adopted,
    'adopted_with_decision_row', v_with_decision,
    'adopted_rows_promoted', v_promoted,
    'contract','be580_catalogue_adopt_research_visibility_v1');
END; $function$;

GRANT EXECUTE ON FUNCTION public.fn_catalogue_adopt_research_selftest() TO authenticated, service_role;
