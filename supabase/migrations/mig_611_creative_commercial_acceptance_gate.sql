-- mig_611 — §7: COMMERCIAL acceptance gate for Creative Ad Studio / Store Creation.
-- Extends the existing creative quality system (fn_creative_quality_review noted that aesthetic/commercial gates
-- stay REVIEW_REQUIRED "until a legitimate evaluator exists"). The legitimate evaluator is
-- scripts/creative-qa/evaluate.mjs (deterministic artifact inspection: prohibited claims, clipped text / overflow
-- measured in a real browser, placeholder repetition, generic copy, asset-permission labelling, purchasing
-- components, and "composition-only is NOT product-in-action"). This gate consumes its per-artifact verdict.
--
-- Rule: passing machine gates (codec/resolution/duration/audio) is NOT acceptance. Hard gates must pass; commercial
-- score must be >=85 with <=1 soft fail; PREMIUM (launch-safe) additionally requires EXPLICIT founder acceptance.

create or replace function public.fn_creative_commercial_acceptance(
  p_evaluator jsonb,            -- one artifact's evaluator result {kind, verdict, score, checks:{name:{pass,hard,note}}}
  p_founder_accepted boolean default false
) returns jsonb
language sql immutable
set search_path to ''
as $$
  with chk as (
    select key as name, (value->>'pass')::boolean as pass, coalesce((value->>'hard')::boolean,false) as hard, value->>'note' as note
    from jsonb_each(coalesce(p_evaluator->'checks','{}'::jsonb))
  ),
  agg as (
    select
      count(*) filter (where hard and not pass) as hard_fail,
      count(*) filter (where not hard and not pass) as soft_fail,
      coalesce(jsonb_agg(name order by name) filter (where not pass),'[]') as failed,
      coalesce((p_evaluator->>'score')::int,0) as score,
      upper(coalesce(p_evaluator->>'verdict','')) as ev_verdict
    from chk
  )
  select jsonb_build_object(
    'verdict', case
       when hard_fail>0 or ev_verdict='REJECT' then 'REJECT'
       when score < 85 or soft_fail>1 then 'REVISE'
       when not p_founder_accepted then 'ACCEPT_PENDING_FOUNDER'
       else 'PREMIUM_ACCEPTED' end,
    'launch_safe', (hard_fail=0 and ev_verdict<>'REJECT' and score>=85 and soft_fail<=1 and p_founder_accepted),
    'score', score, 'hard_fail', hard_fail, 'soft_fail', soft_fail, 'failed_checks', failed,
    'machine_pass_is_not_acceptance', true,
    'note', 'Commercial acceptance requires: all hard gates pass, score>=85, <=1 soft fail, AND explicit founder acceptance for PREMIUM. Machine checks (codec/res/duration/audio) are necessary, not sufficient.'
  ) from agg;
$$;

create or replace function public.fn_creative_commercial_acceptance_selftest()
returns jsonb language sql stable set search_path to '' as $$
  with cases as (
    select 'synthetic_ad_composition' as name,
      public.fn_creative_commercial_acceptance(
        '{"kind":"video","verdict":"REJECT","score":83,"checks":{"machine_dims":{"pass":true},"product_in_action":{"pass":false,"hard":true}}}'::jsonb, true) as got,
      'REJECT' as want
    union all select 'storefront_clean_no_founder',
      public.fn_creative_commercial_acceptance(
        '{"kind":"storefront","verdict":"ACCEPT_PENDING_FOUNDER","score":100,"checks":{"claim_integrity":{"pass":true,"hard":true},"layout_no_clipping":{"pass":true,"hard":true}}}'::jsonb, false),
      'ACCEPT_PENDING_FOUNDER'
    union all select 'storefront_clean_founder_accepted',
      public.fn_creative_commercial_acceptance(
        '{"kind":"storefront","verdict":"ACCEPT_PENDING_FOUNDER","score":100,"checks":{"claim_integrity":{"pass":true,"hard":true},"layout_no_clipping":{"pass":true,"hard":true}}}'::jsonb, true),
      'PREMIUM_ACCEPTED'
    union all select 'storefront_claim_violation',
      public.fn_creative_commercial_acceptance(
        '{"kind":"storefront","verdict":"REVISE","score":90,"checks":{"claim_integrity":{"pass":false,"hard":true}}}'::jsonb, true),
      'REJECT'
    union all select 'storefront_low_score',
      public.fn_creative_commercial_acceptance(
        '{"kind":"storefront","verdict":"REVISE","score":80,"checks":{"claim_integrity":{"pass":true,"hard":true},"copy_quality":{"pass":false,"hard":false}}}'::jsonb, true),
      'REVISE'
  )
  select jsonb_build_object(
    'suite','fn_creative_commercial_acceptance_selftest',
    'all_pass', bool_and((got->>'verdict')=want),
    'cases', jsonb_agg(jsonb_build_object('name',name,'want',want,'got',got->>'verdict','launch_safe',got->>'launch_safe') order by name)
  ) from cases;
$$;
