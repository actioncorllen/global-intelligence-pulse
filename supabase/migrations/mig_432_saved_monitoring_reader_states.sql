-- mig_432 — BE389 §5/§6: make the per-product monitoring-status reader scope to CURRENTLY-SAVED
-- products and expose honest, distinct status facets.
--
-- §6: previously get_own_saved_product_monitoring read saved_product_monitor_state alone, so an
-- unsaved product's retained history would still report as "monitored". Now it INNER JOINs
-- saved_products, so monitoring status is reported only while the product is still saved. unsave_own_product
-- deletes only the saved_products row (monitor_state + events are retained per existing retention), so this
-- join makes "removing a saved product stops active monitoring display while preserving history". The
-- recurring sweep (fn_monitor_saved_products) also iterates saved_products, so an unsaved product is no
-- longer re-checked either.
--
-- §5: the reader exposes distinct facets so status is never over-claimed as continuous monitoring from a
-- baseline alone: baseline_established, last_checked_at, stale (last check older than 2 days, i.e. the daily
-- sweep has not refreshed it), change_count, and a derived state in {MONITORED, STALE, CHANGES_DETECTED}.
-- A saved product with no row here is "monitoring not established" (shown by the FE as pending). Additive,
-- backward-compatible fields (the deployed decoder reads product_id/market/monitored/change_count only).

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
    RETURN jsonb_build_object('status','unauthenticated','contract','pulse_saved_monitoring_v2','items','[]'::jsonb);
  END IF;
  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'product_id', ms.product_id,
           'market', ms.market,
           'monitored', true,
           'baseline_established', true,
           'last_checked_at', ms.last_checked_at,
           'last_reliable', ms.last_reliable,
           'last_reliable_at', ms.last_reliable_at,
           'stale', (ms.last_checked_at < now() - interval '2 days'),
           'change_count', cc.n,
           'state', CASE WHEN cc.n > 0 THEN 'CHANGES_DETECTED'
                         WHEN ms.last_checked_at < now() - interval '2 days' THEN 'STALE'
                         ELSE 'MONITORED' END
         ) ORDER BY ms.last_checked_at DESC), '[]'::jsonb)
    INTO v_items
    FROM public.saved_product_monitor_state ms
    JOIN public.saved_products sp
      ON sp.user_id = ms.user_id AND sp.product_id = ms.product_id AND sp.market = ms.market
    LEFT JOIN LATERAL (
      SELECT count(*)::int AS n FROM public.saved_product_monitor_events ev
       WHERE ev.user_id = ms.user_id AND ev.product_id = ms.product_id AND ev.market = ms.market
    ) cc ON true
   WHERE ms.user_id = v_uid
     AND (p_market IS NULL OR ms.market = p_market);
  RETURN jsonb_build_object('status','ok','contract','pulse_saved_monitoring_v2','items', v_items);
END;
$function$;

REVOKE ALL ON FUNCTION public.get_own_saved_product_monitoring(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.get_own_saved_product_monitoring(text) TO authenticated, service_role;