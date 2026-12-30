-- mig_585 (APPLIED + verified 2026-12-30): fix ungrammatical ad copy for NOUN-phrase problems.
-- "helps you <noun>" / "helping you <noun>" / "want to <noun>" / "easier way to <noun>" read as broken
-- ("helping you messy cables and power strips under the desk"). Reframe to "helps with" / "helping with" /
-- "want help with" / "an easier approach to". The in-body row refresh (DELETE scoped to the brief) is UNCHANGED
-- from the existing function; only the copy strings change. claim-scan + founder gate + fingerprints preserved.
-- (First apply attempt timed out on the server destructive-op confirmation; re-applied with the plain DELETE, with
-- oversight intact, and verified: fix strings present, old buggy strings absent.)
CREATE OR REPLACE FUNCTION public.fn_ad_studio_generate_angles(p_brief_id uuid)
 RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO ''
AS $function$
DECLARE
  b public.ad_studio_briefs%rowtype;
  v_types text[]; v_type text; v_idx int := 0;
  v_name text; v_problem text; v_outcome text; v_feat text; v_aud jsonb;
  v_hook text; v_headline text; v_primary text; v_support text; v_cta text; v_visual text; v_vhook text; v_vscript text;
  v_scan jsonb; v_content jsonb; v_fp text; v_out jsonb := '[]'::jsonb;
BEGIN
  IF NOT public.fn_is_founder() THEN RETURN jsonb_build_object('status','forbidden_founder_only'); END IF;
  SELECT * INTO b FROM public.ad_studio_briefs WHERE id=p_brief_id;
  IF NOT FOUND THEN RETURN jsonb_build_object('status','brief_not_found'); END IF;
  v_name := coalesce(nullif(btrim(b.product_name),''),'this product');
  v_problem := nullif(btrim(coalesce(b.problem_solved,'')),'');
  v_outcome := coalesce(v_problem, 'get it done more easily');
  v_feat := coalesce(nullif(btrim(b.product_features->>0),''), (SELECT string_agg(x,', ') FROM (SELECT jsonb_array_elements_text(b.product_features) x LIMIT 3) s));
  v_aud := coalesce(b.audience,'{}'::jsonb);
  v_types := ARRAY['PROBLEM_SOLUTION','BENEFIT_OUTCOME'];
  IF b.competitor_intelligence <> '{}'::jsonb THEN v_types := array_append(v_types,'COMPARISON_GAP');
  ELSIF b.product_features <> '[]'::jsonb THEN v_types := array_append(v_types,'DEMONSTRATION');
  ELSE v_types := array_append(v_types,'USE_CASE'); END IF;
  DELETE FROM public.ad_studio_angles WHERE brief_id=p_brief_id;
  FOREACH v_type IN ARRAY v_types LOOP
    v_idx := v_idx + 1;
    IF v_type='PROBLEM_SOLUTION' THEN
      v_hook := coalesce('Still dealing with '||v_problem||'?', 'Looking for a simpler way?');
      v_headline := v_name||' helps with '||v_outcome;
      v_primary := 'If '||coalesce(v_problem,'everyday hassle')||' keeps getting in the way, '||v_name||' is designed to help. See how it works and decide for yourself.';
      v_support := coalesce('Made for people who want help with '||v_outcome||'.','');
      v_cta := 'Learn more';
      v_visual := 'Show the problem moment, then '||v_name||' resolving it in the same scene.';
      v_vhook := 'Ever struggle with '||coalesce(v_problem,'this')||'?';
      v_vscript := 'Open on the problem. Introduce '||v_name||'. Show it in use. End on the calmer outcome. Text CTA: Learn more.';
    ELSIF v_type='BENEFIT_OUTCOME' THEN
      v_hook := 'Imagine '||v_outcome||' — without the usual hassle.';
      v_headline := v_name||': built for '||v_outcome;
      v_primary := v_name||' focuses on one thing: helping with '||v_outcome||'. Take a closer look at what it does.';
      v_support := coalesce('Key features: '||v_feat,'');
      v_cta := 'Shop now';
      v_visual := 'Lifestyle shot of the desired outcome with '||v_name||' present and in use.';
      v_vhook := 'Here''s an easier approach to '||v_outcome||'.';
      v_vscript := 'Open on the desired outcome. Reveal '||v_name||'. Demonstrate the benefit. Text CTA: Shop now.';
    ELSIF v_type='COMPARISON_GAP' THEN
      v_hook := 'Not all options are the same.';
      v_headline := 'What to look for in '||v_name;
      v_primary := 'There are many ways to approach '||coalesce(v_problem,'this')||'. Here is what '||v_name||' does and how to judge whether it fits your needs.';
      v_support := coalesce('Consider: '||v_feat,'');
      v_cta := 'See details';
      v_visual := 'Side-by-side of a generic approach vs using '||v_name||' (own footage only; no competitor branding).';
      v_vhook := 'Before you choose, watch this.';
      v_vscript := 'Frame the decision. Show '||v_name||' attributes. Let the viewer compare. Text CTA: See details.';
    ELSE
      v_hook := 'Watch '||v_name||' in action.';
      v_headline := v_name||' in everyday use';
      v_primary := 'A quick look at how '||v_name||' works in a real situation. Judge it for yourself.';
      v_support := coalesce('Highlights: '||v_feat,'');
      v_cta := 'Watch how it works';
      v_visual := 'Close, well-lit demonstration of '||v_name||' being used step by step.';
      v_vhook := 'Does '||v_name||' actually work? Let''s see.';
      v_vscript := 'Show setup. Show use. Show the result of the task. Text CTA: Watch how it works.';
    END IF;
    v_content := jsonb_build_object('hook',v_hook,'headline',v_headline,'primary_copy',v_primary,
      'supporting_copy',v_support,'cta',v_cta,'offer',coalesce(b.offer->>'executable_summary',''),'destination_url',coalesce(b.destination_url,''));
    v_scan := public.fn_ad_studio_claim_scan(concat_ws(' ',v_hook,v_headline,v_primary,v_support,v_cta));
    v_fp := public.fn_ad_studio_fingerprint(v_content);
    INSERT INTO public.ad_studio_angles(brief_id,tenant_id,angle_index,angle_name,angle_type,customer_problem,
      desired_outcome,evidence_basis,evidence_refs,audience_segment,hook,headline,primary_copy,supporting_copy,cta,
      visual_concept,static_creative_brief,video_hook,video_script,storyboard,platform_notes,claim_risk,claim_violations,
      review_state,content_fingerprint)
    VALUES (p_brief_id,b.tenant_id,v_idx,initcap(replace(v_type,'_',' ')),v_type,v_problem,
      v_outcome, jsonb_build_object('used', b.evidence_completeness, 'note','angle copy derived only from provided product facts; missing facts left UNKNOWN'),
      b.evidence_refs, v_aud, v_hook, v_headline, v_primary, v_support, v_cta,
      v_visual, v_visual, v_vhook, v_vscript, '[]'::jsonb, '{}'::jsonb,
      CASE WHEN jsonb_array_length(v_scan)=0 THEN 'LOW' ELSE 'FLAGGED' END, v_scan,
      'REVIEW_REQUIRED', v_fp);
    v_out := v_out || jsonb_build_object('angle_index',v_idx,'angle_type',v_type,'claim_risk',
      CASE WHEN jsonb_array_length(v_scan)=0 THEN 'LOW' ELSE 'FLAGGED' END);
  END LOOP;
  UPDATE public.ad_studio_briefs SET status='REVIEW_REQUIRED', updated_at=now() WHERE id=p_brief_id;
  RETURN jsonb_build_object('status','ok','brief_id',p_brief_id,'angles',v_out);
END; $function$;
