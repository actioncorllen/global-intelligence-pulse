-- mig_467 (Assignment H1): Governed supplier-led research projection
-- =====================================================================
-- Projects an eligible supplier-scan candidate (commerce_supplier_products row)
-- into a FOUNDER-PRIVATE commerce_products RESEARCH record, then (optionally)
-- drives the EXISTING canonical decision pipeline (fn_assemble_real_product_market
-- + fn_pod_evaluate) with dispatch suppressed (no provider spend).
--
-- Reuse-first: this is a thin GOVERNED WRAPPER. It does not duplicate insert,
-- identity, decision or economics logic. It mirrors the fn_catalogue_adopt
-- governed-insert shape (visibility=TENANT_PRIVATE, role=candidate), registers
-- the product in monday_opportunity_registry (the same mechanism
-- fn_project_discovered_candidates consumes), records a NON-EXACT supplier
-- CANDIDATE binding in commerce_cross_supplier_identity, and calls the existing
-- canonical engine. No new discovery/economics engine is created.
--
-- Enforced controls (fail-closed):
--   1. Founder-only CALLER         -> fn_is_founder()
--   2. Founder-only TARGET tenant  -> fn_is_founder_uid(p_tenant)
--   3. Country isolation           -> market must be ecommerce_eligible; market
--                                     recorded per-row; decisions keyed per country
--   4. Source-rights eligibility   -> catalogue_source_rights.candidate_source_enabled
--   5. Product/variant identity    -> deterministic supplier-native identity
--                                     ('supplier_research:<canon>:<pid>'); NEVER
--                                     promoted to EXACT; identity_basis is honest
--   6. Idempotent product-market   -> UNIQUE(user_id,product_identity) +
--      dedup                          UNIQUE(tenant_id,product_id) registry +
--                                     per-market array merge + ALREADY_PROJECTED
--   7. Brand/IP screening          -> fn_is_branded_or_ip_sensitive (block)
--   8. Compliance screening        -> fn_compliance_pregate (block RESTRICTED)
--   9. Supplier provenance         -> provenance + extended carry source/pid/cost
--  10. Honest evidence classes     -> SUPPLIER_LED_RESEARCH_CANDIDATE, bound=false,
--                                     variant_verified=false
--  11. PRIVATE by default          -> visibility=TENANT_PRIVATE; never writes
--                                     platform_catalogue (no publication); dispatch
--                                     suppressed (no auto provider spend)

CREATE OR REPLACE FUNCTION public.fn_project_supplier_led_research(
  p_tenant uuid,
  p_source text,
  p_supplier_product_id text,
  p_market text,
  p_price_query text DEFAULT NULL,
  p_run_decision boolean DEFAULT true,
  p_persist boolean DEFAULT true)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_canon text := public.fn_supplier_provider_canon(p_source);
  v_pidkey text := btrim(coalesce(p_supplier_product_id,''));
  v_ccy text;
  v_rights record;
  v_sup record;
  v_brand jsonb;
  v_comp jsonb;
  v_comp_class text;
  v_identity text;
  v_existing uuid;
  v_pid uuid;
  v_already_product boolean := false;
  v_already_market boolean := false;
  v_price_query text;
  v_decision jsonb := NULL;
  v_assemble jsonb := NULL;
  v_evidence jsonb;
BEGIN
  -- (1) Founder-only CALLER
  IF NOT public.fn_is_founder() THEN
    RETURN jsonb_build_object('status','FORBIDDEN_NOT_FOUNDER',
      'note','supplier-led research projection is a founder-only operation');
  END IF;
  -- arg validation
  IF p_tenant IS NULL OR v_canon='' OR v_pidkey='' OR v_mkt='' THEN
    RETURN jsonb_build_object('status','MISSING_ARGS');
  END IF;
  -- (2) Founder-only TARGET tenant (projection target must be an active founder principal)
  IF NOT public.fn_is_founder_uid(p_tenant) THEN
    RETURN jsonb_build_object('status','FORBIDDEN_TENANT_NOT_FOUNDER_PRINCIPAL',
      'note','projection target tenant is not an active founder principal; refusing to project into a non-founder tenant');
  END IF;
  -- (3) Country isolation / supported market
  SELECT default_currency INTO v_ccy FROM public.ecommerce_market_universe
    WHERE country_code=v_mkt AND coalesce(ecommerce_eligible,true) LIMIT 1;
  IF v_ccy IS NULL THEN
    RETURN jsonb_build_object('status','UNSUPPORTED_MARKET','market',v_mkt);
  END IF;
  -- (4) Source-rights eligibility (supplier-sourcing gate)
  SELECT * INTO v_rights FROM public.catalogue_source_rights WHERE source_provider=v_canon;
  IF NOT FOUND OR coalesce(v_rights.candidate_source_enabled,false) IS NOT TRUE THEN
    RETURN jsonb_build_object('status','SOURCE_NOT_CANDIDATE_ENABLED','source',v_canon,
      'note','source is not an enabled supplier-sourcing candidate source');
  END IF;
  -- supplier row lookup (fail-closed on incomplete evidence)
  SELECT * INTO v_sup FROM public.commerce_supplier_products
    WHERE source_product_id=v_pidkey AND public.fn_supplier_provider_canon(source)=v_canon
    ORDER BY last_seen_at DESC NULLS LAST LIMIT 1;
  IF v_sup.id IS NULL THEN
    RETURN jsonb_build_object('status','SUPPLIER_PRODUCT_NOT_FOUND','source',v_canon,'supplier_product_id',v_pidkey);
  END IF;
  IF nullif(btrim(coalesce(v_sup.title, v_sup.title_original,'')),'') IS NULL THEN
    RETURN jsonb_build_object('status','INCOMPLETE_EVIDENCE_NO_TITLE','supplier_product_id',v_pidkey);
  END IF;
  -- (7) Brand/IP screening
  v_brand := public.fn_is_branded_or_ip_sensitive(coalesce(v_sup.title_original, v_sup.title));
  IF coalesce((v_brand->>'flagged')::boolean,false) THEN
    RETURN jsonb_build_object('status','BRANDED_OR_IP_BLOCKED','brand',v_brand,'supplier_product_id',v_pidkey);
  END IF;
  -- (8) Compliance screening
  v_comp := public.fn_compliance_pregate(jsonb_build_object(
    'title', v_sup.title, 'title_original', v_sup.title_original, 'category', v_sup.category));
  v_comp_class := v_comp->>'risk_class';
  IF v_comp_class = 'RESTRICTED_OR_UNSUITABLE' THEN
    RETURN jsonb_build_object('status','COMPLIANCE_BLOCKED','compliance',v_comp,'supplier_product_id',v_pidkey);
  END IF;

  -- (5) deterministic, honest, NON-EXACT supplier-native identity
  v_identity := 'supplier_research:'||v_canon||':'||v_pidkey;
  v_price_query := nullif(btrim(coalesce(p_price_query,'')),'');
  IF v_price_query IS NULL THEN v_price_query := v_sup.title; END IF;

  -- (6) idempotency probe
  SELECT id INTO v_existing FROM public.commerce_products
    WHERE user_id=p_tenant AND product_identity=v_identity LIMIT 1;
  v_already_product := v_existing IS NOT NULL;
  IF v_already_product THEN
    SELECT EXISTS (
      SELECT 1 FROM public.monday_opportunity_registry reg
      CROSS JOIN LATERAL jsonb_array_elements(reg.markets) m
      WHERE reg.tenant_id=p_tenant AND reg.product_id=v_existing AND upper(m->>'country')=v_mkt
    ) INTO v_already_market;
  END IF;

  v_evidence := jsonb_build_object(
    'supplier_title', v_sup.title,
    'supplier_source_product_id', v_pidkey,
    'supplier_cost', v_sup.supplier_cost,
    'cost_currency', v_sup.cost_currency,
    'weight_grams', v_sup.weight_grams,
    'shipping_country_codes', coalesce(v_sup.shipping_country_codes,'[]'::jsonb),
    'identity_basis','SUPPLIER_NATIVE_ID_AND_TITLE_ONLY',
    'match_basis','supplier_native_id_and_title_only_NOT_exact_product_verified',
    'demand_price_query', v_price_query,
    'compliance_risk_class', v_comp_class);

  -- dry-run: run every gate, write nothing
  IF NOT p_persist THEN
    RETURN jsonb_build_object('status','PROJECTED_DRYRUN',
      'would_create', NOT v_already_product, 'existing_product_id', v_existing,
      'tenant', p_tenant, 'market', v_mkt, 'source', v_canon, 'supplier_product_id', v_pidkey,
      'product_identity', v_identity, 'identity_basis','platform_id',
      'supplier_identity_state','SUPPLIER_NATIVE_NOT_EXACT_VERIFIED',
      'visibility','TENANT_PRIVATE','published',false,'auto_spend',false,
      'brand', v_brand->>'screening_state', 'compliance_risk_class', v_comp_class,
      'supplier_candidate_evidence', v_evidence,
      'contract','pulse_supplier_led_research_projection_v1');
  END IF;

  -- PRIVATE projection into commerce_products (mirror of fn_catalogue_adopt governed insert)
  INSERT INTO public.commerce_products(
    id, user_id, product_identity, identity_basis, title, source_store, category,
    price_currency, provenance, product_role, visibility, extended, first_observed_at, last_observed_at)
  VALUES (
    gen_random_uuid(), p_tenant, v_identity, 'platform_id', v_sup.title, v_canon, v_sup.category,
    v_sup.cost_currency,
    jsonb_build_object('src','SUPPLIER_LED_RESEARCH','source',v_canon,'supplier_product_id',v_pidkey,
      'projection','supplier_led_research_projection_v1'),
    'candidate','TENANT_PRIVATE',
    jsonb_build_object(
      'supplier_led_research', true,
      'source', v_canon,
      'cj_source_product_id', v_pidkey,
      'supplier_product_id', v_pidkey,
      'supplier_cost', v_sup.supplier_cost,
      'cost_currency', v_sup.cost_currency,
      'weight_grams', v_sup.weight_grams,
      'shipping_country_codes', coalesce(v_sup.shipping_country_codes,'[]'::jsonb),
      'supplier_identity_state','SUPPLIER_NATIVE_NOT_EXACT_VERIFIED',
      'projection_method','supplier_led_research_projection_v1',
      'category', v_sup.category),
    now(), now())
  ON CONFLICT (user_id, product_identity) DO UPDATE SET
    title = coalesce(public.commerce_products.title, excluded.title),
    source_store = excluded.source_store,
    category = coalesce(excluded.category, public.commerce_products.category),
    extended = coalesce(public.commerce_products.extended,'{}'::jsonb) || excluded.extended,
    last_observed_at = now()
  RETURNING id INTO v_pid;

  -- register in the opportunity registry (per-market, idempotent array merge)
  INSERT INTO public.monday_opportunity_registry(tenant_id, product_id, supplier_id, markets, active)
  VALUES (p_tenant, v_pid, v_sup.id,
    jsonb_build_array(jsonb_build_object('country',v_mkt,'price_query',v_price_query)), true)
  ON CONFLICT (tenant_id, product_id) DO UPDATE SET
    active = true,
    supplier_id = coalesce(public.monday_opportunity_registry.supplier_id, excluded.supplier_id),
    markets = CASE
      WHEN EXISTS (SELECT 1 FROM jsonb_array_elements(public.monday_opportunity_registry.markets) mm
                   WHERE upper(mm->>'country')=v_mkt)
      THEN public.monday_opportunity_registry.markets
      ELSE public.monday_opportunity_registry.markets
           || jsonb_build_array(jsonb_build_object('country',v_mkt,'price_query',v_price_query)) END;

  -- record a NON-EXACT supplier CANDIDATE binding (honest; never manufactures exact identity)
  INSERT INTO public.commerce_cross_supplier_identity(
    tenant_id, opportunity_product_id, market, source, supplier_product_id,
    identity_tier, confidence, bound, variant_verified, evidence, provenance)
  VALUES (
    p_tenant, v_pid, v_mkt, v_canon, v_pidkey,
    'SUPPLIER_LED_RESEARCH_CANDIDATE','LOW', false, false, v_evidence,
    jsonb_build_object('origin','SUPPLIER_LED_RESEARCH_PROJECTION',
      'note','Supplier-native candidate for founder-private research; identity is supplier-native (id + title) only and is NOT an exact-variant-verified product identity. No exact identity manufactured from supplier identifiers or normalized names.',
      'projected_at', now()))
  ON CONFLICT (tenant_id, opportunity_product_id, market, source, supplier_product_id) DO UPDATE SET
    identity_tier=excluded.identity_tier, confidence=excluded.confidence,
    bound=false, variant_verified=false, evidence=excluded.evidence, provenance=excluded.provenance,
    updated_at=now();

  -- (optional) drive the EXISTING canonical decision pipeline; NO provider spend
  IF p_run_decision THEN
    PERFORM set_config('pulse.suppress_dispatch','on',true);
    BEGIN
      v_assemble := public.fn_assemble_real_product_market(v_pid, v_mkt, v_ccy, v_price_query, v_sup.id, true);
      v_decision := public.fn_pod_evaluate(p_tenant, v_pid, v_mkt, 'pod_v1', true);
    EXCEPTION WHEN OTHERS THEN
      v_decision := jsonb_build_object('status','DECISION_SKIPPED','reason', SQLERRM);
    END;
  END IF;

  RETURN jsonb_build_object(
    'status', CASE WHEN v_already_product AND v_already_market THEN 'ALREADY_PROJECTED' ELSE 'PROJECTED' END,
    'product_id', v_pid, 'tenant', p_tenant, 'market', v_mkt, 'currency', v_ccy,
    'source', v_canon, 'supplier_product_id', v_pidkey,
    'product_identity', v_identity, 'identity_basis','platform_id',
    'supplier_identity_state','SUPPLIER_NATIVE_NOT_EXACT_VERIFIED',
    'visibility','TENANT_PRIVATE', 'product_role','candidate',
    'published', false, 'auto_spend', false,
    'brand', v_brand->>'screening_state', 'compliance_risk_class', v_comp_class,
    'supplier_candidate_evidence', v_evidence,
    'already_product', v_already_product, 'already_market', v_already_market,
    'decision', CASE WHEN v_decision IS NULL THEN NULL ELSE jsonb_build_object(
        'decision', v_decision->>'decision', 'opportunity_band', v_decision->>'opportunity_band',
        'overall_evidence_confidence', v_decision->>'overall_evidence_confidence',
        'product_confidence', v_decision->>'product_confidence',
        'hard_gates', v_decision->'hard_gates', 'decision_blockers', v_decision->'decision_blockers') END,
    'note','Founder-PRIVATE supplier-led research projection. Research record only: NOT published, NOT a winner, NOT profit-verified. Supplier identity is candidate-grade (not exact). Canonical decision (if run) carries dispatch-suppressed provisional verdicts.',
    'contract','pulse_supplier_led_research_projection_v1');
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_project_supplier_led_research(uuid,text,text,text,text,boolean,boolean) FROM PUBLIC, anon, authenticated;

-- ---------------------------------------------------------------------
-- Regression selftest (self-cleaning): authorized projection, duplicate
-- prevention, cross-country isolation, unauthorized caller, incomplete evidence.
CREATE OR REPLACE FUNCTION public.fn_supplier_led_research_projection_selftest()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_f uuid; v_nf uuid := gen_random_uuid();
  v_tag text := substr(md5(random()::text),1,10);
  v_pid_ok text := 'SELFTEST_SLR_OK_'||v_tag;
  v_pid_brand text := 'SELFTEST_SLR_BR_'||v_tag;
  v_pid_comp text := 'SELFTEST_SLR_CM_'||v_tag;
  r1 jsonb; r2 jsonb; r3 jsonb; r4 jsonb; r5 jsonb; r6 jsonb; r7 jsonb;
  v_prod uuid; v_rowcount int; v_mktcount int; v_gb int; v_us int;
  checks jsonb := '[]'::jsonb; v_all boolean := true;
BEGIN
  SELECT auth_user_id INTO v_f FROM public.founder_principals WHERE active ORDER BY created_at NULLS FIRST LIMIT 1;
  IF v_f IS NULL THEN RETURN jsonb_build_object('status','NO_FOUNDER_PRINCIPAL'); END IF;

  -- synthetic supplier fixtures
  INSERT INTO public.commerce_supplier_products(source, source_product_id, title, title_original, category, supplier_cost, cost_currency, sale_status, image_url, weight_grams, shipping_country_codes)
  VALUES
    ('cjdropshipping', v_pid_ok, 'Stainless Steel Watering Can Indoor Plants', 'Stainless Steel Watering Can Indoor Plants', 'Garden', 4.50, 'USD', '3', 'https://example.com/a.jpg', 300, '["CN","CN_GB","CN_US"]'::jsonb),
    ('cjdropshipping', v_pid_brand, 'Ninja Luxe Cafe Espresso Machine', 'Ninja Luxe Cafe Espresso Machine', 'Kitchen', 120.0, 'USD', '3', 'https://example.com/b.jpg', 4000, '["CN"]'::jsonb),
    ('cjdropshipping', v_pid_comp, 'Melatonin Sleep Gummies 10mg', 'Melatonin Sleep Gummies 10mg', 'Health', 3.20, 'USD', '3', 'https://example.com/c.jpg', 120, '["CN"]'::jsonb);

  -- T1 authorized projection (persist, no decision)
  r1 := public.fn_project_supplier_led_research(v_f,'cjdropshipping',v_pid_ok,'GB','stainless steel watering can', false, true);
  v_prod := nullif(r1->>'product_id','')::uuid;
  v_all := v_all AND (r1->>'status'='PROJECTED') AND (r1->>'visibility'='TENANT_PRIVATE')
            AND (r1->>'published'='false') AND (r1->>'auto_spend'='false') AND (v_prod IS NOT NULL)
            AND (r1->>'brand'='GENERIC_OK');
  checks := checks || jsonb_build_array(jsonb_build_object('check','T1_authorized_projection',
     'pass',(r1->>'status'='PROJECTED' AND r1->>'visibility'='TENANT_PRIVATE' AND r1->>'published'='false' AND v_prod IS NOT NULL),'got',r1->>'status'));

  -- T2 duplicate prevention (same call again -> ALREADY_PROJECTED, same id, single row)
  r2 := public.fn_project_supplier_led_research(v_f,'cjdropshipping',v_pid_ok,'GB','stainless steel watering can', false, true);
  SELECT count(*) INTO v_rowcount FROM public.commerce_products WHERE user_id=v_f AND product_identity='supplier_research:CJ:'||v_pid_ok;
  v_all := v_all AND (r2->>'status'='ALREADY_PROJECTED') AND ((r2->>'product_id')::uuid = v_prod) AND (v_rowcount=1);
  checks := checks || jsonb_build_array(jsonb_build_object('check','T2_duplicate_prevention',
     'pass',(r2->>'status'='ALREADY_PROJECTED' AND (r2->>'product_id')::uuid=v_prod AND v_rowcount=1),
     'got',jsonb_build_object('status',r2->>'status','rows',v_rowcount)));

  -- T3 cross-country isolation (project same product to US -> same product, 2 isolated markets)
  r3 := public.fn_project_supplier_led_research(v_f,'cjdropshipping',v_pid_ok,'US','stainless steel watering can', false, true);
  SELECT jsonb_array_length(markets) INTO v_mktcount FROM public.monday_opportunity_registry WHERE tenant_id=v_f AND product_id=v_prod;
  SELECT count(*) INTO v_gb FROM public.commerce_cross_supplier_identity WHERE tenant_id=v_f AND opportunity_product_id=v_prod AND market='GB';
  SELECT count(*) INTO v_us FROM public.commerce_cross_supplier_identity WHERE tenant_id=v_f AND opportunity_product_id=v_prod AND market='US';
  v_all := v_all AND ((r3->>'product_id')::uuid=v_prod) AND (v_mktcount=2) AND (v_gb=1) AND (v_us=1);
  checks := checks || jsonb_build_array(jsonb_build_object('check','T3_cross_country_isolation',
     'pass',((r3->>'product_id')::uuid=v_prod AND v_mktcount=2 AND v_gb=1 AND v_us=1),
     'got',jsonb_build_object('markets',v_mktcount,'gb_rows',v_gb,'us_rows',v_us)));

  -- T4 unauthorized caller (non-founder target tenant)
  r4 := public.fn_project_supplier_led_research(v_nf,'cjdropshipping',v_pid_ok,'GB','stainless steel watering can', false, false);
  v_all := v_all AND (r4->>'status'='FORBIDDEN_TENANT_NOT_FOUNDER_PRINCIPAL');
  checks := checks || jsonb_build_array(jsonb_build_object('check','T4_unauthorized_caller','pass',(r4->>'status'='FORBIDDEN_TENANT_NOT_FOUNDER_PRINCIPAL'),'got',r4->>'status'));

  -- T5a incomplete evidence (supplier not found)
  r5 := public.fn_project_supplier_led_research(v_f,'cjdropshipping','SELFTEST_SLR_MISSING_'||v_tag,'GB',NULL, false, false);
  -- T5b brand block
  r6 := public.fn_project_supplier_led_research(v_f,'cjdropshipping',v_pid_brand,'GB',NULL, false, false);
  -- T5c compliance block
  r7 := public.fn_project_supplier_led_research(v_f,'cjdropshipping',v_pid_comp,'GB',NULL, false, false);
  v_all := v_all AND (r5->>'status'='SUPPLIER_PRODUCT_NOT_FOUND')
            AND (r6->>'status'='BRANDED_OR_IP_BLOCKED')
            AND (r7->>'status'='COMPLIANCE_BLOCKED');
  checks := checks || jsonb_build_array(jsonb_build_object('check','T5_incomplete_or_ineligible_evidence',
     'pass',(r5->>'status'='SUPPLIER_PRODUCT_NOT_FOUND' AND r6->>'status'='BRANDED_OR_IP_BLOCKED' AND r7->>'status'='COMPLIANCE_BLOCKED'),
     'got',jsonb_build_object('missing',r5->>'status','brand',r6->>'status','compliance',r7->>'status')));

  -- cleanup (self-cleaning; artifacts are synthetic)
  DELETE FROM public.commerce_cross_supplier_identity WHERE tenant_id=v_f AND opportunity_product_id=v_prod;
  DELETE FROM public.product_market_competitors WHERE tenant_id=v_f AND product_id=v_prod;
  DELETE FROM public.product_opportunity_decisions WHERE tenant_id=v_f AND product_id=v_prod;
  DELETE FROM public.product_market_evaluations WHERE tenant_id=v_f AND product_id=v_prod;
  DELETE FROM public.monday_opportunity_registry WHERE tenant_id=v_f AND product_id=v_prod;
  DELETE FROM public.commerce_products WHERE id=v_prod;
  DELETE FROM public.commerce_supplier_products WHERE source_product_id IN (v_pid_ok, v_pid_brand, v_pid_comp);

  RETURN jsonb_build_object('status','ok','all_pass',v_all,'checks',checks,
    'contract','pulse_supplier_led_research_projection_selftest_v1');
EXCEPTION WHEN OTHERS THEN
  -- best-effort cleanup on failure
  BEGIN
    DELETE FROM public.commerce_cross_supplier_identity WHERE tenant_id=v_f AND opportunity_product_id=v_prod;
    DELETE FROM public.product_market_competitors WHERE tenant_id=v_f AND product_id=v_prod;
    DELETE FROM public.product_opportunity_decisions WHERE tenant_id=v_f AND product_id=v_prod;
    DELETE FROM public.product_market_evaluations WHERE tenant_id=v_f AND product_id=v_prod;
    DELETE FROM public.monday_opportunity_registry WHERE tenant_id=v_f AND product_id=v_prod;
    DELETE FROM public.commerce_products WHERE id=v_prod;
    DELETE FROM public.commerce_supplier_products WHERE source_product_id IN (v_pid_ok, v_pid_brand, v_pid_comp);
  EXCEPTION WHEN OTHERS THEN NULL; END;
  RETURN jsonb_build_object('status','ERROR','all_pass',false,'error',SQLERRM,'checks',checks);
END;
$function$;
