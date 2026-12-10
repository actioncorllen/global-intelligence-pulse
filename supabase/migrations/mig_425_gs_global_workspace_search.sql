-- mig_425 — GLOBAL WORKSPACE SEARCH CORRECTION (BE389 acceptance defect)
--
-- Defect: the global workspace search bar (src/components/layout/top-nav.tsx -> SearchBar)
-- is a presentational input with no wiring, and there was NO backend global-search capability.
-- This migration adds the SMALLEST SAFE backend correction: one fail-closed, tenant-isolated,
-- SECURITY DEFINER search RPC over ACCESSIBLE STORED records. It makes NO provider/external
-- calls (stored-only; typing a query can never spend), never merges market evidence across
-- countries (each row carries its own country), and searches only subscriber-accessible
-- domains. Founder-only domains (Creative Studio, My Campaigns) are intentionally NOT searched.
--
-- The Shared Catalogue is NOT duplicated here: it is already searchable via the existing
-- entitlement-gated reader public.fn_catalogue_browse(p_search ...). The frontend reuses that
-- for the catalogue slice and this RPC for the tenant-owned slice.
--
-- Access model mirrored (RLS equivalents, since SECURITY DEFINER bypasses RLS):
--   commerce_products                     : own (user_id = auth.uid()) OR GLOBAL_SAFE global-intelligence
--   saved_products / monitor_state        : own (user_id = auth.uid())
--   commerce_problem_clusters / candidates: own (tenant_id = auth.uid())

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
  -- Fail-closed: unauthenticated callers get nothing; tenant isolation is by auth.uid() throughout.
  IF v_uid IS NULL THEN RETURN; END IF;
  IF length(v_q) < 2 THEN RETURN; END IF;

  v_full := '%' || lower(v_q) || '%';
  -- AND-of-tokens (each >= 2 chars) so partial / out-of-order keyword queries match
  -- ("door shoe organizer" matches "over door shoe organizer"). Case-insensitive.
  SELECT array_agg('%' || t || '%')
    INTO v_toks
    FROM (SELECT DISTINCT lower(w) AS t
            FROM regexp_split_to_table(v_q, '\s+') AS w
           WHERE length(w) >= 2) s;
  IF v_toks IS NULL THEN RETURN; END IF;

  RETURN QUERY
  WITH hits AS (
    -- 1. Product Discovery / My Research / Supplier Research (own products + GLOBAL_SAFE shared)
    SELECT 'product'::text AS rt, cp.id::text AS rid,
           cp.title AS ttl, coalesce(nullif(cp.category, ''), 'Product') AS sub,
           upper(coalesce(cp.extended->>'market', '')) AS ctry,
           '/workspace_/product-markets/' || cp.id::text AS dest,
           (CASE WHEN lower(coalesce(cp.title, '')) LIKE v_full THEN 0 ELSE 1 END) AS rnk,
           length(coalesce(cp.title, '')) AS ln
      FROM public.commerce_products cp
     WHERE (cp.user_id = v_uid OR (cp.user_id = v_gi AND cp.visibility = 'GLOBAL_SAFE'))
       AND lower(coalesce(cp.title, '') || ' ' || coalesce(cp.product_identity, '')) LIKE ALL (v_toks)

    UNION ALL
    -- 2. Saved Products
    SELECT 'saved_product', cp.id::text, cp.title, 'Saved product',
           upper(coalesce(sp.market, '')), '/workspace_/my-products',
           (CASE WHEN lower(coalesce(cp.title, '')) LIKE v_full THEN 0 ELSE 1 END),
           length(coalesce(cp.title, ''))
      FROM public.saved_products sp
      JOIN public.commerce_products cp ON cp.id = sp.product_id
     WHERE sp.user_id = v_uid
       AND lower(coalesce(cp.title, '')) LIKE ALL (v_toks)

    UNION ALL
    -- 3. Monitoring
    SELECT 'monitored_product', cp.id::text, cp.title, 'Monitoring',
           upper(coalesce(ms.market, '')), '/workspace_/my-products',
           (CASE WHEN lower(coalesce(cp.title, '')) LIKE v_full THEN 0 ELSE 1 END),
           length(coalesce(cp.title, ''))
      FROM public.saved_product_monitor_state ms
      JOIN public.commerce_products cp ON cp.id = ms.product_id
     WHERE ms.user_id = v_uid
       AND lower(coalesce(cp.title, '')) LIKE ALL (v_toks)

    UNION ALL
    -- 4. Problem-to-Product clusters
    SELECT 'problem_cluster', pc.id::text,
           coalesce(nullif(pc.canonical_problem, ''), nullif(pc.problem_summary, ''), 'Problem cluster'),
           'Problem cluster',
           upper(coalesce(pc.market, '')), '/workspace_/problems',
           (CASE WHEN lower(coalesce(pc.canonical_problem, '')) LIKE v_full THEN 0 ELSE 1 END),
           length(coalesce(pc.canonical_problem, pc.problem_summary, ''))
      FROM public.commerce_problem_clusters pc
     WHERE pc.tenant_id = v_uid
       AND lower(coalesce(pc.canonical_problem, '') || ' ' || coalesce(pc.problem_summary, '')) LIKE ALL (v_toks)

    UNION ALL
    -- 5. Problem-to-Product solution candidates (e.g. "over door shoe organizer")
    SELECT 'problem_candidate', sc.id::text, sc.candidate_term, 'Problem→Product candidate',
           upper(coalesce(pc.market, '')), '/workspace_/problems',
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

-- Zero-mutation selftest: proves fail-closed (no auth), the BE389 acceptance case
-- ("over door shoe organizer" candidate findable by its owner), tenant isolation
-- (that founder-private candidate invisible to another uid), the min-length guard,
-- and that an owner finds their own products. Uses set_config to simulate callers;
-- inserts nothing, so there is zero residue.
CREATE OR REPLACE FUNCTION public.fn_workspace_search_selftest()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_founder uuid := '7c8ddf9d-172c-4a89-a402-bb7066228b61';
  v_stranger uuid := '00000000-0000-4000-8000-0000000000ff';  -- not a real tenant; owns nothing
  v_saved_claims text := current_setting('request.jwt.claims', true);
  n_noauth int; n_owner_candidate int; n_stranger_candidate int; n_guard int; n_owner_product int;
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

  -- 5. tenant isolation: a stranger uid cannot see the founder-private P2P candidate
  PERFORM set_config('request.jwt.claims', json_build_object('sub', v_stranger::text)::text, true);
  SELECT count(*) INTO n_stranger_candidate
    FROM public.fn_workspace_search('door shoe organizer', 20)
   WHERE record_type = 'problem_candidate';

  -- restore caller claims
  PERFORM set_config('request.jwt.claims', coalesce(v_saved_claims, ''), true);

  checks := jsonb_build_array(
    jsonb_build_object('check', 'C1_failclosed_no_auth_zero_rows', 'ok', (n_noauth = 0), 'rows', n_noauth),
    jsonb_build_object('check', 'C2_owner_finds_p2p_candidate',   'ok', (n_owner_candidate >= 1), 'rows', n_owner_candidate),
    jsonb_build_object('check', 'C3_owner_finds_own_products',    'ok', (n_owner_product >= 1), 'rows', n_owner_product),
    jsonb_build_object('check', 'C4_min_length_guard_zero_rows',  'ok', (n_guard = 0), 'rows', n_guard),
    jsonb_build_object('check', 'C5_tenant_isolation_stranger_zero', 'ok', (n_stranger_candidate = 0), 'rows', n_stranger_candidate)
  );
  SELECT count(*) FILTER (WHERE (c->>'ok')::boolean), count(*) FILTER (WHERE NOT (c->>'ok')::boolean)
    INTO passed, failed FROM jsonb_array_elements(checks) c;

  RETURN jsonb_build_object('ok', (failed = 0), 'passed', passed, 'failed', failed, 'total', passed + failed,
    'checks', checks, 'contract', 'pulse_workspace_search_selftest_v1',
    'note', 'zero-mutation; simulates callers via request.jwt.claims; no inserts, no provider calls');
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_workspace_search_selftest() FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.fn_workspace_search_selftest() TO service_role;
