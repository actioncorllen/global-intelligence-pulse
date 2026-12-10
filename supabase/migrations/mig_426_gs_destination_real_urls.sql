-- mig_426 — fn_workspace_search: emit REAL navigable URLs in `destination`.
-- The TanStack route IDs carry a trailing underscore on the parent segment
-- (workspace_.*), but the real URL strips it (/workspace/...). Emitting the real
-- URL makes `destination` directly usable by any client (the frontend's toAppPath
-- normalizer stays a no-op on an already-correct path). Function body otherwise
-- identical to mig_425; purely a destination-string correction. Purely additive
-- CREATE OR REPLACE; grants unchanged.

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
    SELECT 'product'::text AS rt, cp.id::text AS rid,
           cp.title AS ttl, coalesce(nullif(cp.category, ''), 'Product') AS sub,
           upper(coalesce(cp.extended->>'market', '')) AS ctry,
           '/workspace/product-markets/' || cp.id::text AS dest,
           (CASE WHEN lower(coalesce(cp.title, '')) LIKE v_full THEN 0 ELSE 1 END) AS rnk,
           length(coalesce(cp.title, '')) AS ln
      FROM public.commerce_products cp
     WHERE (cp.user_id = v_uid OR (cp.user_id = v_gi AND cp.visibility = 'GLOBAL_SAFE'))
       AND lower(coalesce(cp.title, '') || ' ' || coalesce(cp.product_identity, '')) LIKE ALL (v_toks)
    UNION ALL
    SELECT 'saved_product', cp.id::text, cp.title, 'Saved product',
           upper(coalesce(sp.market, '')), '/workspace/my-products',
           (CASE WHEN lower(coalesce(cp.title, '')) LIKE v_full THEN 0 ELSE 1 END),
           length(coalesce(cp.title, ''))
      FROM public.saved_products sp
      JOIN public.commerce_products cp ON cp.id = sp.product_id
     WHERE sp.user_id = v_uid
       AND lower(coalesce(cp.title, '')) LIKE ALL (v_toks)
    UNION ALL
    SELECT 'monitored_product', cp.id::text, cp.title, 'Monitoring',
           upper(coalesce(ms.market, '')), '/workspace/my-products',
           (CASE WHEN lower(coalesce(cp.title, '')) LIKE v_full THEN 0 ELSE 1 END),
           length(coalesce(cp.title, ''))
      FROM public.saved_product_monitor_state ms
      JOIN public.commerce_products cp ON cp.id = ms.product_id
     WHERE ms.user_id = v_uid
       AND lower(coalesce(cp.title, '')) LIKE ALL (v_toks)
    UNION ALL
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
