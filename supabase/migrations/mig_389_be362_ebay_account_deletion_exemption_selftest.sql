-- STRATELOQ — BE362. eBay Developer Compliance & API Migration review.
--
-- Adds a compliance self-test that LOCKS (as a re-runnable, regression-protected invariant) the
-- factual basis for Strateloq's eBay Marketplace Account Deletion/Closure Notification EXEMPTION
-- and the fail-closed posture of the (currently disabled, pending-rights) eBay Browse integration.
-- This is the single safe technical deliverable of BE362; it changes NO production behaviour and
-- NO rights/config flag. It does not create a replacement integration or a notification endpoint
-- (none is needed: the exemption applies because no eBay marketplace USER personal data is stored).
--
-- Review findings (recorded in docs/EBAY-DEVELOPER-COMPLIANCE-AND-MIGRATION-BE362.md):
--   * Integration = eBay Buy Browse API v1 (buy/browse/v1/item_summary/search + item/{itemId}),
--     live calls brokered via the n8n "eBay Browse API Probe" workflow using the
--     "Pulse eBay Production" client-credentials keyset. Disabled at the app layer
--     (discovery_provider_market_config.enabled=false for AU/CA/CH/HK/IE; rights all FALSE).
--   * API migration: the only 2027-06-30 decommission on eBay's deprecation register is the
--     Trading API GetOrders call; the other legacy sunsets are also Trading API. Strateloq uses
--     NONE of Trading/Finding/Shopping APIs (0 such rows persisted). Browse API v1 is GA and not
--     deprecated. => no affected endpoints; no code migration required.
--   * Deletion-notification: eBay Browse item_summary/search returns listing data, not eBay
--     marketplace USER (buyer) PII. fn_ingest_ebay_listings persists a PUBLIC-ONLY whitelist and
--     explicitly counts seller fields as "observed but NOT persisted"; the candidate adapter is
--     fail-closed while disabled. 2,079 stored eBay signals carry only whitelist keys, all
--     GLOBAL_SAFE. => the "no eBay user data stored" exemption is factually supported. Submitting
--     the exemption + re-enabling the production keyset are EXTERNAL eBay-account actions (founder).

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
  v_pii_key_hits int; v_non_global int; v_legacy int; v_total_sig int;
  v_rights_open int;
  c_pii text := '(seller|username|user_?id|buyer|e[-_]?mail|member|feedback|selleraccount)';
BEGIN
  -- Fixed-identity corpus of persisted eBay marketplace signals (system/global tenant).
  SELECT count(*) INTO v_total_sig FROM public.commerce_signals
    WHERE signal_type='MARKETPLACE_ACTIVITY'
      AND (provenance->>'source' ILIKE '%EBAY%' OR dedup_key LIKE 'ebay:%');

  -- 1) Adapter is fail-closed while the market is disabled pending written eBay rights.
  v_disabled := public.fn_ebay_ingest_marketplace_candidates(
     public.fn_global_intelligence_uid(), 'IE', NULL, 5,
     jsonb_build_array(jsonb_build_object('itemId','v1|selftest|0','title','selftest probe',
       'price', jsonb_build_object('value','1.00'))), true);
  IF (v_disabled->>'status') = 'ADAPTER_DISABLED'
  THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; v := v || jsonb_build_object('check','adapter_disabled_fail_closed','got',v_disabled); END IF;

  -- 2) Data contract: seller fields are OBSERVED BUT NOT PERSISTED (account-deletion exemption basis).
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

  -- 3) Persisted corpus carries NO seller/member identifier as a JSON KEY (value/evidence/provenance).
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

  -- 4) Every persisted eBay signal is GLOBAL_SAFE (system corpus; never a customer/tenant-private leak).
  SELECT count(*) INTO v_non_global FROM public.commerce_signals
    WHERE signal_type='MARKETPLACE_ACTIVITY' AND (provenance->>'source' ILIKE '%EBAY%' OR dedup_key LIKE 'ebay:%')
      AND coalesce(visibility,'') <> 'GLOBAL_SAFE';
  IF v_non_global = 0
  THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; v := v || jsonb_build_object('check','all_signals_global_safe','non_global',v_non_global); END IF;

  -- 5) Rights are fail-closed: no analyse/display/derived clearance for eBay sources (customer display withheld).
  SELECT count(*) INTO v_rights_open FROM public.catalogue_source_rights
    WHERE source_provider IN ('EBAY','EBAY_MARKETPLACE')
      AND (coalesce(analyse_cleared,false) OR coalesce(display_cleared,false)
           OR coalesce(display_derived_cleared,false) OR coalesce(display_cache_images_cleared,false)
           OR coalesce(redistribute_raw_cleared,false) OR coalesce(commercial_redistribution_cleared,false));
  IF v_rights_open = 0
  THEN n_pass:=n_pass+1; ELSE n_fail:=n_fail+1; v := v || jsonb_build_object('check','rights_fail_closed','open_flags_rows',v_rights_open); END IF;

  -- 6) No legacy-API (Finding/Shopping/Trading) data; eBay provenance is Browse API only.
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
    'note','Locks the eBay account-deletion EXEMPTION basis (no marketplace-user PII persisted; seller fields observed-not-persisted) + fail-closed adapter/rights + Browse-API-only (no legacy API). Net-zero: dry-run + disabled-market probes only; no writes, no provider calls.',
    'failures', v);
END; $function$;
