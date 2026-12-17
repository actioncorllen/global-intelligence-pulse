-- mig_504_be645_adopted_image_continuity.sql
-- =============================================================================
-- P0 BE645 — Adopted product image continuity (My research)
-- -----------------------------------------------------------------------------
-- Symptom (founder production acceptance): two adopted catalogue products
--   • "Kit Perso & Trousse"       (commerce_products 0faaa80e / catalogue 9aba2286)
--   • "Le coffret routine Nurly"  (commerce_products b34c307e / catalogue c1535e8f)
-- appear in My research but render with NO product image.
--
-- Root cause: public.fn_catalogue_adopt creates the adopted commerce_products
-- copy + the product_opportunity_decisions research row (+ supplier-binding carry)
-- but never creates a product_image_assets row for the adopted copy. The reader
-- public.fn_product_explorer resolves the display image ONLY from a tenant-owned
-- product_image_assets row (i.product_id = adopted copy AND i.tenant_id = adopter);
-- with no such row, has_display_image=false and the item is emitted with
-- image_status='TEXT_FALLBACK'. The authorized image genuinely exists: the shared
-- platform_catalogue row carries image_state='AUTHORIZED_RESEARCH_REFERENCE' with a
-- CACHED object, and KALODATA.display_cache_images_cleared=true. That object is
-- already delivered to entitled subscribers for the SAME catalogue row via
-- public.fn_catalogue_image_signed_ref + the catalogue-image-url edge, so letting
-- the adopting tenant hold its own asset row referencing that authorized object is
-- rights-consistent with what already ships.
--
-- Fix (reuse-first, zero-cost, no provider call, no storage duplication, no FE change):
--   1) Relax the global UNIQUE(storage_ref) dedup index to UNIQUE(tenant_id, product_id,
--      storage_ref). This lets an adopting tenant hold its OWN product_image_assets row
--      referencing the same authorized catalogue object, while still preventing a
--      duplicate asset for the same (tenant, product, object). No ON CONFLICT target in
--      the codebase depends on the old global index (persisters use (product_id,content_hash)
--      and (product_id,image_url)).
--   2) fn_adopt_carry_research_image(tenant, product, catalogue_id): rights-gated carry of
--      the authorized research-reference image into the adopting tenant's product_image_assets
--      (REFERENCE_ONLY, PROVIDER_DISCOVERY_REFERENCE, CACHED, SELF_HOSTED_SIGNED via
--      kalodata-research-image-url). Fail-closed: no carry unless display_cache_images_cleared
--      AND image_state in (AUTHORIZED, AUTHORIZED_RESEARCH_REFERENCE) AND image_ref present.
--   3) Wire the carry into fn_catalogue_adopt (new + re-adopt paths; idempotent).
--   4) Backfill every already-adopted catalogue product that is missing its tenant image row.
--
-- Isolation / rights preserved: asset row is tenant-private (tenant_id=adopter); market
-- carried from the catalogue row (country isolation); the image is REFERENCE_ONLY and never
-- hero/commercial (hero_eligible requires SUPPLIER_PROVIDED/OWNED); no Kalodata call; the
-- exact catalogue product's own image is used (no substitution, no generation).
-- =============================================================================

-- 1) Per-tenant+product storage_ref uniqueness (was global UNIQUE(storage_ref)) ---------
DROP INDEX IF EXISTS public.product_image_assets_storage_ref_uniq;
CREATE UNIQUE INDEX IF NOT EXISTS product_image_assets_tenant_product_storage_ref_uniq
  ON public.product_image_assets (tenant_id, product_id, storage_ref)
  WHERE storage_ref IS NOT NULL;

-- 2) Rights-gated carry of the authorized catalogue research-reference image -------------
CREATE OR REPLACE FUNCTION public.fn_adopt_carry_research_image(
  p_tenant uuid, p_new_product uuid, p_catalogue_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $fn$
DECLARE
  c public.platform_catalogue%rowtype;
  v_cleared boolean;
  v_owner uuid;
  v_src record;
  v_id uuid;
BEGIN
  IF p_tenant IS NULL OR p_new_product IS NULL OR p_catalogue_id IS NULL THEN
    RETURN jsonb_build_object('carried',false,'reason','missing_args'); END IF;

  -- adopted product must belong to the carrying tenant (fail-closed, no cross-tenant)
  SELECT user_id INTO v_owner FROM public.commerce_products WHERE id=p_new_product;
  IF v_owner IS NULL THEN RETURN jsonb_build_object('carried',false,'reason','product_not_found'); END IF;
  IF v_owner <> p_tenant THEN RETURN jsonb_build_object('carried',false,'reason','cross_tenant_rejected'); END IF;

  SELECT * INTO c FROM public.platform_catalogue WHERE id=p_catalogue_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('carried',false,'reason','catalogue_not_found'); END IF;

  -- rights gate: cached-image display clearance for the source (revocation-aware, fail-closed)
  SELECT display_cache_images_cleared INTO v_cleared
  FROM public.catalogue_source_rights WHERE source_provider=c.source_provider;
  IF coalesce(v_cleared,false) IS NOT TRUE THEN
    RETURN jsonb_build_object('carried',false,'reason','image_rights_not_cleared','source',c.source_provider); END IF;

  IF c.image_state NOT IN ('AUTHORIZED','AUTHORIZED_RESEARCH_REFERENCE') OR coalesce(c.image_ref,'')='' THEN
    RETURN jsonb_build_object('carried',false,'reason','no_authorized_catalogue_image','image_state',c.image_state); END IF;

  -- already carried?
  IF EXISTS (SELECT 1 FROM public.product_image_assets
             WHERE tenant_id=p_tenant AND product_id=p_new_product AND storage_ref=c.image_ref) THEN
    RETURN jsonb_build_object('carried',true,'reason','already_present','storage_ref',c.image_ref); END IF;

  -- Faithfully clone the authorized reference from the published source product's primary
  -- cached asset (same object, same provenance); fall back to catalogue fields if absent.
  SELECT storage_ref, content_hash, source_url, source_entity_id, observed_at, source_url_expires_at
    INTO v_src
  FROM public.product_image_assets
  WHERE product_id=c.source_product_id AND storage_ref=c.image_ref AND cache_state='CACHED'
    AND coalesce(is_fixture,false)=false
  ORDER BY is_primary DESC NULLS LAST, observed_at DESC NULLS LAST
  LIMIT 1;

  INSERT INTO public.product_image_assets
    (tenant_id, product_id, market, image_url, source_provider, source_url, source_entity_id,
     rights_state, availability, is_primary, observed_at, provenance,
     storage_ref, source_url_expires_at, cache_state, content_hash)
  VALUES (
     p_tenant, p_new_product, nullif(upper(btrim(coalesce(c.market,''))),''),
     c.image_ref, c.source_provider, v_src.source_url,
     coalesce(v_src.source_entity_id, c.source_product_id::text),
     'PROVIDER_DISCOVERY_REFERENCE', 'AVAILABLE', true, coalesce(v_src.observed_at, now()),
     jsonb_build_object(
       'authority','REFERENCE_ONLY','lane','DISCOVERY','provider',c.source_provider,
       'captured_from','catalogue_adopt','catalogue_id',p_catalogue_id::text,
       'catalogue_source_product_id', c.source_product_id::text,'image_state',c.image_state,
       'delivery','SELF_HOSTED_SIGNED','delivery_endpoint','kalodata-research-image-url',
       'rights_basis','AUTHORIZED_RESEARCH_REFERENCE; display_cache_images_cleared',
       'note','authorized shared-catalogue research-reference image carried into the adopting tenant private research copy; REFERENCE_ONLY; never ads/storefront/commercial creative; exact catalogue product image (no substitution/generation)'),
     c.image_ref, v_src.source_url_expires_at, 'CACHED', v_src.content_hash)
  ON CONFLICT DO NOTHING
  RETURNING id INTO v_id;

  IF v_id IS NULL THEN
    RETURN jsonb_build_object('carried',true,'reason','conflict_noop','storage_ref',c.image_ref); END IF;

  RETURN jsonb_build_object('carried',true,'asset_id',v_id,'storage_ref',c.image_ref,
    'rights_state','PROVIDER_DISCOVERY_REFERENCE','authority','REFERENCE_ONLY',
    'commercial_use','NOT_CLEARED_REFERENCE_ONLY','delivery','SELF_HOSTED_SIGNED');
END; $fn$;

REVOKE ALL ON FUNCTION public.fn_adopt_carry_research_image(uuid,uuid,uuid) FROM public;

-- 3) Wire the carry into fn_catalogue_adopt (new + re-adopt paths; idempotent) ------------
CREATE OR REPLACE FUNCTION public.fn_catalogue_adopt(p_catalogue_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_active boolean; c public.platform_catalogue%rowtype; v_existing uuid; v_pid uuid; v_cleared boolean; v_carry jsonb; v_adopted boolean; v_img jsonb;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthenticated'); END IF;
  SELECT public.fn_entitlement_active(status,current_period_end) INTO v_active FROM public.account_entitlement WHERE auth_user_id=v_uid;
  IF coalesce(v_active,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','not_entitled'); END IF;
  SELECT * INTO c FROM public.platform_catalogue WHERE id=p_catalogue_id AND withdrawn_at IS NULL;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','not_found_or_withdrawn'); END IF;
  SELECT display_derived_cleared INTO v_cleared FROM public.catalogue_source_rights WHERE source_provider=c.source_provider;
  IF coalesce(v_cleared,false) IS NOT TRUE THEN RETURN jsonb_build_object('status','rights_revoked','note','source display rights no longer cleared; cannot adopt'); END IF;

  -- users FK self-heal (mig_501): commerce_products.user_id -> public.users(id)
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

  -- Research decision row is REQUIRED for My-research visibility. No silent swallow:
  -- a genuine failure propagates (atomic rollback of the whole adopt), and we assert the row exists.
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

  -- BE645: carry the authorized research-reference image into the adopting tenant so the
  -- adopted product renders its exact catalogue image in My research (idempotent; rights-gated;
  -- failure never blocks adoption — an uncleared/absent image legitimately falls back to text).
  BEGIN
    v_img := public.fn_adopt_carry_research_image(v_uid, v_pid, p_catalogue_id);
  EXCEPTION WHEN OTHERS THEN v_img := jsonb_build_object('carried',false,'reason','image_carry_exception'); END;

  IF NOT v_adopted THEN
    RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',false,
      'research_decision_ensured',true,'image_carry',v_img,'contract','platform_catalogue_adopt_v4'); END IF;

  RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',true,
    'supplier_binding_carried', coalesce((v_carry->>'carried')::boolean,false), 'supplier_carry', v_carry,
    'research_decision_ensured', true, 'image_carry', v_img,
    'note','account-specific private working copy of a shared catalogue product; appears in My research as INSUFFICIENT_EVIDENCE private research (never auto-promoted); research decision row verified persisted before success is reported; authorized catalogue research image carried for display (reference-only)',
    'contract','platform_catalogue_adopt_v4');
END; $function$;

-- 4) Backfill every already-adopted catalogue product missing its tenant image row --------
DO $bf$
DECLARE r record; res jsonb; n_ok int := 0; n_skip int := 0;
BEGIN
  FOR r IN
    SELECT cp.user_id AS tenant, cp.id AS product, (cp.extended->>'catalogue_source_id')::uuid AS cat
    FROM public.commerce_products cp
    WHERE cp.provenance->>'src'='platform_catalogue'
      AND nullif(cp.extended->>'catalogue_source_id','') IS NOT NULL
      AND NOT EXISTS (
        SELECT 1 FROM public.product_image_assets i
        WHERE i.product_id=cp.id AND i.tenant_id=cp.user_id AND i.storage_ref IS NOT NULL)
  LOOP
    res := public.fn_adopt_carry_research_image(r.tenant, r.product, r.cat);
    IF coalesce((res->>'carried')::boolean,false) THEN n_ok := n_ok + 1; ELSE n_skip := n_skip + 1; END IF;
  END LOOP;
  RAISE NOTICE 'BE645 backfill: carried=% skipped=%', n_ok, n_skip;
END; $bf$;
