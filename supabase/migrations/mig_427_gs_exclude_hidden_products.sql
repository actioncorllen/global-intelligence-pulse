-- mig_427 — GLOBAL SEARCH ACCEPTANCE CORRECTION: exclude discovery-unavailable products.
--
-- Defect (founder production testing): global search returned a historical product
-- (efca8b59-d814-404b-be1b-65e833fab9b8, "over door shoe organizer", source_store='reddit')
-- whose destination page (/workspace/product-markets/{id} -> fn_product_country_explorer)
-- rejected it with "This product is not available in your workspace." i.e. an availability
-- mismatch: the search PRODUCT branch returned every owned commerce_products row, but the
-- destination explorer only serves products that are AVAILABLE in the tenant's discovery
-- (active discovery sources; not retired/legacy/problem-sourced/hidden records).
--
-- Root cause (diagnosed live, read-only): the product's row carries evaluations (7) and
-- decisions (6), so neither existence gate explains it. The destination's authoritative
-- availability predicate is the discovery-reader helper public.fn_discovery_product_hidden
-- (tenant, product_id) — a STABLE, SECURITY DEFINER, read-only function already used by the
-- Discovery list fn_product_explorer. A live correlation over all source_store groups showed
-- fn_discovery_product_hidden = true  <=>  fn_product_country_explorer status = 'not_found'
-- (100% clean inverse): hidden for reddit / industry_blog / fastmoss(retired) / raw-dataforseo
-- / null, not hidden for cjdropshipping / dataforseo_merchant / kalodata.
--
-- Fix (smallest safe, reuse the destination's own authoritative rule): gate ONLY the PRODUCT
-- branch of fn_workspace_search with `NOT public.fn_discovery_product_hidden(v_uid, cp.id)`,
-- so active-product-search results correspond to records the authenticated user can actually
-- open. v_uid is the caller, matching the destination explorer, which resolves as auth.uid().
--
-- Deliberately NOT gated (availability consistency = each domain matches ITS destination):
--   * saved_product / monitored_product -> destination /workspace/my-products. The My Products
--     readers (get_own_saved_products, fn_monitor_saved_products) do NOT filter hidden, so saved
--     and monitoring HISTORY stays accessible there. Gating here would erase that history.
--   * problem_cluster / problem_candidate -> destination /workspace/problems. The reported
--     "over door shoe organizer" remains reachable as its P2P candidate at its legitimate
--     historical destination (Problems) — exactly as the founder asked.
--
-- No records are deleted, restored, or altered; no obsolete product is resurrected; no release
-- gate is bypassed or security weakened. Function body is otherwise identical to mig_426.

CREATE OR REPLACE FUNCTION public.fn_workspace_search(p_query text, p_limit integer DEFAULT 20)
RETURNS TABLE(record_type text, record_id text, title text, subtitle text, country text, destination text, rank integer)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_gi  uuid := public.fn_global_intelligence_uid();
  v_q   text := btrim(coalesce(p_query, ''));
  v_full text;
  v_toks text[];
  v_lim int := least(greatest(coalesce(p_limit, 20), 1), 50);
BEGIN
  IF v_uid IS NULL THEN RETURN; END IF;
  IF length(v_q) < 2 THEN RETURN; END IF;

  v_full := '%' || lower(v_q) || '%';
  SELECT array_agg('%' || t || '%')
    INTO v_toks
    FROM (SELECT DISTINCT lower(w) AS t
            FROM regexp_split_to_table(v_q, '\s+') AS w
           WHERE length(w) >= 2) s;
  IF v_toks IS NULL THEN RETURN; END IF;

  RETURN QUERY
  WITH hits AS (
    -- 1. Product Discovery / My Research / Supplier Research (own + GLOBAL_SAFE shared),
    --    gated to products the caller can actually open: NOT discovery-hidden (same
    --    authoritative availability rule the destination fn_product_country_explorer uses).
    SELECT 'product'::text AS rt, cp.id::text AS rid,
           cp.title AS ttl, coalesce(nullif(cp.category, ''), 'Product') AS sub,
           upper(coalesce(cp.extended->>'market', '')) AS ctry,
           '/workspace/product-markets/' || cp.id::text AS dest,
           (CASE WHEN lower(coalesce(cp.title, '')) LIKE v_full THEN 0 ELSE 1 END) AS rnk,
           length(coalesce(cp.title, '')) AS ln
      FROM public.commerce_products cp
     WHERE (cp.user_id = v_uid OR (cp.user_id = v_gi AND cp.visibility = 'GLOBAL_SAFE'))
       AND lower(coalesce(cp.title, '') || ' ' || coalesce(cp.product_identity, '')) LIKE ALL (v_toks)
       AND NOT public.fn_discovery_product_hidden(v_uid, cp.id)
    UNION ALL
    -- 2. Saved Products (destination My Products — history preserved; NOT availability-gated)
    SELECT 'saved_product', cp.id::text, cp.title, 'Saved product',
           upper(coalesce(sp.market, '')), '/workspace/my-products',
           (CASE WHEN lower(coalesce(cp.title, '')) LIKE v_full THEN 0 ELSE 1 END),
           length(coalesce(cp.title, ''))
      FROM public.saved_products sp
      JOIN public.commerce_products cp ON cp.id = sp.product_id
     WHERE sp.user_id = v_uid
       AND lower(coalesce(cp.title, '')) LIKE ALL (v_toks)
    UNION ALL
    -- 3. Monitoring (destination My Products — history preserved; NOT availability-gated)
    SELECT 'monitored_product', cp.id::text, cp.title, 'Monitoring',
           upper(coalesce(ms.market, '')), '/workspace/my-products',
           (CASE WHEN lower(coalesce(cp.title, '')) LIKE v_full THEN 0 ELSE 1 END),
           length(coalesce(cp.title, ''))
      FROM public.saved_product_monitor_state ms
      JOIN public.commerce_products cp ON cp.id = ms.product_id
     WHERE ms.user_id = v_uid
       AND lower(coalesce(cp.title, '')) LIKE ALL (v_toks)
    UNION ALL
    -- 4. Problem-to-Product clusters (destination Problems — preserved; NOT availability-gated)
    SELECT 'problem_cluster', pc.id::text,
           coalesce(nullif(pc.canonical_problem, ''), nullif(pc.problem_summary, ''), 'Problem cluster'),
           'Problem cluster',
           upper(coalesce(pc.market, '')), '/workspace/problems',
           (CASE WHEN lower(coalesce(pc.canonical_problem, '')) LIKE v_full THEN 0 ELSE 1 END),
           length(coalesce(pc.canonical_problem, pc.problem_summary, ''))
      FROM public.commerce_problem_clusters pc
     WHERE pc.tenant_id = v_uid
       AND lower(coalesce(pc.canonical_problem, '') || ' ' || coalesce(pc.problem_summary, '')) LIKE ALL (v_toks)
    UNION ALL
    -- 5. Problem-to-Product solution candidates ("over door shoe organizer" routes here)
    SELECT 'problem_candidate', sc.id::text, sc.candidate_term, 'Problem→Product candidate',
           upper(coalesce(pc.market, '')), '/workspace/problems',
           (CASE WHEN lower(coalesce(sc.candidate_term, '')) LIKE v_full THEN 0 ELSE 1 END),
           length(coalesce(sc.candidate_term, ''))
      FROM public.commerce_problem_solution_candidates sc
      LEFT JOIN public.commerce_problem_clusters pc ON pc.id = sc.problem_cluster_id
     WHERE sc.tenant_id = v_uid
       AND lower(coalesce(sc.candidate_term, '')) LIKE ALL (v_toks)
  )
  SELECT rt, rid, ttl, sub, nullif(ctry, ''), dest, rnk
    FROM hits
   ORDER BY rnk ASC, ln ASC, ttl ASC
   LIMIT v_lim;
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_workspace_search(text, integer) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.fn_workspace_search(text, integer) TO authenticated, service_role;

-- Selftest: carries C1-C5 forward and adds availability-correspondence checks.
--   C6: the DEFECT query ("door shoe organizer") returns NO discovery-hidden product rows
--       for the founder (the reported broken result is excluded), while the P2P candidate
--       still surfaces (C2) at its legitimate Problems destination.
--   C7: a healthy query ("projector") still returns products for the founder AND none of
--       them are discovery-hidden (good products retained; invariant: no broken product link).
CREATE OR REPLACE FUNCTION public.fn_workspace_search_selftest()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_founder uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  v_stranger uuid := '00000000-0000-4000-8000-0000000000ff';
  v_saved_claims text := current_setting('request.jwt.claims', true);
  n_noauth int; n_owner_candidate int; n_stranger_candidate int; n_guard int; n_owner_product int;
  n_defect_hidden_products int; n_projector_products int; n_projector_hidden_products int;
  checks jsonb := '[]'::jsonb; passed int := 0; failed int := 0;
BEGIN
  -- 1. fail-closed when unauthenticated
  PERFORM set_config('request.jwt.claims', '', true);
  SELECT count(*) INTO n_noauth FROM public.fn_workspace_search('door shoe organizer', 20);

  -- 2. owner finds the real P2P candidate (acceptance case)
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_founder::text)::text, true);
  SELECT count(*) INTO n_owner_candidate
    FROM public.fn_workspace_search('door shoe organizer', 20)
   WHERE record_type = 'problem_candidate';

  -- 3. owner finds their own products (sanity)
  SELECT count(*) INTO n_owner_product
    FROM public.fn_workspace_search('projector', 20)
   WHERE record_type = 'product';

  -- 4. min-length guard
  SELECT count(*) INTO n_guard FROM public.fn_workspace_search('d', 20);

  -- 6. the defect query returns no discovery-HIDDEN product rows (reported broken result excluded)
  SELECT count(*) INTO n_defect_hidden_products
    FROM public.fn_workspace_search('door shoe organizer', 20) r
   WHERE r.record_type = 'product'
     AND public.fn_discovery_product_hidden(v_founder, r.record_id::uuid);

  -- 7. a healthy query still returns products, and none of them are discovery-hidden
  SELECT count(*),
         count(*) FILTER (WHERE public.fn_discovery_product_hidden(v_founder, r.record_id::uuid))
    INTO n_projector_products, n_projector_hidden_products
    FROM public.fn_workspace_search('projector', 20) r
   WHERE r.record_type = 'product';

  -- 5. tenant isolation: a stranger uid cannot see the founder-private P2P candidate
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_stranger::text)::text, true);
  SELECT count(*) INTO n_stranger_candidate
    FROM public.fn_workspace_search('door shoe organizer', 20)
   WHERE record_type = 'problem_candidate';

  PERFORM set_config('request.jwt.claims', coalesce(v_saved_claims, ''), true);

  checks := jsonb_build_array(
    jsonb_build_object('check', 'C1_failclosed_no_auth_zero_rows', 'ok', (n_noauth = 0), 'rows', n_noauth),
    jsonb_build_object('check', 'C2_owner_finds_p2p_candidate',   'ok', (n_owner_candidate >= 1), 'rows', n_owner_candidate),
    jsonb_build_object('check', 'C3_owner_finds_own_products',    'ok', (n_owner_product >= 1), 'rows', n_owner_product),
    jsonb_build_object('check', 'C4_min_length_guard_zero_rows',  'ok', (n_guard = 0), 'rows', n_guard),
    jsonb_build_object('check', 'C5_tenant_isolation_stranger_zero', 'ok', (n_stranger_candidate = 0), 'rows', n_stranger_candidate),
    jsonb_build_object('check', 'C6_defect_query_no_hidden_product_rows', 'ok', (n_defect_hidden_products = 0), 'rows', n_defect_hidden_products),
    jsonb_build_object('check', 'C7_healthy_products_present_none_hidden', 'ok', (n_projector_products >= 1 AND n_projector_hidden_products = 0), 'rows', n_projector_products, 'hidden', n_projector_hidden_products)
  );
  SELECT count(*) FILTER (WHERE (c->>'ok')::boolean), count(*) FILTER (WHERE NOT (c->>'ok')::boolean)
    INTO passed, failed FROM jsonb_array_elements(checks) c;

  RETURN jsonb_build_object('ok', (failed = 0), 'passed', passed, 'failed', failed, 'total', passed + failed,
    'checks', checks, 'contract', 'pulse_workspace_search_selftest_v2',
    'note', 'zero-mutation; simulates callers via request.jwt.claims; no inserts, no provider calls');
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_workspace_search_selftest() FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_workspace_search_selftest() TO service_role;
