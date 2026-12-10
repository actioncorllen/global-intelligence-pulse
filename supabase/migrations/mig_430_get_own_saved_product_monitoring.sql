-- mig_430 — BE389 §2/§3: authenticated per-product monitoring-STATUS reader for the Saved
-- Products (research) collection surface.
--
-- Why: the only authenticated monitoring readers today are fn_get_saved_product_monitor_events
-- (the CHANGE list) and fn_monitor_saved_products (a VOLATILE run-driver that writes and returns
-- only an aggregate summary). Neither gives per-product monitoring STATUS for display, so a
-- monitored product with zero detected changes could not show "Monitored · no changes yet"
-- (BE389 §3). This adds a thin, READ-ONLY projection over the EXISTING monitoring records
-- (saved_product_monitor_state + saved_product_monitor_events). It is NOT a duplicate saved-products
-- architecture: it is the missing display reader, a sibling of fn_get_saved_product_monitor_events,
-- and it leaves get_own_saved_products (the Discovery save-toggle reader) untouched.
--
-- Properties: STABLE (no writes, no provider call — NON-CHARGEABLE), SECURITY DEFINER, tenant-scoped
-- to auth.uid(), optional market filter, fail-closed when unauthenticated.

CREATE OR REPLACE FUNCTION public.get_own_saved_product_monitoring(p_market text DEFAULT NULL)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_items jsonb;
BEGIN
  IF v_uid IS NULL THEN
    RETURN jsonb_build_object('status','unauthenticated','contract','pulse_saved_monitoring_v1','items','[]'::jsonb);
  END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'product_id', ms.product_id,
           'market', ms.market,
           'monitored', true,
           'last_checked_at', ms.last_checked_at,
           'last_reliable', ms.last_reliable,
           'last_reliable_at', ms.last_reliable_at,
           'change_count', (SELECT count(*) FROM public.saved_product_monitor_events ev
                             WHERE ev.user_id = ms.user_id AND ev.product_id = ms.product_id AND ev.market = ms.market)
         ) ORDER BY ms.last_checked_at DESC), '[]'::jsonb)
    INTO v_items
    FROM public.saved_product_monitor_state ms
   WHERE ms.user_id = v_uid
     AND (p_market IS NULL OR ms.market = p_market);
  RETURN jsonb_build_object('status','ok','contract','pulse_saved_monitoring_v1','items', v_items);
END;
$function$;

REVOKE ALL ON FUNCTION public.get_own_saved_product_monitoring(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_own_saved_product_monitoring(text) TO authenticated, service_role;
