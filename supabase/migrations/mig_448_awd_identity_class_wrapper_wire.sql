-- mig_448 — AWD.01 §3: surface the honest identity classification on the subscriber-facing reader.
-- Applied to prod via Supabase MCP as migration "awd01_identity_class_wrapper_wire" (2026-12-12).
--
-- Smallest safe correction: the auth-gated 2-arg wrapper fn_ecommerce_product_intelligence attaches
-- fn_awd_identity_class (mig_447) to product_identity.awd_identity_class, so the Product Research display
-- can never present a generic category SPECIFICATION as an independently-verified exact product. This does
-- NOT modify the 12KB keystone core reader (fn_ecommerce_product_intelligence_core) — its state token and
-- all existing selftests are preserved. Additive only; search_path='' so every reference is schema-qualified.

create or replace function public.fn_ecommerce_product_intelligence(p_product_id uuid, p_market text)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare v_uid uuid := auth.uid(); v_res jsonb;
begin
  if v_uid is null then return jsonb_build_object('status','unauthenticated'); end if;
  if public.fn_discovery_product_hidden(v_uid, p_product_id) then
    return jsonb_build_object('status','not_found');
  end if;
  v_res := public.fn_ecommerce_product_intelligence_core(v_uid, p_product_id, p_market);
  -- AWD.01 §3: attach honest category-vs-exact classification (additive). Category-level research and
  -- generic category specifications are explicitly distinguished from independently-verified exact products.
  if jsonb_typeof(v_res) = 'object' and v_res ? 'product_identity' then
    v_res := jsonb_set(v_res, '{product_identity,awd_identity_class}',
             public.fn_awd_identity_class(v_uid, p_product_id, p_market), true);
  end if;
  return v_res;
end;
$function$;
