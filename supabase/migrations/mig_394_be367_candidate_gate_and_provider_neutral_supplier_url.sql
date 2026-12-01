-- STRATELOQ — BE367. Remaining AliExpress engineering: candidate-source enablement gate + provider-neutral
-- supplier URL/verification pathways. Continues BE366 (mig_393, commit 4433b21) and BE367 §2 (commit d24c5df).
--
-- Applied to production via authenticated execute_sql, each group recorded in supabase_migrations.schema_migrations
-- (versions 20261201150000 .. 20261201151500). This file is the version-controlled source. Additive, reuse-first;
-- CJ behaviour preserved exactly; no provider spend; no chargeable call; fail-closed. GOLD 11/22 unchanged;
-- GPD.01/16/17/19/22 NOT ticked (no live AliExpress supplier data — engineering acceptance only).
--
-- ============================================================================================================
-- === 20261201150000 — candidate-source ENABLEMENT gate (closes the BE366 BigBuy/Spocket latent risk) ===
-- ============================================================================================================
-- Risk closed: BE366's fn_supplier_candidate_lookup_stored filtered on a HARDCODED canon set
-- {CJ,ALIEXPRESS,BIGBUY,SPOCKET}, so a stray bigbuy/spocket row could surface candidates although those providers
-- are not onboarded. Fix: gate on an explicit, config-driven candidate_source_enabled flag (deliberate onboarding).
ALTER TABLE public.catalogue_source_rights
  ADD COLUMN IF NOT EXISTS candidate_source_enabled boolean NOT NULL DEFAULT false;
COMMENT ON COLUMN public.catalogue_source_rights.candidate_source_enabled IS
  'BE367: provider is a deliberately-onboarded SUPPLIER source whose stored products may surface as sourcing CANDIDATES (research-only, never verified from this flag). Default FALSE: a provider the canon function merely recognises (e.g. BigBuy, Spocket) cannot expose candidates until explicitly enabled here. SEPARATE from the content-display rights flags.';
UPDATE public.catalogue_source_rights SET candidate_source_enabled = true WHERE source_provider IN ('CJ','ALIEXPRESS');
-- fn_supplier_candidate_lookup_stored v3: the ONLY change from the mig_393 v2 body is the source-filter WHERE clause —
--   FROM: WHERE public.fn_supplier_provider_canon(sp.source) IN ('CJ','ALIEXPRESS','BIGBUY','SPOCKET')
--   TO:   WHERE public.fn_supplier_provider_canon(sp.source) IN (
--           SELECT public.fn_supplier_provider_canon(csr.source_provider)
--           FROM public.catalogue_source_rights csr WHERE csr.candidate_source_enabled)
-- plus contract -> pulse_supplier_candidate_lookup_stored_v3 and an updated identity_contract note. All ranking,
-- labelling-by-source, and candidate-only/never-verified semantics are unchanged. (Full body applied live; recorded
-- under schema_migrations 20261201150000.)
--
-- === 20261201150500 — parity+enablement-gate selftest ===
-- fn_aliexpress_candidate_parity_selftest extended: also inserts a `bigbuy` fixture (same strong-match title) and
-- asserts it is EXCLUDED (canon-recognised but NOT candidate_source_enabled) while identical-title CJ + ALIEXPRESS
-- fixtures still surface with parity (each labelled by its own source, each CANDIDATE_REQUIRES_VERIFICATION, never
-- bound/variant_verified/authoritative). all_pass verified in prod; bigbuy_present=false.
--
-- ============================================================================================================
-- === 20261201151000 — provider-neutral supplier URL + verification wiring (reuse CJ architecture) ===
-- ============================================================================================================
CREATE OR REPLACE FUNCTION public.fn_supplier_official_domain(p_source text)
 RETURNS text LANGUAGE sql IMMUTABLE SET search_path TO '' AS $$
  SELECT CASE public.fn_supplier_provider_canon(p_source)
    WHEN 'CJ' THEN 'cjdropshipping.com'
    WHEN 'ALIEXPRESS' THEN 'aliexpress.com'
    ELSE NULL END;
$$;

CREATE OR REPLACE FUNCTION public.fn_resolve_supplier_product_url(p_source text, p_supplier_product_id text)
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $$
declare
  sup record; v_url text; v_canon text := public.fn_supplier_provider_canon(p_source);
  v_domain text := public.fn_supplier_official_domain(p_source);
  v_origin_ok boolean; v_product_level boolean; v_constructed text;
begin
  if p_source is null or p_supplier_product_id is null then
    return jsonb_build_object('state','INSUFFICIENT_ARGS'); end if;
  if v_domain is null then
    return jsonb_build_object('state','UNSUPPORTED_SOURCE','source',p_source); end if;
  select product_url, supplier_enrichment, updated_at into sup
    from public.commerce_supplier_products
    where source = p_source and source_product_id = p_supplier_product_id;
  if not found then
    return jsonb_build_object('state','SUPPLIER_NOT_FOUND','source',p_source,'supplier_product_id',p_supplier_product_id); end if;
  v_constructed := case v_canon when 'ALIEXPRESS' then 'https://www.aliexpress.com/item/'||p_supplier_product_id||'.html' else null end;
  v_url := nullif(btrim(coalesce(sup.product_url,'')),'');
  if v_url is null then
    return jsonb_build_object('state','UNRESOLVED','cache','miss','reason','no_verified_url_recorded',
      'constructed_candidate_url', v_constructed, 'constructed_is_verified', false,
      'next','record a founder-verified official supplier portal URL via fn_record_supplier_product_url (a constructed URL is never a verified link)',
      'contract','pulse_resolve_supplier_product_url_v1');
  end if;
  v_origin_ok := v_url ilike 'https://%' and v_url ilike '%'||v_domain||'%';
  v_product_level := v_origin_ok and (v_url ilike '%'||p_supplier_product_id||'%' or v_url ilike '%/product%' or v_url ilike '%-p-%' or v_url ilike '%pid=%' or v_url ilike '%/item/%');
  if not (v_origin_ok and v_product_level) then
    return jsonb_build_object('state','INVALID','url',v_url,
      'reason', case when not v_origin_ok then 'not_an_https_'||v_domain||'_url' else 'not_product_level' end,
      'contract','pulse_resolve_supplier_product_url_v1');
  end if;
  return jsonb_build_object('state','RESOLVED','url',v_url,'validated',true,
    'source',p_source,'supplier_product_id',p_supplier_product_id,'provider',v_canon,
    'provenance', coalesce(sup.supplier_enrichment->'product_url_provenance','{}'::jsonb),
    'cache', jsonb_build_object('hit',true,'source','stored_verified_url','cached_at',sup.updated_at),
    'contract','pulse_resolve_supplier_product_url_v1');
end; $$;

-- fn_record_supplier_product_url v2: provider-aware origin via fn_supplier_official_domain (CJ=cjdropshipping.com
-- preserved; now also aliexpress.com) + /item/ product-level pattern; still service_role-only; never invents a URL.
-- (Full body applied live; recorded under 20261201151000; contract pulse_record_supplier_product_url_v2.)
--
-- fn_product_supplier_state: ONLY change from the v3 body is the official-URL resolution branch —
--   FROM: if v_src ilike 'cj%' then v_url := public.fn_resolve_cj_product_url(v_src,v_pid); ... end if;
--   TO:   if   public.fn_supplier_provider_canon(v_src)='CJ'        then v_url := public.fn_resolve_cj_product_url(v_src,v_pid); ...
--         elsif public.fn_supplier_provider_canon(v_src)='ALIEXPRESS' then v_url := public.fn_resolve_supplier_product_url(v_src,v_pid); ... end if;
-- VERIFIED_SUPPLIER still requires BOTH an authoritative exact-variant match AND a RESOLVED (founder-recorded) URL,
-- so an AliExpress match with no recorded link / unverified variant stays POTENTIAL — fail-closed. CJ behaviour and
-- the pulse_product_supplier_state_v3 contract shape are unchanged. (Full body applied live; recorded under 151000.)
--
-- === 20261201151500 — fn_aliexpress_supplier_url_selftest ===
-- Recorder validates aliexpress.com origin + product-level and rejects wrong/cross-provider origins; resolver RESOLVED
-- only after a founder-recorded URL, else UNRESOLVED + a deterministic constructed_candidate_url (constructed_is_verified
-- =false); CJ recorder + legacy resolver preserved. all_pass verified in prod.
--
-- VERIFICATION (all green; synthetic fixtures; provider_calls=0): fn_aliexpress_candidate_parity_selftest all_pass
-- (bigbuy EXCLUDED; CJ+ALIEXPRESS parity); fn_aliexpress_supplier_url_selftest all_pass; fn_product_supplier_state_selftest
-- 5/5; fn_record_supplier_product_url_selftest 7/7; fn_aliexpress_supplier_integration_selftest 7/7;
-- fn_supplier_sourcegeneric_selftest 9/9; fn_supplier_sourcing_link_readiness_selftest 4/4;
-- fn_supplier_identity_evidence_ledger_selftest 6/6; fn_cross_supplier_identity_selftest 13/13.
-- ENABLING candidate processing does NOT grant display rights: ALIEXPRESS candidate_source_enabled=true while every
-- content-rights flag is false and readiness subscriber_display_cleared/live_calls_permitted are false. Tenant isolation
-- enforced: the candidate reader returns not_owned for a cross-tenant product. fn_cross_supplier_exact_variant_check is
-- already source-generic (exact product+variant identity works for AliExpress once a supplier row + authoritative
-- identifiers exist; no change needed).
