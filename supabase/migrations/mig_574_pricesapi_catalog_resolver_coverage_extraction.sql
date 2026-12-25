-- mig_574: fn_pricesapi_catalog_resolve — founder-gated zero-credit catalogue resolver.
-- Parses the raw catalogue envelope (result.products[] with sellers[] + retained coverage + market_catalog
-- sizing). Captures stable PricesAPI ids, seller coverage and evidence-coverage metadata
-- (offer_count/days_with_offers/date-range). Identity class comes from the resolution engine
-- (fn_pricesapi_identity_bind): EXACT is impossible without a shared identifier, which a catalogue id never
-- provides, so a catalogue match is a COMPARABLE/CATEGORY candidate only. image_url never surfaced (PAL).
-- Tenant-isolated (product must belong to the founder tenant); founder-only; emergency-stop honoured.
create or replace function public.fn_pricesapi_catalog_resolve(
  p_tenant uuid, p_product uuid, p_market text, p_query text,
  p_seller text default null, p_persist boolean default true
) returns jsonb
language plpgsql security definer set search_path to ''
as $fn$
declare
  v_url text := 'https://nxaunmyihhjixxxljcqt.supabase.co/functions/v1/pricesapi-execute';
  v_anon text := 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im54YXVubXlpaGhqaXh4eGxqY3F0Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODI2Nzk1ODcsImV4cCI6MjA5ODI1NTU4N30.K17MFaFZSTrJwzHetNijeA188GaxvEXxwgZWIrSLBoQ';
  v_secret text; v_market text := lower(btrim(coalesce(p_market,'')));
  v_q text := btrim(coalesce(p_query,'')); v_seller text := nullif(btrim(coalesce(p_seller,'')),'');
  v_title text; v_resp extensions.http_response; v_body jsonb; v_result jsonb; v_prods jsonb;
  v_out jsonb := '[]'::jsonb; v_cand jsonb; v_bind jsonb; v_cls text; v_best text := 'NO_MATCH';
  v_rank int; v_best_rank int := 0; v_sellers jsonb; v_seller_count int;
begin
  if p_tenant is null or not public.fn_is_founder_uid(p_tenant) then
    raise exception 'pricesapi_catalog_founder_only' using errcode='42501';
  end if;
  if p_product is null then raise exception 'pricesapi_catalog_product_required' using errcode='22023'; end if;
  if v_market !~ '^[a-z]{2}$' then raise exception 'pricesapi_catalog_bad_market' using errcode='22023'; end if;
  if v_q = '' then raise exception 'pricesapi_catalog_query_required' using errcode='22023'; end if;

  select cp.title into v_title from public.commerce_products cp
    where cp.id = p_product and cp.user_id = p_tenant;
  if not found then return jsonb_build_object('ok',false,'reason','product_not_owned_by_tenant'); end if;

  if exists (select 1 from public.discovery_orchestration_control where singleton=true and emergency_stop=true) then
    return jsonb_build_object('ok',false,'reason','emergency_stop');
  end if;

  select decrypted_secret into v_secret from vault.decrypted_secrets where name='pricesapi_automation_secret';
  if v_secret is null then return jsonb_build_object('ok',false,'reason','vault_secret_missing'); end if;

  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS','75000');
  select * into v_resp from extensions.http(ROW(
    'POST', v_url,
    ARRAY[ extensions.http_header('Authorization','Bearer '||v_anon),
           extensions.http_header('x-pulse-automation', v_secret) ]::extensions.http_header[],
    'application/json',
    jsonb_build_object('action','catalog','q',v_q,'market',v_market,'seller',v_seller)::text
  )::extensions.http_request);
  v_body := v_resp.content::jsonb;

  if not coalesce((v_body->>'ok')::boolean,false) then
    return jsonb_build_object('ok',false,'mode','CATALOG_LOOKUP','free',true,'cost_credits',0,
      'reason',coalesce(v_body->>'reason','catalog_failed'),'http_status',v_body->>'http_status',
      'principal',v_body->>'principal','raw_note',v_body->>'note');
  end if;
  v_result := coalesce(v_body->'result','{}'::jsonb);
  v_prods := coalesce(v_result->'products','[]'::jsonb);

  for v_cand in select value from jsonb_array_elements(v_prods) loop
    v_bind := public.fn_pricesapi_identity_bind(
      coalesce(v_title,''), '', coalesce(v_cand->>'title',''), coalesce(v_cand->>'id',''), false);
    v_cls := upper(coalesce(v_bind->>'pricesapi_evidence_class','NO_MATCH'));
    v_rank := case v_cls when 'EXACT_PRODUCT_MATCH' then 3 when 'COMPARABLE_PRODUCT' then 2 when 'AMBIGUOUS_MATCH' then 1 else 0 end;
    if v_rank > v_best_rank then v_best_rank := v_rank; v_best := v_cls; end if;
    v_seller_count := jsonb_array_length(coalesce(v_cand->'sellers','[]'::jsonb));
    select coalesce(jsonb_agg(s->>'name' order by (s->>'name')), '[]'::jsonb)
      into v_sellers
      from (select value s from jsonb_array_elements(coalesce(v_cand->'sellers','[]'::jsonb)) limit 15) z;
    v_out := v_out || jsonb_build_array(jsonb_build_object(
      'pricesapi_id', v_cand->>'id', 'id_type', coalesce(v_cand->>'id_type','pricesapi'),
      'title', v_cand->>'title', 'market', v_cand->>'market',
      'seller_count', v_seller_count, 'sellers_sample', v_sellers,
      'coverage', v_cand->'retained',
      'identity_evidence_class', v_cls, 'match_confidence', v_bind->>'match_confidence',
      'bind_allowed', coalesce((v_bind->>'bind_allowed')::boolean,false) ));
  end loop;

  if p_persist then
    update public.commerce_products
      set extended = jsonb_set(coalesce(extended,'{}'::jsonb), '{pricesapi_catalog}',
            jsonb_build_object('market', v_market, 'query', v_q, 'seller', v_seller,
              'resolved_at', to_char((now() at time zone 'utc'),'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
              'strongest_identity_class', v_best, 'candidate_count', jsonb_array_length(v_out),
              'market_catalog', v_result->'market_catalog', 'candidates', v_out), true)
      where id = p_product and user_id = p_tenant;
  end if;

  return jsonb_build_object('ok',true,'mode','CATALOG_LOOKUP','free',true,'cost_credits',0,
    'product_id', p_product, 'market', v_market, 'query', v_q, 'seller', v_seller,
    'principal', v_body->>'principal', 'candidate_count', jsonb_array_length(v_out),
    'strongest_identity_class', v_best, 'market_catalog', v_result->'market_catalog',
    'candidates', v_out, 'persisted', p_persist,
    'note','0-credit catalogue identity lookup; stable ids + seller + evidence-coverage metadata; identity class from the resolution engine (EXACT requires a shared identifier a catalogue id never provides); no prices/offers; no image display (PAL)');
end; $fn$;

revoke all on function public.fn_pricesapi_catalog_resolve(uuid,uuid,text,text,text,boolean) from public;
grant execute on function public.fn_pricesapi_catalog_resolve(uuid,uuid,text,text,text,boolean) to authenticated, service_role;
