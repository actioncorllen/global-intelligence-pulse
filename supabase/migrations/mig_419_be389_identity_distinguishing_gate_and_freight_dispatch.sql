-- BE389 — Supplier identity integrity + freight dispatch wiring. No provider call; $0.
--
-- (1) IDENTITY DEFECT (Part 1): fn_market_supplier_match granted STRONG_SAME_PRODUCT on a bare product-noun
--     match when the spec carried NO distinguishing requirement (required_subtype_any / required_attr_all both
--     empty and no >=2 canonical attrs). That over-promoted a pulse/hot-compress massager to STRONG for a
--     discovered 4D kneading/shiatsu massager. Fix (smallest, within the existing strict engine): STRONG (and the
--     brand->EXACT title sub-branch) now REQUIRE genuine distinguishing evidence (a matched subtype/attr, or >=2
--     canonical attrs). With no essential spec to confirm, a noun hit yields CLOSE_COMPARABLE (candidate/comparable),
--     never STRONG or EXACT. EXACT via authoritative shared identifier is unchanged. This enforces "material
--     differences / unconfirmed essentials -> not exact"; a differing essential attr already fails attr_ok -> comparable.
--
-- (2) FREIGHT DISPATCH (Part 2): add 'freight.calculate' to fn_cj_execute_dispatch's method allowlist so the
--     destination-shipping call can route through the EXISTING secure dispatcher (founder-only subject,
--     service_role-only EXECUTE, single-use nonce bound to subject+market+method+pid/vid/url/source_id) into the
--     cj-execute edge, where fn_cj_execute_gate (mig_408) already gates+budgets+audits it. No duplicate engine;
--     the edge handler (edge v6) forwards the caller-supplied, verified-at-call-time CJ /logistic/freightCalculate
--     body (no hardcoded/guessed schema). Results feed the existing fn_resolve_supplier_economics for landed cost.

-- (1) strict-identity distinguishing gate
create or replace function public.fn_market_supplier_match(p_spec jsonb, p_sup_title text, p_sup_category text, p_sup_ref text DEFAULT NULL::text, p_shared_identifier boolean DEFAULT false)
 returns jsonb
 language plpgsql
 immutable
 set search_path to ''
as $function$
DECLARE
  traw text; ttoks text[]; fullraw text;
  noun text[] := ARRAY(SELECT lower(x) FROM jsonb_array_elements_text(coalesce(p_spec->'product_noun','[]'::jsonb)) x);
  sub_any text[] := ARRAY(SELECT lower(x) FROM jsonb_array_elements_text(coalesce(p_spec->'required_subtype_any','[]'::jsonb)) x);
  attr_all text[] := ARRAY(SELECT lower(x) FROM jsonb_array_elements_text(coalesce(p_spec->'required_attr_all','[]'::jsonb)) x);
  excl text[] := ARRAY(SELECT lower(x) FROM jsonb_array_elements_text(coalesce(p_spec->'excluded_subtype','[]'::jsonb)) x);
  can_req text[] := ARRAY(SELECT x FROM jsonb_array_elements_text(coalesce(p_spec->'canonical_attr_all','[]'::jsonb)) x);
  can_noun text[] := ARRAY(SELECT x FROM jsonb_array_elements_text(coalesce(p_spec->'canonical_noun','[]'::jsonb)) x);
  brand text := lower(coalesce(p_spec->>'brand',''));
  cat text := lower(coalesce(p_spec->>'category',''));
  noun_hit boolean := false; sub_hit boolean; attr_ok boolean; excl_hit boolean := false; brand_hit boolean := false;
  noun_hit_lit boolean := false; attr_ok_lit boolean;
  sup_concepts text[]; can_attr_ok boolean := false; can_noun_hit boolean := false; form_conflict boolean := false;
  src_forms text[]; sup_forms text[]; match_lang text;
  v_has_distinguishing boolean := false;
  cls text; ph text; a text; missing int := 0;
BEGIN
  IF p_sup_title IS NULL OR length(trim(p_sup_title)) = 0 THEN
    RETURN jsonb_build_object('market_supplier_match','INSUFFICIENT_EVIDENCE','reason','NO_SUPPLIER_TITLE');
  END IF;
  IF cardinality(noun) = 0 AND cardinality(can_noun) = 0 THEN
    RETURN jsonb_build_object('market_supplier_match','INSUFFICIENT_EVIDENCE','reason','SPEC_MISSING_PRODUCT_NOUN');
  END IF;

  traw := lower(p_sup_title);
  traw := regexp_replace(traw, 'night[ -]?light', 'nightlight', 'g');
  traw := regexp_replace(traw, 'projection', 'projector', 'g');
  traw := regexp_replace(traw, 'wi[ -]?fi', 'wifi', 'g');
  ttoks := public.fn_text_tokens(traw);
  fullraw := traw || ' ' || lower(coalesce(p_sup_category,''));

  IF cardinality(ttoks) < 2 THEN
    RETURN jsonb_build_object('market_supplier_match','INSUFFICIENT_EVIDENCE','reason','SUPPLIER_TITLE_TOO_SPARSE');
  END IF;

  noun_hit_lit := (SELECT bool_or(n = ANY(ttoks) OR position(n in traw) > 0) FROM unnest(noun) n);
  IF cardinality(excl) > 0 THEN
    FOREACH ph IN ARRAY excl LOOP IF position(ph in fullraw) > 0 THEN excl_hit := true; END IF; END LOOP;
  END IF;
  sub_hit := (cardinality(sub_any) = 0)
             OR (SELECT bool_or(s = ANY(ttoks) OR position(s in traw) > 0) FROM unnest(sub_any) s);
  IF cardinality(attr_all) = 0 THEN attr_ok_lit := true;
  ELSE
    missing := 0;
    FOREACH a IN ARRAY attr_all LOOP IF NOT (a = ANY(ttoks) OR position(a in traw) > 0) THEN missing := missing + 1; END IF; END LOOP;
    attr_ok_lit := (missing = 0);
  END IF;
  IF brand <> '' AND position(brand in traw) > 0 THEN brand_hit := true; END IF;

  sup_concepts := ARRAY(SELECT x FROM jsonb_array_elements_text(coalesce(public.fn_canonical_concepts(p_sup_title)->'concepts','[]'::jsonb)) x);
  can_noun_hit := cardinality(can_noun) > 0 AND (can_noun && sup_concepts);
  can_attr_ok  := cardinality(can_req) >= 2 AND (can_req <@ sup_concepts);
  src_forms := ARRAY(SELECT x FROM unnest(can_req) x WHERE x LIKE 'FORM:%');
  sup_forms := ARRAY(SELECT x FROM unnest(sup_concepts) x WHERE x LIKE 'FORM:%');
  form_conflict := cardinality(src_forms) > 0 AND cardinality(sup_forms) > 0 AND NOT (src_forms && sup_forms);

  noun_hit := coalesce(noun_hit_lit,false) OR can_noun_hit;
  attr_ok  := coalesce(attr_ok_lit,false) OR can_attr_ok;
  excl_hit := excl_hit OR form_conflict;
  match_lang := CASE WHEN coalesce(attr_ok_lit,false) AND coalesce(noun_hit_lit,false) THEN 'SAME_LANGUAGE'
                     WHEN can_attr_ok THEN 'CROSS_LANGUAGE_CANONICAL'
                     ELSE 'NONE' END;

  -- BE389: distinguishing evidence actually present? (a required subtype, a required attr, or >=2 canonical attrs)
  -- Without it, a bare product-noun match cannot be STRONG/EXACT on title alone -> stays CANDIDATE/COMPARABLE.
  v_has_distinguishing := (cardinality(sub_any) > 0 OR cardinality(attr_all) > 0 OR can_attr_ok);

  IF p_shared_identifier THEN
    cls := 'EXACT_CONFIRMED';
  ELSIF NOT noun_hit THEN
    cls := CASE WHEN cat <> '' AND cat = lower(coalesce(p_sup_category,'')) THEN 'CATEGORY_ONLY' ELSE 'UNRELATED' END;
  ELSIF excl_hit THEN
    cls := 'CATEGORY_ONLY';
  ELSIF sub_hit AND attr_ok AND v_has_distinguishing THEN
    cls := CASE WHEN brand_hit THEN 'EXACT_CONFIRMED' ELSE 'STRONG_SAME_PRODUCT' END;
  ELSE
    cls := 'CLOSE_COMPARABLE';
  END IF;

  RETURN jsonb_build_object(
    'market_supplier_match', cls,
    'reason', CASE cls
        WHEN 'EXACT_CONFIRMED' THEN CASE WHEN p_shared_identifier THEN 'SHARED_PRODUCT_IDENTIFIER' ELSE 'BRAND_PLUS_SUBTYPE_ATTRS' END
        WHEN 'STRONG_SAME_PRODUCT' THEN 'TITLE_PRODUCT_NOUN_PLUS_SUBTYPE_PLUS_ATTRS_NO_EXCLUDED'
        WHEN 'CLOSE_COMPARABLE' THEN CASE WHEN NOT v_has_distinguishing THEN 'TITLE_NOUN_ONLY_NO_DISTINGUISHING_SPEC_UNVERIFIED' ELSE 'TITLE_NOUN_MATCH_SUBTYPE_OR_ATTR_UNPROVEN' END
        WHEN 'CATEGORY_ONLY' THEN CASE WHEN excl_hit THEN 'EXCLUDED_SUBTYPE_OR_FORM_CONFLICT' ELSE 'SAME_CATEGORY_DIFFERENT_PRODUCT' END
        ELSE 'NO_PRODUCT_NOUN_MATCH_IN_TITLE' END,
    'evidence', jsonb_build_object(
        'noun_hit', noun_hit, 'subtype_hit', sub_hit, 'attrs_ok', attr_ok,
        'has_distinguishing', v_has_distinguishing,
        'excluded_subtype_hit', excl_hit, 'brand_hit', brand_hit,
        'shared_identifier', p_shared_identifier, 'supplier_ref', p_sup_ref,
        'literal_noun_hit', coalesce(noun_hit_lit,false), 'literal_attrs_ok', coalesce(attr_ok_lit,false),
        'canonical_noun_hit', can_noun_hit, 'canonical_attrs_ok', can_attr_ok,
        'form_conflict', form_conflict, 'match_language', match_lang,
        'supplier_concepts', to_jsonb(sup_concepts)),
    'note','BE389: STRONG/EXACT (title path) require genuine distinguishing evidence (matched subtype/attr or >=2 canonical attrs). A bare product-noun match with no confirmable essential spec is CLOSE_COMPARABLE (candidate), never STRONG/EXACT. EXACT via authoritative shared identifier unchanged. Conflicting FORM fails closed.');
END; $function$;

-- (2) add freight.calculate to the server-authorized dispatcher allowlist (gate mig_408 already meters it)
create or replace function public.fn_cj_execute_dispatch(p_method text, p_user_id uuid, p_market text, p_pid text DEFAULT NULL::text, p_vid text DEFAULT NULL::text, p_external_url text DEFAULT NULL::text, p_source_id text DEFAULT NULL::text, p_extra jsonb DEFAULT '{}'::jsonb)
 returns jsonb
 language plpgsql
 security definer
 set search_path to ''
as $function$
DECLARE
  v_base text; v_key text; v_token text; v_req bigint; v_payload jsonb; v_claims text; v_sub text;
  v_m text := lower(btrim(coalesce(p_method,'')));
  v_allowed text[] := ARRAY['setting.get','product.query','stock.query_by_vid','sourcing.create','sourcing.query_list','product.list','freight.calculate'];
BEGIN
  v_claims := current_setting('request.jwt.claims', true);
  IF v_claims IS NOT NULL AND btrim(v_claims) <> '' THEN
    v_sub := (v_claims::jsonb)->>'sub';
    IF v_sub IS NOT NULL AND v_sub <> p_user_id::text THEN
      RAISE EXCEPTION 'cj_dispatch_caller_subject_mismatch' USING ERRCODE='42501';
    END IF;
  END IF;
  IF p_user_id IS NULL OR NOT public.fn_is_founder_uid(p_user_id) THEN
    RAISE EXCEPTION 'cj_dispatch_founder_only' USING ERRCODE='42501';
  END IF;
  IF v_m <> ALL(v_allowed) THEN
    RAISE EXCEPTION 'cj_dispatch_method_not_allowed' USING ERRCODE='22023';
  END IF;
  SELECT url, secret INTO v_base, v_key FROM public.server_integration_config WHERE key='edge_gateway';
  IF coalesce(btrim(v_base),'')='' OR coalesce(btrim(v_key),'')='' THEN
    RAISE EXCEPTION 'edge_gateway_unconfigured' USING ERRCODE='22023';
  END IF;
  v_token := replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
  INSERT INTO public.kalodata_invoke_nonce(token, user_id, market, method, bound_pid, bound_vid, bound_external_url, bound_source_id)
    VALUES (v_token, p_user_id, upper(btrim(coalesce(p_market,''))), v_m, p_pid, p_vid, p_external_url, p_source_id);
  v_payload := jsonb_strip_nulls(coalesce(p_extra,'{}'::jsonb) || jsonb_build_object(
      'method', v_m, 'market', upper(btrim(coalesce(p_market,''))),
      'pid', p_pid, 'vid', p_vid, 'external_url', p_external_url, 'source_id', p_source_id));
  SELECT net.http_post(
      url := rtrim(v_base,'/')||'/functions/v1/cj-execute',
      body := v_payload,
      headers := jsonb_build_object('Content-Type','application/json','apikey',v_key,'Authorization','Bearer '||v_key,'x-pulse-nonce',v_token),
      timeout_milliseconds := 60000) INTO v_req;
  RETURN jsonb_build_object('ok',true,'net_request_id',v_req,'method',v_m,'market',upper(btrim(coalesce(p_market,''))),'contract','pulse_cj_execute_dispatch_v3');
END; $function$;
