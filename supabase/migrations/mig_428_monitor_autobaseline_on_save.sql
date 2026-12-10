-- mig_428 — BE389 §3: automatic monitoring enrolment for newly-saved products.
--
-- Demonstrated gap (BE389 production correction): there is no scheduled monitoring job
-- (pg_cron holds only discovery-refresh-reconcile + discovery-subscription-credit-sweep)
-- and save_own_product does not enrol, so a newly-saved product never automatically
-- entered monitoring. The intended design is that a saved product is monitored from the
-- moment it is saved (so its surface can show "Monitored · no changes yet").
--
-- Fix (smallest safe, REUSE the existing non-chargeable pipeline): an AFTER INSERT trigger
-- on saved_products that establishes the monitoring baseline through the EXISTING functions
-- fn_saved_product_evidence_snapshot (STABLE, stored evidence only — NO provider call) ->
-- fn_monitor_apply. Properties:
--   * NON-CHARGEABLE: snapshot reads stored evidence; the only chargeable monitor function
--     (fn_reliability_monitor, which fetches fresh provider evidence) is NOT touched. Ongoing
--     change-detection against fresh evidence remains the existing gated/chargeable operation.
--   * GUARDED: runs only when the (user, product, market) is not already monitored, so
--     re-saving after an unsave never fabricates a change event or disturbs existing history.
--   * BEST-EFFORT: all work is inside a subtransaction whose errors are swallowed, so a
--     baseline failure (e.g. a product with no stored evidence) can never block or fail a save.
--   * No existing save is retro-baselined (AFTER INSERT fires for new saves only); no event is
--     fabricated; no baseline is established merely to pass acceptance.

CREATE OR REPLACE FUNCTION public.fn_saved_product_autobaseline()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_snap jsonb;
BEGIN
  -- Enrol only if not already monitored for this market (idempotent; preserves history).
  IF NOT EXISTS (
    SELECT 1 FROM public.saved_product_monitor_state ms
     WHERE ms.user_id = NEW.user_id
       AND ms.product_id = NEW.product_id
       AND ms.market = NEW.market
  ) THEN
    BEGIN
      v_snap := public.fn_saved_product_evidence_snapshot(NEW.user_id, NEW.product_id, NEW.market, 30);
      IF v_snap IS NOT NULL THEN
        -- First apply = baseline: no prior snapshot, so 0 change events are recorded.
        PERFORM public.fn_monitor_apply(NEW.user_id, NEW.product_id, NEW.market, v_snap, 0.1);
      END IF;
    EXCEPTION WHEN OTHERS THEN
      NULL;  -- never block the save; enrolment is best-effort
    END;
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_saved_product_autobaseline() FROM public, anon, authenticated;

DROP TRIGGER IF EXISTS trg_saved_product_autobaseline ON public.saved_products;
CREATE TRIGGER trg_saved_product_autobaseline
AFTER INSERT ON public.saved_products
FOR EACH ROW
EXECUTE FUNCTION public.fn_saved_product_autobaseline();
