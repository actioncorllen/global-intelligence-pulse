-- mig_456 — Kalodata discovery relevance: optional, DEFAULT-OFF request overrides
-- (PKG5-TARGETED §2). The first pilot cycle surfaced branded-dominated TikTok-Shop
-- products because the Product Rank request is category-agnostic (sort=revenue_growth_rate
-- DESC + launch_date<30). The Product Rank endpoint supports a category filter, but an
-- UNVALIDATED category param must never be applied blind to the live daily pilot (a wrong
-- param could waste the paid daily page). This adds a per-market, nullable override merged
-- into request_body: NULL => behaviour is byte-for-byte unchanged. The founder sets ONLY
-- VALIDATED Kalodata params (e.g. a generic-sourceable category id) when ready. No credit
-- spend, no schedule/markets/ceiling change, fully reversible.

alter table public.discovery_provider_market_config
  add column if not exists kalodata_request_overrides jsonb;

comment on column public.discovery_provider_market_config.kalodata_request_overrides is
  'Optional per-market Kalodata Product Rank request-body overrides merged into the base request (e.g. {"category":"<validated id>"} to bias toward generic/sourceable categories). NULL => no change (current behaviour). Founder sets VALIDATED params only; never guessed. Does not change credits, schedule, markets or the pilot ceiling.';

create or replace function public.fn_kalodata_discovery_request(p_market text, p_page_number integer default 1)
 returns jsonb
 language plpgsql
 stable security definer
 set search_path to ''
as $function$
declare c record; v_page int := greatest(1, coalesce(p_page_number,1)); v_body jsonb;
begin
  select * into c from public.discovery_provider_market_config
    where provider='KALODATA' and market=upper(btrim(coalesce(p_market,''))) and supported and enabled;
  if not found then
    return jsonb_build_object('ok',false,'provider','KALODATA','market',upper(coalesce(p_market,'')),'reason','UNSUPPORTED_MARKET');
  end if;
  -- base early/emerging request; overrides merged last. NULL overrides => identical to v3.
  v_body := jsonb_build_object('region',c.region,'language',coalesce(c.language,'en-US'),'currency',c.currency,
      'date_range','last7Day','sort',jsonb_build_object('field','revenue_growth_rate','type','DESC'),
      'page_size',10,'page_number',v_page,'launch_date','<30','need_image',1)
    || coalesce(c.kalodata_request_overrides, '{}'::jsonb);
  return jsonb_build_object('ok',true,'provider','KALODATA','market',c.market,
    'region',c.region,'language',coalesce(c.language,'en-US'),'currency',c.currency,
    'endpoint','POST https://www.kalodata.com/openapi/v1/tiktok/product/rank',
    'auth','X-API-Key header (backend broker only; never in DB/logs/response)',
    'strategy','early_emerging','page_number',v_page,
    'request_body', v_body,
    'relevance_overrides_applied', (c.kalodata_request_overrides is not null),
    'note','early/emerging bias (revenue_growth_rate DESC + launch_date<30); page advances to avoid re-buying; need_image=1 (REFERENCE_ONLY research cover). Optional per-market kalodata_request_overrides merged for generic/sourceable prioritization — NULL=no change; founder sets VALIDATED params only. Candidates only; not opportunity.',
    'contract','pulse_kalodata_request_v4_relevance_overrides');
end; $function$;
