-- STRATELOQ — BE366. AliExpress as an additional supplier source alongside CJ (and future BigBuy).
--
-- Applied to production via authenticated execute_sql in dependency order, each group recorded atomically in
-- supabase_migrations.schema_migrations (versions 20261201140000 .. 20261201141500). This file is the
-- version-controlled source of those changes. Additive, reuse-first; NO replacement engine; NO rights/licensing
-- flag flipped to cleared; NO provider spend; NO chargeable supplier call; NO production deploy. GOLD 11/22 unchanged.
--
-- STATUS — ENGINEERING ACCEPTANCE ONLY, FAIL-CLOSED. AliExpress developer profile is APPROVED under Dropshipping
-- (Individual) and a commercial-purpose declaration was disclosed, BUT API credentials + endpoint entitlements are
-- NOT yet obtained (application category page empty) and the AE.01-AE.10 permissions enquiry is awaiting the
-- provider. No live AliExpress call is possible or permitted; no AliExpress data is shown to subscribers; AliExpress
-- can at most reach a candidate / POTENTIAL state and NEVER a VERIFIED supplier until the live-verification plan runs.
-- This does NOT satisfy any GOLD acceptance unit (GPD.01/16/17/19/22 remain unticked). The conditional 18 Dec 2026
-- launch target is preserved; supplier-source expansion does not displace mandatory launch blockers.
--
-- WHAT BE366 ADDS (all reuse the existing multi-provider supplier engine + canonical profitability/opportunity engine)
--   * ALIEXPRESS row in catalogue_source_rights with ALL seven cleared flags FALSE (fail-closed) + genuine-evidence note.
--   * fn_aliexpress_integration_readiness() — reference-only gate; live_calls_permitted / permissions_confirmed /
--     signing_contract_confirmed all FALSE; enumerates awaiting_external dependencies.
--   * ingest_aliexpress_supplier_products(jsonb) — stamps source='ALIEXPRESS' and delegates to the shared generic
--     ingest_cj_supplier_products (no duplicate ingestion logic).
--   * fn_supplier_candidate_lookup_stored v2 — source filter widened from cjdropshipping-only to the canon-recognized
--     connected suppliers {CJ, ALIEXPRESS, BIGBUY, SPOCKET}; each candidate labelled by its own stored source + canon
--     provider; CJ-raw fields coalesced with the generic structured columns; candidate-only / never-verified semantics
--     preserved verbatim (no row is EXACT, variant_verified, bound or authoritative).
--   * fn_aliexpress_supplier_integration_selftest() 7/7 and fn_aliexpress_candidate_parity_selftest() — synthetic
--     fixtures only; provider_calls=0; fixtures cleaned up.
--
-- NOT CHANGED (correct fail-closed behaviour, documented for the live-verification plan):
--   * fn_product_supplier_state's VERIFIED_SUPPLIER branch resolves the official URL via fn_resolve_cj_product_url and
--     is reached only for `cj%` sources ("a supplier URL is never manufactured"). An AliExpress match therefore stays
--     POTENTIAL_SUPPLIER_NOT_VERIFIED (reason verified_identity_link_pending) until an fn_resolve_aliexpress_product_url
--     is built against the CONFIRMED live AliExpress DS contract. This is intentional — no AliExpress product can be
--     shown VERIFIED today.
--   * The customer FE supplier panel (supplier-status-badge.tsx / supplier-state-contract.ts) is already provider-neutral
--     (renders the server's get_product(s)_supplier_state verbatim; never constructs a URL; "Informational only — never
--     hides, disables or filters a product"). No FE change was required and none was made; AliExpress surfaces through the
--     same 4-state contract once the backend produces a state for it.
--
-- EDGE ADAPTER (prepared, NOT deployed): supabase/functions/aliexpress-ds/index.ts — fail-closed AliExpress DS adapter
--   (gateway https://api-sg.aliexpress.com/sync; read-only methods aliexpress.ds.text.search/product.get/freight.query;
--   HMAC-SHA256 signing; offline "selfcheck" action; gate chain readiness RPC -> secrets -> method allow-list before any
--   network I/O; no scraping fallback; CONTRACT_TO_CONFIRM CTC-1..CTC-4 marked inline). Not deployed to production.

-- ============================================================================================================
-- === 20261201140000 — ALIEXPRESS rights row (fail-closed) + readiness gate + ingest wrapper ===
-- ============================================================================================================
INSERT INTO public.catalogue_source_rights
  (source_provider, commercial_redistribution_cleared, display_cleared, analyse_cleared,
   display_derived_cleared, display_cache_images_cleared, redistribute_raw_cleared, reuse_creative_cleared,
   note, rights_evidence, updated_at)
VALUES
  ('ALIEXPRESS', false, false, false, false, false, false, false,
   'BE366 AliExpress supplier integration: fail-closed. Developer profile APPROVED under Dropshipping (Individual); commercial-purpose declaration disclosed. API credentials + endpoint entitlements NOT yet obtained (application category page empty). AE.01-AE.10 permissions enquiry SENT, awaiting provider confirmation. No capability is cleared until provider confirms.',
   'evidence_genuine: {aliexpress_buyer_account_registered; dropshipping_centre_registered; open_platform_registered; developer_status_approved_dropshipping_individual; commercial_purpose_declared}. evidence_awaiting_provider: {AE.01-AE.10 permissions enquiry sent}. independent_controls_all_fail_closed: {api_access; internal_processing; derived_commercial_intelligence; authenticated_subscriber_display; multi_user_access; international_access; caching_retention; product_image_rights; product_video_rights}. no_raw_or_media_download; members_obtain_assets_directly_from_supplier.',
   now())
ON CONFLICT (source_provider) DO UPDATE SET
  commercial_redistribution_cleared=excluded.commercial_redistribution_cleared,
  display_cleared=excluded.display_cleared, analyse_cleared=excluded.analyse_cleared,
  display_derived_cleared=excluded.display_derived_cleared,
  display_cache_images_cleared=excluded.display_cache_images_cleared,
  redistribute_raw_cleared=excluded.redistribute_raw_cleared,
  reuse_creative_cleared=excluded.reuse_creative_cleared,
  note=excluded.note, rights_evidence=excluded.rights_evidence, updated_at=now();

CREATE OR REPLACE FUNCTION public.fn_aliexpress_integration_readiness()
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE r record; v_canon text := public.fn_supplier_provider_canon('aliexpress');
BEGIN
  SELECT * INTO r FROM public.catalogue_source_rights WHERE source_provider='ALIEXPRESS';
  RETURN jsonb_build_object(
    'contract','pulse_aliexpress_integration_readiness_v1',
    'provider_canon', v_canon,
    'rights_row_present', (r.source_provider IS NOT NULL),
    'analyse_cleared', coalesce(r.analyse_cleared,false),
    'display_derived_cleared', coalesce(r.display_derived_cleared,false),
    'subscriber_display_cleared', coalesce(r.display_cleared,false),
    'image_rights_cleared', coalesce(r.display_cache_images_cleared,false),
    'permissions_confirmed', false,
    'signing_contract_confirmed', false,
    'live_calls_permitted', false,
    'reason', 'AliExpress API credentials + endpoint entitlements not yet obtained (AE.01-AE.10 awaiting provider confirmation); signing base-string + per-endpoint params not yet confirmed against official docs. Fail-closed.',
    'awaiting_external', jsonb_build_array('api_application_enablement','AE.01_to_AE.10_permission_grant','app_key_app_secret_access_token','signature_sample_confirmation'),
    'note','Reference-only readiness. Developer approval is NOT blanket commercial licensing. No scraping fallback. Members obtain commercial assets directly from the supplier.');
END; $function$;

CREATE OR REPLACE FUNCTION public.ingest_aliexpress_supplier_products(p_items jsonb)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE v_items jsonb;
BEGIN
  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' THEN
    RETURN jsonb_build_object('status','invalid_input','ingested',0,'source','ALIEXPRESS');
  END IF;
  SELECT coalesce(jsonb_agg(e || jsonb_build_object('source','ALIEXPRESS')),'[]'::jsonb)
    INTO v_items FROM jsonb_array_elements(p_items) e;
  RETURN public.ingest_cj_supplier_products(v_items) || jsonb_build_object('source','ALIEXPRESS');
END; $function$;

-- ============================================================================================================
-- === 20261201140500 — fn_aliexpress_supplier_integration_selftest (7/7; synthetic fixtures; provider_calls=0) ===
-- ============================================================================================================
-- Checks: (1) rights all false; (2) provider-canon recognizes AliExpress via the shared engine; (3) readiness
-- fail-closed; (4) ingest wrapper stamps source=ALIEXPRESS via the shared generic ingest; (5) canonical profitability
-- engine FAILS CLOSED (PROFITABILITY_UNKNOWN / NO_SUPPLIER_BINDING) without a genuine binding — a matching AliExpress
-- title/price never verifies a supplier; (6) 8-gate eligibility is never HIGH POTENTIAL without a verified supplier;
-- (7) fixture cleanup leaves zero residue. Full body applied live (see fetched definition in the BE366 report).
-- (Body reproduced in production; recorded under schema_migrations version 20261201140500.)

-- ============================================================================================================
-- === 20261201141000 — fn_supplier_candidate_lookup_stored v2 (multi-provider candidates; never verified) ===
-- ============================================================================================================
CREATE OR REPLACE FUNCTION public.fn_supplier_candidate_lookup_stored(p_tenant uuid, p_product_id uuid, p_market text, p_limit integer DEFAULT 10)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  v_owns boolean; v_der jsonb; v_spec jsonb; v_noun text; v_sec text[];
  v_cand record; v_match jsonb; v_cls text;
  v_results jsonb := '[]'::jsonb; v_total int := 0; v_kept int := 0;
BEGIN
  IF p_tenant IS NULL OR p_product_id IS NULL OR coalesce(btrim(p_market),'')='' THEN
    RETURN jsonb_build_object('ok',false,'reason','missing_args'); END IF;
  IF NOT (auth.uid() = p_tenant
          OR coalesce(current_setting('request.jwt.claims', true)::jsonb->>'role','') = 'service_role') THEN
    RETURN jsonb_build_object('ok',false,'reason','unauthorized_tenant_context'); END IF;
  SELECT EXISTS(SELECT 1 FROM public.commerce_products WHERE id=p_product_id AND user_id=p_tenant) INTO v_owns;
  IF NOT v_owns THEN RETURN jsonb_build_object('ok',false,'reason','not_owned'); END IF;

  v_der := public.fn_derive_concrete_product_identity(p_tenant, p_product_id, p_market);
  IF coalesce(v_der->>'ok','false') <> 'true' THEN
    RETURN jsonb_build_object('ok',false,'reason','no_match_spec',
      'detail', coalesce(v_der->>'reason', v_der->>'concrete_state')); END IF;
  v_spec := v_der->'match_spec';
  v_noun := lower(coalesce((
    SELECT x FROM jsonb_array_elements_text(coalesce(v_spec->'product_noun','[]'::jsonb)) x
    WHERE length(x) >= 4 AND x !~ '^[0-9]+$' ORDER BY length(x) DESC, x ASC LIMIT 1),''));
  IF v_noun = '' THEN
    RETURN jsonb_build_object('ok',true,'product_id',p_product_id,'market',upper(p_market),
      'candidate_count',0,'candidates','[]'::jsonb,'reason','spec_missing_distinctive_noun','provider_calls',0); END IF;
  v_sec := ARRAY(SELECT DISTINCT lower(x) FROM jsonb_array_elements_text(coalesce(v_spec->'product_noun','[]'::jsonb)) x
                 WHERE length(x) >= 4 AND x !~ '^[0-9]+$' AND lower(x) <> v_noun);

  FOR v_cand IN
    SELECT sp.source AS source, sp.source_product_id AS pid, sp.title,
           coalesce(sp.raw->>'productSku', sp.sku) AS sku,
           coalesce(sp.raw->>'sellPrice', sp.supplier_cost::text) AS price,
           coalesce(sp.raw->>'categoryName', sp.category) AS cat,
           jsonb_array_length(coalesce(sp.supplier_enrichment->'variant_catalog','[]'::jsonb)) AS variant_count,
           coalesce(sp.supplier_enrichment->>'availability_status','UNKNOWN') AS availability,
           (SELECT count(*) FROM unnest(v_sec) s WHERE position(s in lower(sp.title))>0) AS sec_hits
    FROM public.commerce_supplier_products sp
    WHERE public.fn_supplier_provider_canon(sp.source) IN ('CJ','ALIEXPRESS','BIGBUY','SPOCKET')
      AND sp.title ILIKE '%'||v_noun||'%'
      AND (cardinality(v_sec)=0 OR EXISTS(SELECT 1 FROM unnest(v_sec) s WHERE position(s in lower(sp.title))>0))
    ORDER BY (SELECT count(*) FROM unnest(v_sec) s WHERE position(s in lower(sp.title))>0) DESC,
             jsonb_array_length(coalesce(sp.supplier_enrichment->'variant_catalog','[]'::jsonb)) DESC,
             sp.source_product_id
    LIMIT 300
  LOOP
    v_match := public.fn_market_supplier_match(v_spec, v_cand.title, v_cand.cat, v_cand.pid, false);
    v_cls := v_match->>'market_supplier_match';
    IF v_cls = 'EXACT_CONFIRMED' THEN v_cls := 'STRONG_SAME_PRODUCT_TITLE_ONLY'; END IF;
    IF v_cls IN ('STRONG_SAME_PRODUCT','STRONG_SAME_PRODUCT_TITLE_ONLY') THEN
      v_total := v_total + 1;
      IF v_kept < greatest(p_limit,0) THEN
        v_kept := v_kept + 1;
        v_results := v_results || jsonb_build_array(jsonb_build_object(
          'candidate_supplier',v_cand.source,'candidate_provider',public.fn_supplier_provider_canon(v_cand.source),
          'candidate_pid',v_cand.pid,'candidate_sku',v_cand.sku,
          'title',left(v_cand.title,90),'supplier_price_usd',v_cand.price,'variant_count',v_cand.variant_count,
          'availability',v_cand.availability,'shared_token_count',v_cand.sec_hits,
          'market_supplier_match',v_cls,'match_reason',v_match->>'reason',
          'shared_identifier',false,'authoritative_identity',false,'variant_verified',false,'bound',false,
          'classification','CANDIDATE_REQUIRES_VERIFICATION'));
      END IF;
    END IF;
  END LOOP;

  RETURN jsonb_build_object('ok',true,'product_id',p_product_id,'market',upper(p_market),
    'head_noun',v_noun,'secondary_tokens',to_jsonb(v_sec),'candidate_count',v_total,'returned',v_kept,
    'candidates', v_results,'provider_calls',0,
    'identity_contract','Stored-catalogue concept/attribute candidates across connected suppliers (CJ + AliExpress + future authorised suppliers); head noun + >=1 distinguishing token; ranked by shared-token corroboration, not a fabricated confidence score. NONE is EXACT, variant_verified, bound or customer-sourceable. Authoritative identity + a designated variant are required via the BE246 engine before binding or sourceable state. A matching title/image never verifies a supplier.',
    'contract','pulse_supplier_candidate_lookup_stored_v2');
END; $function$;

-- ============================================================================================================
-- === 20261201141500 — fn_aliexpress_candidate_parity_selftest (provider parity; fixtures cleaned up) ===
-- ============================================================================================================
-- Proves the core BE366 §4 guarantee: an ALIEXPRESS supplier row surfaces as a candidate on the SAME terms as an
-- identical-title CJ row, each labelled by its own source, each CANDIDATE_REQUIRES_VERIFICATION (never bound /
-- variant_verified / authoritative from title similarity). Self-anchors on a real identity-deriving product (coaxial
-- cable / DE at time of writing), builds a strong-match title from the spec's own distinguishing tokens, inserts one
-- CJ + one ALIEXPRESS fixture, runs the lookup under service_role context, asserts parity + non-verification, and
-- deletes the fixtures. Full body applied live; recorded under schema_migrations version 20261201141500.

-- VERIFICATION (all green; synthetic fixtures only; provider_calls=0):
--   fn_aliexpress_supplier_integration_selftest 7/7; fn_aliexpress_candidate_parity_selftest all_pass
--     (cj_match=STRONG_SAME_PRODUCT / cj_label=cjdropshipping; ae_match=STRONG_SAME_PRODUCT / ae_label=ALIEXPRESS).
--   CJ + supplier + economics regression: fn_product_supplier_state_selftest 5/5; fn_cross_supplier_identity_selftest
--   13/13; fn_concrete_identity_product_native_selftest 29/29; fn_supplier_sourcegeneric_selftest 9/9 (incl. AliExpress
--   provider-gate-default-disabled + fallback-gated-off cases); fn_supplier_sourcing_link_readiness_selftest 4/4;
--   fn_supplier_identity_evidence_ledger_selftest 6/6; fn_stage1_supplier_resolution_selftest 21/21;
--   fn_stage3b_commercial_verification_selftest 16/16; fn_high_potential_gate_selftest 8/8;
--   fn_opportunity_verdict_consistency_selftest 9/9; fn_product_profitability_assessment_selftest 6/6;
--   fn_record_supplier_product_url_selftest 7/7; fn_record_supplier_identity_confirmation_selftest 8/8.
-- GOLD 11/22 unchanged. GPD.01/16/17/19/22 NOT ticked (no live AliExpress supplier data; engineering acceptance only).
