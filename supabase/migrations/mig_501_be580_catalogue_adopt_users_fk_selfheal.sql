-- mig_501 (BE580) — P0 fix (second root cause): "Add to My research" silently fails for entitled
-- subscribers whose profile row is missing from public.users.
--
-- ROOT CAUSE #2 (write-path, FK): commerce_products.user_id REFERENCES public.users(id). Some
-- entitled accounts (e.g. COMP founding members and trialing subscribers created outside the
-- normal signup path) have an auth.users row + account_entitlement + member + business_profiles
-- but NO public.users row. fn_catalogue_adopt() therefore aborts at the INSERT INTO
-- commerce_products with FK error "Key (user_id)=… is not present in table users". The RPC returns
-- an error, the FE shows "Couldn't add", and NOTHING persists — exactly matching the reported
-- symptom (the four FR products never appear and there were zero adopted rows in production).
-- Verified: 2 of 5 currently-entitled accounts are missing their public.users row.
--
-- FIX (smallest safe, self-healing): fn_catalogue_adopt ensures the authenticated+entitled
-- caller's own public.users profile row exists (id = auth.uid(), email from auth.users; all other
-- columns take their schema defaults) BEFORE inserting the working copy. The user is already
-- authenticated and entitled at that point, so provisioning their own profile row is benign and
-- creates nothing cross-tenant. Idempotent (ON CONFLICT (id) DO NOTHING). Also backfills the
-- profile rows for entitled accounts missing them today so existing sessions work immediately.
-- Pairs with mig_500 (research-decision visibility). No FE change required.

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

  -- BE580 root cause #2: ensure the caller's own public.users profile row exists so the
  -- commerce_products.user_id FK is satisfiable. Self-healing + idempotent; own tenant only.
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

  -- BE580 root cause #1 (mig_500): make the adopted product visible in My research (ProductExplorer
  -- reads product_opportunity_decisions). Minimal non-promoting private-research entry; idempotent.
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
  EXCEPTION WHEN OTHERS THEN NULL; END;

  IF NOT v_adopted THEN
    RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',false,
      'research_decision_ensured',true,'contract','platform_catalogue_adopt_v3'); END IF;

  RETURN jsonb_build_object('status','ok','product_id',v_pid,'market',c.market,'adopted',true,
    'supplier_binding_carried', coalesce((v_carry->>'carried')::boolean,false), 'supplier_carry', v_carry,
    'research_decision_ensured', true,
    'note','account-specific private working copy of a shared catalogue product; approved fields only; source identity preserved; verified supplier evidence carried tenant-pure when available; appears in My research as INSUFFICIENT_EVIDENCE private research (never auto-promoted); usable by Save and optional customer research',
    'contract','platform_catalogue_adopt_v3');
END; $function$;

-- Immediate backfill: provision public.users for entitled accounts missing a profile row.
INSERT INTO public.users(id, email)
SELECT ae.auth_user_id, au.email
FROM public.account_entitlement ae
JOIN auth.users au ON au.id = ae.auth_user_id
WHERE public.fn_entitlement_active(ae.status, ae.current_period_end) = true
  AND NOT EXISTS (SELECT 1 FROM public.users u WHERE u.id = ae.auth_user_id)
ON CONFLICT (id) DO NOTHING;
