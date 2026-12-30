-- mig_587 (APPLIED + verified 2026-12-30): regression + security selftest for the storefront preview render
-- contract (read-only; no fixtures, no DELETE/INSERT). Validates contract invariants on a given page: non-empty
-- copy (interpolation guard), >=1 benefit and no blank benefit, claim-safety present, checkout never functional,
-- preview/not-published flags, authorization conservatism (no asset may be display_authorized without a
-- FIRST_PARTY_OWNED/SUPPLIER_AUTHORIZED state or an un-revoked ALLOW* rights record), and auth_count <= total.
-- Founder-only. Owner isolation enforced by fn_storefront_preview_contract (user_id = auth.uid()).
-- Verified: dash-cam page ae458526 -> pass (10 checks, 0 failures); bogus page -> not_found_or_not_owned;
-- non-founder caller -> forbidden_founder_only (contract + selftest).
CREATE OR REPLACE FUNCTION public.fn_storefront_preview_contract_selftest(p_page_id uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE c jsonb; fails text[] := '{}';
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  c := public.fn_storefront_preview_contract(p_page_id);
  IF coalesce(c->>'status','') <> 'ok' THEN RETURN jsonb_build_object('status','contract_not_ok','detail',c->>'status'); END IF;

  IF coalesce(btrim(c->'identity'->>'title'),'')='' THEN fails := fails || 'empty_title'; END IF;
  IF coalesce(btrim(c->'content'->'hero'->>'headline'),'')='' THEN fails := fails || 'empty_hero_headline'; END IF;
  IF coalesce(btrim(c->'content'->>'short_description'),'')='' THEN fails := fails || 'empty_short_description'; END IF;
  IF jsonb_array_length(coalesce(c->'content'->'benefits','[]'::jsonb)) < 1 THEN fails := fails || 'no_benefits'; END IF;
  IF EXISTS (SELECT 1 FROM jsonb_array_elements_text(coalesce(c->'content'->'benefits','[]'::jsonb)) x WHERE btrim(x)='')
    THEN fails := fails || 'blank_benefit'; END IF;
  IF EXISTS (SELECT 1 FROM jsonb_array_elements(coalesce(c->'assets','[]'::jsonb)) a
             WHERE (a->>'display_authorized')::boolean
               AND upper(coalesce(a->>'rights_state','')) NOT IN ('FIRST_PARTY_OWNED','SUPPLIER_AUTHORIZED')
               AND NOT EXISTS (SELECT 1 FROM public.commerce_supplier_image_rights ir
                               WHERE ir.image_ref = a->>'source_url'
                                 AND upper(coalesce(ir.decision,'')) IN ('ALLOW','ALLOW_PREVIEW','AUTHORIZED','ALLOWED')
                                 AND ir.revoked_at IS NULL))
    THEN fails := fails || 'unauthorized_asset_marked_authorized'; END IF;
  IF (c->>'assets_display_authorized')::int > (c->>'assets_total')::int THEN fails := fails || 'auth_gt_total'; END IF;
  IF coalesce(c->'claim_safety'->>'no_reviews_fabricated','') <> 'true' THEN fails := fails || 'claim_safety_missing'; END IF;
  IF coalesce(c->'checkout'->>'functional','') <> 'false' THEN fails := fails || 'checkout_functional'; END IF;
  IF coalesce(c->>'preview_only','') <> 'true' OR coalesce(c->>'not_published','') <> 'true' THEN fails := fails || 'not_preview_safe'; END IF;

  RETURN jsonb_build_object('status', CASE WHEN array_length(fails,1) IS NULL THEN 'pass' ELSE 'fail' END,
    'failures', to_jsonb(fails), 'checks', 10, 'page_id', p_page_id,
    'assets_total', c->'assets_total', 'assets_display_authorized', c->'assets_display_authorized',
    'variants_count', c->'variants_count');
END; $function$;

REVOKE ALL ON FUNCTION public.fn_storefront_preview_contract_selftest(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_storefront_preview_contract_selftest(uuid) TO authenticated;
