-- mig_521_be662_ebay_exemption_selftest_rights_reconcile.sql
-- BE662 — correct the eBay exemption selftest's rights expectation.
--
-- fn_ebay_account_deletion_exemption_selftest contained a check
-- ('all_signals_global_safe') that asserted EVERY eBay MARKETPLACE_ACTIVITY signal
-- must be visibility='GLOBAL_SAFE'. That assertion hard-coded the very exposure the
-- BE662 reconciliation (mig_520) removed: eBay Browse data is NOT cleared for
-- subscriber display (eBay API License Agreement reserves it to written approval;
-- all publication dimensions FALSE). Marketplace-activity signals are internal-only.
--
-- Corrected check ('ebay_not_subscriber_exposed'): NO global-owned eBay signal may be
-- GLOBAL_SAFE (subscriber-readable). This now LOCKS the fail-closed posture — the test
-- fails if eBay data is ever re-exposed to the subscriber shared pool. Every other
-- check is preserved verbatim. No evidence changed; retained corpus still internal.

CREATE OR REPLACE FUNCTION public.fn_ebay_account_deletion_exemption_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v jsonb := '[]'::jsonb;
  n_pass int := 0; n_fail int := 0;
  v_prod uuid;
  v_dry jsonb; v_disabled jsonb;
  v_pii_key_hits int; v_exposed int; v_legacy int; v_total_sig int;
  v_rights_open int;
  c_pii text := '(seller|username|user_?id|buyer|e[-_]?mail|member|feedback|selleraccount)';
BEGIN
  SELECT count(*) INTO v_total_sig FROM public.commerce_signals
    WHERE signal_type='MARKETPLACE_ACTIVITY'
      AND (provenance->>'source' ILIKE '%EBAY%' OR dedup_key LIKE 'ebay:%');

  v_disabled := public.fn_ebay_ingest_marketplace_candidates(
     public.fn_global_intelligence_uid(), 'IE', NULL, 5,
     jsonb_build_array(jsonb_build_object('itemId','v1|selftest|0','title','selftest probe',
       'price', jsonb_build_object('value','1.00'))), true);
  IF (v_disabled->>'status') = 'ADAPTER_DISABLED'
  THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; v := v || jsonb_build_object('check','adapter_disabled_fail_closed','got',v_disabled); END IF;

  SELECT id INTO v_prod FROM public.commerce_products ORDER BY created_at LIMIT 1;
  v_dry := public.fn_ingest_ebay_listings(v_prod, 'EBAY_US',
     jsonb_build_array(jsonb_build_object(
       'itemId','v1|selftest-seller|0','title','selftest listing',
       'price', jsonb_build_object('value','9.99','currency','USD'),
       'seller', jsonb_build_object('username','selftest_seller','feedbackScore',4321,'feedbackPercentage','99.5'),
       'itemWebUrl','https://www.ebay.com/itm/0')),
     true);
  IF coalesce((v_dry->>'seller_fields_seen_but_not_persisted')::int,0) >= 1
     AND coalesce((v_dry->>'ingested_signals')::int,0) = 0
     AND (v_dry->>'dry_run') = 'true'
  THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; v := v || jsonb_build_object('check','seller_observed_not_persisted','got',v_dry); END IF;

  SELECT count(*) INTO v_pii_key_hits FROM (
     SELECT k FROM public.commerce_signals s, jsonb_object_keys(coalesce(s.value,'{}'::jsonb)) k
       WHERE s.signal_type='MARKETPLACE_ACTIVITY' AND (s.provenance->>'source' ILIKE '%EBAY%' OR s.dedup_key LIKE 'ebay:%')
     UNION ALL
     SELECT k FROM public.commerce_signals s, jsonb_array_elements(case when jsonb_typeof(s.evidence)='array' then s.evidence else '[]'::jsonb end) ev, jsonb_object_keys(ev) k
       WHERE s.signal_type='MARKETPLACE_ACTIVITY' AND (s.provenance->>'source' ILIKE '%EBAY%' OR s.dedup_key LIKE 'ebay:%')
     UNION ALL
     SELECT k FROM public.commerce_signals s, jsonb_object_keys(coalesce(s.provenance,'{}'::jsonb)) k
       WHERE s.signal_type='MARKETPLACE_ACTIVITY' AND (s.provenance->>'source' ILIKE '%EBAY%' OR s.dedup_key LIKE 'ebay:%')
  ) allk WHERE allk.k ~* c_pii;
  IF v_pii_key_hits = 0
  THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; v := v || jsonb_build_object('check','persisted_corpus_no_pii_keys','pii_key_hits',v_pii_key_hits); END IF;

  -- BE662/mig_521: eBay marketplace activity is NOT cleared for subscriber display.
  -- No global-owned eBay signal may be GLOBAL_SAFE (subscriber-readable shared pool).
  SELECT count(*) INTO v_exposed FROM public.commerce_signals
    WHERE signal_type='MARKETPLACE_ACTIVITY' AND (provenance->>'source' ILIKE '%EBAY%' OR dedup_key LIKE 'ebay:%')
      AND user_id = public.fn_global_intelligence_uid()
      AND coalesce(visibility,'') = 'GLOBAL_SAFE';
  IF v_exposed = 0
  THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; v := v || jsonb_build_object('check','ebay_not_subscriber_exposed','subscriber_exposed',v_exposed); END IF;

  SELECT count(*) INTO v_rights_open FROM public.catalogue_source_rights
    WHERE source_provider IN ('EBAY','EBAY_MARKETPLACE')
      AND (coalesce(analyse_cleared,false) OR coalesce(display_cleared,false)
           OR coalesce(display_derived_cleared,false) OR coalesce(display_cache_images_cleared,false)
           OR coalesce(redistribute_raw_cleared,false) OR coalesce(commercial_redistribution_cleared,false));
  IF v_rights_open = 0
  THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; v := v || jsonb_build_object('check','rights_fail_closed','open_flags_rows',v_rights_open); END IF;

  SELECT count(*) INTO v_legacy FROM public.commerce_signals
    WHERE signal_type='MARKETPLACE_ACTIVITY' AND (provenance->>'source' ILIKE '%EBAY%' OR dedup_key LIKE 'ebay:%')
      AND provenance::text ~* '(finding[_/ ]?api|findItemsByKeywords|shopping[_/ ]?api|GetSingleItem|trading[_/ ]?api|GetOrders)';
  IF v_legacy = 0
  THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; v := v || jsonb_build_object('check','no_legacy_api_provenance','legacy_hits',v_legacy); END IF;

  RETURN jsonb_build_object(
    'suite','ebay_account_deletion_exemption',
    'total', n_pass+n_fail,
    'passed', n_pass,
    'failed', n_fail,
    'all_pass', (n_fail=0),
    'ebay_signal_corpus', v_total_sig,
    'note','Locks the eBay account-deletion EXEMPTION basis (no marketplace-user PII persisted; seller fields observed-not-persisted) + fail-closed adapter/rights + Browse-API-only (no legacy API) + BE662: eBay marketplace activity is internal-only, never subscriber-exposed (not GLOBAL_SAFE). Net-zero: dry-run + disabled-market probes only; no writes, no provider calls.',
    'failures', v);
END; $function$;
