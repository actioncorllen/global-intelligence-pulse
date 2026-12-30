-- mig_612 — §1 correction: premium acceptance = 90/100 (not 85), with separated dimensions. A deterministic STRUCTURAL
-- score must NOT imply premium visual quality. Preserves mig_611 in history; supersedes the function. Machine covers ONLY
-- technical functionality + structural/responsive (+ hard rights/claim gates). Aesthetic/visual, product-in-action video,
-- commercial experience and actual conversion are NOT machine-assessable and require founder review; PREMIUM (launch-safe)
-- needs structural>=90 AND founder approval of the human dimensions.

create or replace function public.fn_creative_commercial_acceptance(
  p_evaluator jsonb, p_founder_accepted boolean default false
) returns jsonb language sql immutable set search_path to '' as $$
  with chk as (
    select key as name, (value->>'pass')::boolean as pass, coalesce((value->>'hard')::boolean,false) as hard
    from jsonb_each(coalesce(p_evaluator->'checks','{}'::jsonb))
  ),
  agg as (
    select count(*) filter (where hard and not pass) as hard_fail,
           count(*) filter (where not hard and not pass) as soft_fail,
           coalesce(jsonb_agg(name order by name) filter (where not pass),'[]') as failed,
           coalesce((p_evaluator->>'score')::int,0) as structural_score,
           upper(coalesce(p_evaluator->>'verdict','')) as ev_verdict
    from chk
  ),
  d as (select *, (hard_fail=0 and ev_verdict<>'REJECT' and structural_score>=90) as structural_ok from agg)
  select jsonb_build_object(
    'verdict', case when hard_fail>0 or ev_verdict='REJECT' or structural_score<90 then 'REJECT'
       when not p_founder_accepted then 'STRUCTURAL_PASS_PENDING_FOUNDER' else 'PREMIUM_ACCEPTED' end,
    'launch_safe', (structural_ok and p_founder_accepted),
    'premium_threshold', 90, 'structural_score', structural_score,
    'hard_fail', hard_fail, 'soft_fail', soft_fail, 'failed_checks', failed,
    'dimensions', jsonb_build_object(
       'technical_functionality', case when hard_fail=0 and structural_score>=90 then 'PASS' when hard_fail>0 then 'FAIL' else 'BELOW_THRESHOLD' end,
       'structural_responsive',  case when structural_ok then 'PASS' else 'FAIL' end,
       'aesthetic_visual',        case when p_founder_accepted then 'FOUNDER_APPROVED' else 'FOUNDER_REVIEW_REQUIRED' end,
       'product_in_action_video', case when p_founder_accepted then 'FOUNDER_APPROVED' else 'FOUNDER_REVIEW_REQUIRED' end,
       'commercial_experience',   case when p_founder_accepted then 'FOUNDER_APPROVED' else 'FOUNDER_REVIEW_REQUIRED' end,
       'actual_conversion',       'REQUIRES_AUTHORIZED_LIVE_TESTING',
       'founder_approval',        case when p_founder_accepted then 'GRANTED' else 'PENDING' end),
    'note', 'STRUCTURAL score is NOT premium visual quality. Min premium acceptance = structural>=90 AND founder approval of aesthetic/visual + product-in-action video + commercial experience. Actual conversion requires authorized live testing.'
  ) from d;
$$;

create or replace function public.fn_creative_commercial_acceptance_selftest()
returns jsonb language sql stable set search_path to '' as $$
  with cases as (
    select 'synthetic_ad_composition' as name, public.fn_creative_commercial_acceptance('{"verdict":"REJECT","score":83,"checks":{"product_in_action":{"pass":false,"hard":true}}}'::jsonb, true) as got, 'REJECT' as want
    union all select 'structural_100_no_founder', public.fn_creative_commercial_acceptance('{"verdict":"ACCEPT_PENDING_FOUNDER","score":100,"checks":{"claim_integrity":{"pass":true,"hard":true},"layout_no_clipping":{"pass":true,"hard":true}}}'::jsonb, false), 'STRUCTURAL_PASS_PENDING_FOUNDER'
    union all select 'structural_100_founder_approved', public.fn_creative_commercial_acceptance('{"verdict":"ACCEPT_PENDING_FOUNDER","score":100,"checks":{"claim_integrity":{"pass":true,"hard":true}}}'::jsonb, true), 'PREMIUM_ACCEPTED'
    union all select 'structural_88_below_90', public.fn_creative_commercial_acceptance('{"verdict":"ACCEPT_PENDING_FOUNDER","score":88,"checks":{"claim_integrity":{"pass":true,"hard":true}}}'::jsonb, true), 'REJECT'
    union all select 'claim_violation', public.fn_creative_commercial_acceptance('{"verdict":"REVISE","score":95,"checks":{"claim_integrity":{"pass":false,"hard":true}}}'::jsonb, true), 'REJECT'
  )
  select jsonb_build_object('suite','fn_creative_commercial_acceptance_selftest','all_pass', bool_and((got->>'verdict')=want),
    'cases', jsonb_agg(jsonb_build_object('name',name,'want',want,'got',got->>'verdict') order by name)) from cases;
$$;
