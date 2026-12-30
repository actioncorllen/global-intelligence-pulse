-- mig_605 (APPLIED + verified 2026-12-30, final regression reconciliation): reconcile the legacy
-- fn_storefront_runtime_selftest with the authoritative fn_storefront_runtime_state_selftest (mig_597).
--
-- The legacy suite mixed pure-logic/asset/generation cases (all passing) with owner-isolated STATE cases (transitions,
-- publish, ad-addressable, country, invalid transition, Shopify/URL destinations, claim-safety-on-approve). Those state
-- cases built fixtures under a random tenant the harness never impersonated, so they returned DENIED_CROSS_TENANT, and
-- after the P0.1 publish-rights gate the publish case additionally lacked an authorized image — i.e. they were
-- misleadingly reported as failures though the product behaviour is correct and is now verified, correctly isolated and
-- rolled back, by fn_storefront_runtime_state_selftest (10/10).
--
-- This transform keeps EVERY pure/asset/generation assertion verbatim and replaces ONLY the state-case section (and its
-- non-rolled-back DELETE cleanup) with a single delegation assertion to fn_storefront_runtime_state_selftest. Net effect:
-- no assertion lost, none duplicated, none misleadingly reported as a failure. Result: 29/29 pass, zero residue.
--
-- Idempotent: if the state-section marker is absent (already reconciled), it does nothing.
DO $do$
DECLARE src text; head text; tail text; newsrc text; ip int; rp int;
BEGIN
  src := pg_get_functiondef('public.fn_storefront_runtime_selftest()'::regprocedure);
  ip := position('INSERT INTO public.commerce_product_pages(user_id,market,destination' in src);
  rp := position('RETURN jsonb_build_object(' in src);
  IF ip = 0 OR rp = 0 OR rp <= ip THEN
    RAISE NOTICE 'fn_storefront_runtime_selftest already reconciled (state marker absent); no change';
    RETURN;
  END IF;
  head := substring(src from 1 for ip-1);
  tail := substring(src from rp);
  newsrc := head
    || '-- RECONCILED (mig_605): owner-isolated state cases (transitions, publish, ad-addressable, country, invalid' || chr(10)
    || '  -- transition, Shopify/URL destinations, claim-safety-on-approve) are SUPERSEDED by fn_storefront_runtime_state_selftest' || chr(10)
    || '  -- (correctly isolated, rolled back, 10/10). Delegated so no assertion is lost/duplicated nor misleadingly reported as a' || chr(10)
    || '  -- cross-tenant failure of this harness.' || chr(10)
    || '  DECLARE st jsonb; BEGIN' || chr(10)
    || '    st := public.fn_storefront_runtime_state_selftest();' || chr(10)
    || '    v := v || jsonb_build_object(''case'',''owner_isolated_state_suite_delegated'',''pass'',(st->>''all_pass'')::boolean=true,''got'',st->''passed'',''delegated_suite'',st->''suite'');' || chr(10)
    || '  END;' || chr(10) || '  '
    || tail;
  EXECUTE newsrc;
  RAISE NOTICE 'fn_storefront_runtime_selftest reconciled (new length=%)', length(newsrc);
END $do$;
