-- STRATELOQ — BE388 (Unified Supplier Architecture). Fix a demonstrated integration defect.
-- Applied to production via authenticated apply_migration. No provider call here; $0.
--
-- DEFECT (demonstrated with the leather patch 2f6f6101 / CJ 2608261145001630400):
--   The unified supplier architecture supports BOTH discovery pathways:
--     * market-first  : fn_resolve_concrete_supplier_identity -> commerce_concrete_supplier_resolution
--     * supplier-first : fn_resolve_cross_supplier_identity    -> commerce_cross_supplier_identity (EXACT_VARIANT_VERIFIED)
--   But fn_product_supplier_state (the customer-facing state powering the "View Supplier" journey) only read
--   the market-first concrete_resolution table and extended->supplier_refs. A genuinely EXACT_VARIANT_VERIFIED
--   supplier-first binding in commerce_cross_supplier_identity was therefore NOT surfaced — a CJ-native product
--   that passed strict exact-variant verification still displayed "Supplier Not Yet Verified".
--
-- FIX: add commerce_cross_supplier_identity (bound = true AND identity_tier = 'EXACT_VARIANT_VERIFIED') as a THIRD
--   candidate source, consulted only when the market-first concrete_resolution and authoritative supplier_refs
--   produced no candidate. Nothing else changes. The downstream gates are preserved EXACTLY:
--     VERIFIED_SUPPLIER still requires fn_cross_supplier_exact_variant_check(...) = exact AND a founder-RECORDED
--     official supplier URL (fn_resolve_cj_product_url = RESOLVED). A weaker tier (SAME_PRODUCT_IDENTITY,
--     UNVERIFIED, bound=false) is intentionally NOT surfaced, so no other product's state changes and no gate
--     is weakened. Tenant + market isolation preserved (tenant_id=p_tenant, market=v_mkt).

CREATE OR REPLACE FUNCTION public.fn_product_supplier_state(p_tenant uuid, p_product_id uuid, p_market text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_exists boolean; r record; v_has_res boolean := false;
  v_src text; v_pid text; v_cand boolean := false;
  v_plausible boolean := false; v_completed boolean := false; v_ncand int := 0; v_idr text := '';
  v_exact jsonb; v_is_exact boolean := false; v_url jsonb; v_url_ok boolean := false; v_url_text text;
  v_state text; v_label text; v_msg text; v_rec text; v_view boolean := false; v_reason text := null;
  v_sf_tier text := null;  -- BE388: supplier-first binding tier, when surfaced
begin
  if p_tenant is null then
    return jsonb_build_object('state','SUPPLIER_NOT_YET_VERIFIED','label','Supplier Not Yet Verified',
      'message','Supplier checks have not been performed.','view_supplier_allowed',false,'contract','pulse_product_supplier_state_v3'); end if;
  if v_mkt='' then v_mkt:='US'; end if;
  select true into v_exists from public.commerce_products where id=p_product_id and user_id=p_tenant;
  if not found then return jsonb_build_object('state','PRODUCT_NOT_FOUND'); end if;

  select concrete_state, identity_result, bound, selected_supplier, selected_supplier_product_id,
         jsonb_array_length(coalesce(candidates_considered,'[]'::jsonb)) as ncand
    into r from public.commerce_concrete_supplier_resolution
    where tenant_id=p_tenant and opportunity_product_id=p_product_id and market=v_mkt;
  v_has_res := found;
  if v_has_res then
    v_ncand := coalesce(r.ncand,0);
    v_idr := upper(coalesce(r.identity_result,''));
    v_completed := r.concrete_state in ('CONCRETE_RESOLVED','CONCRETE_PRODUCT_AMBIGUOUS');
    if v_idr in ('EXACT_SUPPLIER_IDENTITY_RESOLVED','CONCRETE_PRODUCT_AMBIGUOUS') or coalesce(r.bound,false) then
      v_plausible := true; end if;
  end if;

  if v_has_res and r.selected_supplier_product_id is not null then
    v_src:=lower(coalesce(r.selected_supplier,'cjdropshipping')); v_pid:=r.selected_supplier_product_id; v_cand:=true; v_plausible:=true;
  else
    select lower(ref->>'source'), ref->>'source_product_id' into v_src, v_pid
      from jsonb_array_elements(coalesce((select extended->'supplier_refs' from public.commerce_products where id=p_product_id and user_id=p_tenant),'[]'::jsonb)) ref
      where lower(coalesce(ref->>'match_method','')) in ('authoritative','shared_identifier','gtin','exact_sku','barcode') limit 1;
    if v_pid is not null then v_cand:=true; v_plausible:=true; end if;
  end if;

  -- BE388 (Unified Supplier Architecture): supplier-first fallback. When the market-first concrete_resolution and
  -- authoritative supplier_refs yielded no candidate, surface a genuinely EXACT_VARIANT_VERIFIED supplier-first
  -- binding from commerce_cross_supplier_identity. Strict downstream gates (exact-check + recorded URL) still apply.
  if v_pid is null then
    select lower(coalesce(source,'cjdropshipping')), supplier_product_id, identity_tier
      into v_src, v_pid, v_sf_tier
      from public.commerce_cross_supplier_identity
      where tenant_id=p_tenant and opportunity_product_id=p_product_id and market=v_mkt
        and coalesce(bound,false)=true and upper(coalesce(identity_tier,''))='EXACT_VARIANT_VERIFIED'
      order by updated_at desc nulls last, created_at desc nulls last limit 1;
    if v_pid is not null then v_cand:=true; v_plausible:=true; if v_idr='' then v_idr:=v_sf_tier; end if; end if;
  end if;

  if v_cand and v_pid is not null then
    v_exact := public.fn_cross_supplier_exact_variant_check(p_tenant,p_product_id,v_mkt,v_src,v_pid,false,30);
    v_is_exact := coalesce((v_exact->>'exact')::boolean,false);
    -- BE367: provider-neutral official-URL resolution. CJ unchanged; AliExpress via the shared resolver. A VERIFIED
    -- link requires a founder-RECORDED, origin-validated official URL (RESOLVED); a constructed URL never qualifies.
    if public.fn_supplier_provider_canon(v_src)='CJ' then
      v_url := public.fn_resolve_cj_product_url(v_src,v_pid); v_url_ok := (v_url->>'state')='RESOLVED'; v_url_text := v_url->>'url';
    elsif public.fn_supplier_provider_canon(v_src)='ALIEXPRESS' then
      v_url := public.fn_resolve_supplier_product_url(v_src,v_pid); v_url_ok := (v_url->>'state')='RESOLVED'; v_url_text := v_url->>'url';
    end if;
  end if;

  if v_is_exact and v_url_ok then
    v_state:='VERIFIED_SUPPLIER'; v_label:='Verified Supplier'; v_view:=true;
    v_msg:='Authoritative exact-product and applicable variant verification succeeded, and a working official supplier link is available.'; v_rec:=null;
  elsif v_plausible then
    v_state:='POTENTIAL_SUPPLIER_NOT_VERIFIED'; v_label:='Potential Supplier — Not Verified'; v_view:=false;
    v_reason := case when v_is_exact and not v_url_ok then 'verified_identity_link_pending'
                     when (not v_is_exact) and v_url_ok then 'link_present_identity_unverified'
                     else 'identity_unverified' end;
    v_msg := case when v_reason='verified_identity_link_pending'
                  then 'A possible supplier match has verified identity but no working official supplier link yet, so it is not offered as a verified sourcing action.'
                  else 'A possible supplier match exists, but authoritative exact-product identity has not been confirmed. It is shown as a candidate only.' end;
    v_rec := 'Candidate only — verify the exact product, applicable variant and a working supplier link before relying on it for sourcing.';
  elsif v_has_res and v_completed then
    v_state:='SUPPLIER_UNKNOWN'; v_label:='Supplier Unknown'; v_view:=false;
    v_msg:='We couldn''t verify a supplier for this product through Strateloq''s connected supplier sources.';
    v_rec:='Source this product independently or contact a supplier directly to verify availability, specifications, pricing and delivery.';
  else
    v_state:='SUPPLIER_NOT_YET_VERIFIED'; v_label:='Supplier Not Yet Verified'; v_view:=false;
    v_msg:='Supplier checks for this product are pending or have not been completed. This does not mean no supplier exists.';
    v_rec:='Supplier verification is pending. You can still research, save, compare and monitor this product.';
  end if;

  return jsonb_build_object('state',v_state,'label',v_label,'message',v_msg,'recommendation',v_rec,
    'view_supplier_allowed',v_view,'supplier_url', case when v_view then v_url_text else null end,
    'candidate', jsonb_build_object('plausible_match', v_plausible, 'explicit_candidate', v_cand, 'source', v_src,
       'supplier_product_id', v_pid, 'candidates_considered', v_ncand, 'identity_result', nullif(v_idr,''),
       'exact_verified', v_is_exact, 'url_resolved', v_url_ok, 'reason', v_reason,
       'supplier_first_tier', v_sf_tier),
    'checks_performed', (v_has_res OR v_cand), 'checks_completed', (v_completed OR v_is_exact), 'market', v_mkt,
    'discovery_access','UNAFFECTED',
    'note','Verified supplier is OPTIONAL for discovery/research/save/compare/monitor. "View Supplier" requires an authoritative exact-product (+ applicable variant) match AND a working official supplier URL; a supplier URL is never manufactured.',
    'contract','pulse_product_supplier_state_v3');
end;
$function$;