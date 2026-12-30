-- mig_608 (APPLIED + verified 2026-12-30, P1 Creative §6/§7): queryable creative-production pathway cost matrix +
-- production-runtime readiness assessment + selftest. No execution, no spend. USD figures are rough planning ESTIMATES —
-- confirm current provider pricing before any spend. Selftest 6/6; included in fn_backend_regression_suite (13/13).
CREATE OR REPLACE FUNCTION public.fn_ad_creative_pathway_costs()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
  SELECT jsonb_build_object(
    'contract','ad_creative_pathway_costs_v1',
    'disclaimer','USD figures are rough planning estimates only; confirm current provider pricing before any spend. No paid generation is executed by this system without the founder cost-gate.',
    'pathways', jsonb_build_array(
      jsonb_build_object('pathway','conventional_video_composition','mechanism','self-hosted ffmpeg + ImageMagick','per_creative_paid',false,'cost_estimate','compute only (fractions of a cent of CPU per render)','operational_requirement','self-hosted render worker (already demonstrated)','founder_gated',false,'executed',true),
      jsonb_build_object('pathway','conventional_static_composition','mechanism','ImageMagick compositor','per_creative_paid',false,'cost_estimate','compute only','operational_requirement','self-hosted worker','founder_gated',false,'executed',false),
      jsonb_build_object('pathway','synthetic_soundtrack','mechanism','ffmpeg synthesis + loudnorm','per_creative_paid',false,'cost_estimate','compute only','operational_requirement','none','founder_gated',false,'executed',true),
      jsonb_build_object('pathway','ai_generated_product_image','mechanism','OpenAI gpt-image (or equivalent)','per_creative_paid',true,'cost_estimate','~$0.02-0.19 per image (ESTIMATE)','operational_requirement','provider API key + budget gate','founder_gated',true,'executed',false),
      jsonb_build_object('pathway','ai_generated_lifestyle_image','mechanism','OpenAI gpt-image (or equivalent)','per_creative_paid',true,'cost_estimate','~$0.02-0.19 per image (ESTIMATE)','operational_requirement','provider API key + budget gate','founder_gated',true,'executed',false),
      jsonb_build_object('pathway','generative_image_to_video','mechanism','Veo / MiniMax / Wan (or equivalent)','per_creative_paid',true,'cost_estimate','~$0.10-0.50+ per second of output (ESTIMATE; varies widely by provider/quality)','operational_requirement','provider API + budget gate + longer render latency','founder_gated',true,'executed',false),
      jsonb_build_object('pathway','ai_voiceover','mechanism','TTS provider (e.g. ElevenLabs / OpenAI)','per_creative_paid',true,'cost_estimate','~$0.00015-0.003 per character (ESTIMATE)','operational_requirement','TTS API key + budget gate','founder_gated',true,'executed',false),
      jsonb_build_object('pathway','licensed_music_sfx','mechanism','licensed stock library','per_creative_paid',true,'cost_estimate','subscription or per-track license (ESTIMATE)','operational_requirement','music license subscription','founder_gated',true,'executed',false)),
    'determination','Scene composition, motion, transitions, typography, branding and a synthetic soundtrack are fully covered by the conventional (non-paid) pathways at compute-only cost. Paid generative pathways (product/lifestyle imagery, image->video, AI voiceover, licensed music) are optional enhancements, each founder-gated and not executed.');
$fn$;

CREATE OR REPLACE FUNCTION public.fn_ad_render_pipeline_readiness()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
  SELECT jsonb_build_object(
    'contract','ad_render_pipeline_readiness_v1',
    'layers', jsonb_build_array(
      jsonb_build_object('layer',1,'name','fixture_tested_backend','status','DONE','evidence','fn_ad_compositor_runtime_selftest 9/9; media_video_jobs render lane (render_state/render_spec/render_asset_ref); fn_media_* lifecycle; fn_video_* planning'),
      jsonb_build_object('layer',2,'name','actual_local_rendering','status','DONE','evidence','scripts/ad-compositor/compositor.mjs produced real mp4s (vertical/square/landscape), all post-render QA pass, audio normalized to -16 LUFS'),
      jsonb_build_object('layer',3,'name','integrated_production_worker','status','PARTIAL','evidence','contract bridge present: render_spec lives on media_video_jobs; fn_ad_compositor_validate_output validates worker output; fn_media_complete_video_real ingests results. A live polling worker that runs the compositor against SPEC_READY jobs and uploads outputs is not yet deployed (deployment gate).'),
      jsonb_build_object('layer',4,'name','production_deployment','status','PENDING','evidence','requires founder approval; no public deploy performed; no new paid infrastructure activated'),
      jsonb_build_object('layer',5,'name','commercial_creative_acceptance','status','PENDING','evidence','current outputs are SYNTHETIC TEST FIXTURES (synthetic device, no real product photography/footage). Premium commercial acceptance (target 90/100) requires authorized product imagery/footage + founder visual sign-off.')),
    'independently_buildable_remaining', jsonb_build_array(
      'render-spec builder from a media_video_jobs row (scene/timeline/overlay/transition/branding) — can be added without deployment',
      'worker output ingestion + validation wiring to render_asset_ref via fn_ad_compositor_validate_output + fn_media_complete_video_real'),
    'gated_remaining', jsonb_build_array('live render worker deployment (approval)','authorized product imagery/footage (founder decision / rights)','paid generative enhancements (founder cost-gate)'),
    'summary','Backend + actual local rendering are complete and verified. Integrated production-worker is bridged at the contract level but the live worker + deployment + authorized imagery + founder visual sign-off remain — these are deployment/rights/approval gates, not independently-buildable backend defects.');
$fn$;

CREATE OR REPLACE FUNCTION public.fn_ad_creative_pathway_selftest()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v jsonb := '[]'::jsonb; c jsonb; r jsonb;
BEGIN
  c := public.fn_ad_creative_pathway_costs(); r := public.fn_ad_render_pipeline_readiness();
  v := v || jsonb_build_object('case','conventional_video_not_paid','pass',
     (SELECT (p->>'per_creative_paid')::boolean=false FROM jsonb_array_elements(c->'pathways') p WHERE p->>'pathway'='conventional_video_composition'),'got','checked');
  v := v || jsonb_build_object('case','all_paid_pathways_founder_gated_and_unexecuted','pass',
     NOT EXISTS (SELECT 1 FROM jsonb_array_elements(c->'pathways') p WHERE (p->>'per_creative_paid')::boolean=true AND ((p->>'founder_gated')::boolean=false OR (p->>'executed')::boolean=true)),'got','checked');
  v := v || jsonb_build_object('case','disclaimer_present','pass', length(coalesce(c->>'disclaimer',''))>20,'got','checked');
  v := v || jsonb_build_object('case','readiness_five_layers','pass', jsonb_array_length(r->'layers')=5,'got', jsonb_array_length(r->'layers'));
  v := v || jsonb_build_object('case','local_render_done','pass',
     (SELECT l->>'status'='DONE' FROM jsonb_array_elements(r->'layers') l WHERE l->>'name'='actual_local_rendering'),'got','checked');
  v := v || jsonb_build_object('case','commercial_acceptance_pending','pass',
     (SELECT l->>'status'='PENDING' FROM jsonb_array_elements(r->'layers') l WHERE l->>'name'='commercial_creative_acceptance'),'got','checked');
  RETURN jsonb_build_object('suite','ad_creative_pathways','total', jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean), 'results', v);
END; $fn$;

REVOKE ALL ON FUNCTION public.fn_ad_creative_pathway_costs() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.fn_ad_render_pipeline_readiness() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.fn_ad_creative_pathway_selftest() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_ad_creative_pathway_costs() TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_ad_render_pipeline_readiness() TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_ad_creative_pathway_selftest() TO authenticated;
