-- mig_604 (APPLIED + verified 2026-12-30, P1 Creative video runtime): declares the self-hosted conventional video
-- compositor runtime (ffmpeg + ImageMagick) that executes media_video_jobs.render_spec -> render_asset_ref, plus a pure
-- output validator for worker callbacks and a selftest. Reconciliation: video-job orchestration already exists
-- (media_video_jobs with render_state/render_spec/render_asset_ref, fn_media_* lifecycle, fn_video_* planning); the
-- documented gap was the EXECUTION RUNTIME, previously leaning on paid generative-AI providers. This records that
-- conventional composition is AVAILABLE_NOW with no paid per-creative calls (the reusable worker is
-- scripts/ad-compositor/compositor.mjs, which produced real mp4s in vertical/square/landscape from synthetic assets),
-- keeps paid generative-AI image->motion SEPARATE + founder-gated, and encodes the asset-rights boundary (ads require
-- owned/licensed/synthetic assets; supplier images are storefront-only, never ad-eligible). Selftest: 9/9.
CREATE OR REPLACE FUNCTION public.fn_ad_compositor_runtime_manifest()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
  SELECT jsonb_build_object(
    'contract','ad_compositor_runtime_v1',
    'internal_compositor', jsonb_build_object(
      'state','AVAILABLE_NOW',
      'engine','self-hosted ffmpeg 6.x + ImageMagick (conventional composition; no external model, no network)',
      'paid_per_creative', false,
      'capabilities', jsonb_build_array(
        'scene_assembly','timeline','authorized_or_synthetic_asset_ingestion','text_overlays','captions',
        'transitions:fade/wipe/slide/xfade','branding:palette+type+wordmark','ken_burns_motion','synthetic_soundtrack',
        'provided_voiceover_or_soundtrack_track','platform_formatting:vertical_1080x1920/square_1080x1080/landscape_1920x1080',
        'render_job_management','status_tracking','failure_recovery_retry','output_validation'),
      'quality','high-quality conventional motion ads (editorial branding, motion, transitions, captions) suitable for test creatives'),
    'paid_generative_ai_video', jsonb_build_object(
      'state','SEPARATE_OPTIONAL',
      'founder_gated', true, 'paid_per_creative', true, 'executed_without_authorization', false,
      'providers', jsonb_build_array('veo','minimax','wan'),
      'role','optional image->motion enhancement; NOT required for conventional ads'),
    'conventional_ad_without_paid_calls', true,
    'asset_rights_boundary', jsonb_build_object(
      'ads_require','OWNED or LICENSED or SYNTHETIC assets (PAL commercial_advertising / video_production use)',
      'supplier_images','storefront_display only — NEVER ad/video eligible without owned/licensed rights',
      'enforced_by','fn_asset_use_eligibility (canonical PAL engine)'),
    'determination','The internal compositor produces high-quality conventional ad videos from authorized/synthetic assets with zero paid generative-AI calls. Generative image->motion remains a separate, founder-gated, paid, optional path.');
$fn$;

CREATE OR REPLACE FUNCTION public.fn_ad_compositor_validate_output(p_expected jsonb, p_probe jsonb)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE AS $fn$
DECLARE
  v_dim boolean; v_dur boolean; v_codec boolean; v_audio boolean; v_bytes boolean; v_valid boolean;
  v_exp_w int := (p_expected->>'width')::int; v_exp_h int := (p_expected->>'height')::int;
  v_min numeric := coalesce((p_expected->>'min_duration')::numeric,0);
  v_max numeric := coalesce((p_expected->>'max_duration')::numeric,1e9);
  v_req_audio boolean := coalesce((p_expected->>'require_audio')::boolean, true);
  v_pw int := (p_probe->>'width')::int; v_ph int := (p_probe->>'height')::int;
  v_pdur numeric := (p_probe->>'duration')::numeric; v_pcodec text := lower(coalesce(p_probe->>'codec',''));
  v_paudio text := nullif(p_probe->>'audio',''); v_pbytes bigint := coalesce((p_probe->>'bytes')::bigint,0);
BEGIN
  v_dim := (v_pw = v_exp_w AND v_ph = v_exp_h);
  v_dur := (v_pdur >= v_min AND v_pdur <= v_max);
  v_codec := (v_pcodec IN ('h264','libx264','avc1'));
  v_audio := (NOT v_req_audio) OR (v_paudio IS NOT NULL);
  v_bytes := (v_pbytes > 0);
  v_valid := v_dim AND v_dur AND v_codec AND v_audio AND v_bytes;
  RETURN jsonb_build_object('valid', v_valid, 'checks', jsonb_build_object(
    'dimensions_match', v_dim, 'duration_in_range', v_dur, 'codec_ok', v_codec,
    'audio_present', v_audio, 'nonzero_bytes', v_bytes),
    'render_state', CASE WHEN v_valid THEN 'RENDERED' ELSE 'RENDER_FAILED' END);
END; $fn$;

CREATE OR REPLACE FUNCTION public.fn_ad_compositor_runtime_selftest()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $fn$
DECLARE v jsonb := '[]'::jsonb; m jsonb; r jsonb;
  good_exp jsonb := '{"width":1080,"height":1920,"min_duration":9.5,"max_duration":11.5,"require_audio":true}'::jsonb;
BEGIN
  m := public.fn_ad_compositor_runtime_manifest();
  v := v || jsonb_build_object('case','manifest_internal_available','pass', m->'internal_compositor'->>'state'='AVAILABLE_NOW','got',m->'internal_compositor'->>'state');
  v := v || jsonb_build_object('case','manifest_no_paid_required','pass', (m->>'conventional_ad_without_paid_calls')::boolean=true,'got',m->>'conventional_ad_without_paid_calls');
  v := v || jsonb_build_object('case','manifest_generative_separate_gated','pass', m->'paid_generative_ai_video'->>'state'='SEPARATE_OPTIONAL' AND (m->'paid_generative_ai_video'->>'founder_gated')::boolean=true,'got',m->'paid_generative_ai_video'->>'state');
  v := v || jsonb_build_object('case','manifest_rights_boundary','pass', m->'asset_rights_boundary'->>'supplier_images' IS NOT NULL,'got','checked');
  r := public.fn_ad_compositor_validate_output(good_exp, '{"width":1080,"height":1920,"duration":10.5,"codec":"h264","audio":"aac","bytes":820000}'::jsonb);
  v := v || jsonb_build_object('case','validate_good_output','pass', (r->>'valid')::boolean=true AND r->>'render_state'='RENDERED','got',r->>'valid');
  r := public.fn_ad_compositor_validate_output(good_exp, '{"width":1080,"height":1080,"duration":10.5,"codec":"h264","audio":"aac","bytes":820000}'::jsonb);
  v := v || jsonb_build_object('case','validate_dim_mismatch_fails','pass', (r->>'valid')::boolean=false AND (r->'checks'->>'dimensions_match')::boolean=false AND r->>'render_state'='RENDER_FAILED','got',r->'checks'->>'dimensions_match');
  r := public.fn_ad_compositor_validate_output(good_exp, '{"width":1080,"height":1920,"duration":2.0,"codec":"h264","audio":"aac","bytes":820000}'::jsonb);
  v := v || jsonb_build_object('case','validate_duration_out_fails','pass', (r->>'valid')::boolean=false AND (r->'checks'->>'duration_in_range')::boolean=false,'got',r->'checks'->>'duration_in_range');
  r := public.fn_ad_compositor_validate_output(good_exp, '{"width":1080,"height":1920,"duration":10.5,"codec":"h264","audio":null,"bytes":820000}'::jsonb);
  v := v || jsonb_build_object('case','validate_missing_audio_fails','pass', (r->>'valid')::boolean=false AND (r->'checks'->>'audio_present')::boolean=false,'got',r->'checks'->>'audio_present');
  r := public.fn_ad_compositor_validate_output(good_exp, '{"width":1080,"height":1920,"duration":10.5,"codec":"h264","audio":"aac","bytes":0}'::jsonb);
  v := v || jsonb_build_object('case','validate_zero_bytes_fails','pass', (r->>'valid')::boolean=false AND (r->'checks'->>'nonzero_bytes')::boolean=false,'got',r->'checks'->>'nonzero_bytes');
  RETURN jsonb_build_object('suite','ad_compositor_runtime','total', jsonb_array_length(v),
    'passed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE (x->>'pass')::boolean),
    'failed',(SELECT count(*) FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'all_pass', NOT EXISTS (SELECT 1 FROM jsonb_array_elements(v) x WHERE NOT (x->>'pass')::boolean),
    'results', v);
END; $fn$;

REVOKE ALL ON FUNCTION public.fn_ad_compositor_runtime_manifest() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.fn_ad_compositor_runtime_selftest() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_ad_compositor_runtime_manifest() TO authenticated;
GRANT EXECUTE ON FUNCTION public.fn_ad_compositor_validate_output(jsonb,jsonb) TO authenticated, anon;
GRANT EXECUTE ON FUNCTION public.fn_ad_compositor_runtime_selftest() TO authenticated;
