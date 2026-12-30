# Creative Ad Studio — Independent Video-Composition / Rendering Runtime

_Strateloq Technologies · P1 (2026-12-30) · founder-owned Creative Ad Studio_

## 1. Problem and reconciliation

Video-job **orchestration** already existed and was NOT rebuilt:

- `media_video_jobs` (with `render_state`, `render_spec`, `render_asset_ref` — an internal render lane distinct from
  the paid `provider`/`provider_job_id`/`video_asset_ref` lane), `media_video_scenes`.
- Lifecycle: `fn_media_create_video_job`, `fn_media_prepare_video_job`, `fn_media_dispatch_video_job`,
  `fn_media_complete_video_real`, `fn_media_retry_video_job`, `fn_media_video_claim_gate`.
- Planning / safety: `fn_video_creative_director_plan`, `fn_video_scene_executor_contract`,
  `fn_video_generation_authorization_state`, `fn_video_generation_cost_estimate`, `fn_creative_production_capabilities`.

The documented gap was the **execution runtime**: the component that consumes a prepared `render_spec` and produces an
actual video file. The prior capability assessment reported this as `MISSING_EXECUTION_RUNTIME` and noted that video
generation leaned on **paid external generative-AI** providers (Veo / MiniMax / Wan).

## 2. What was built (no duplication)

A **self-hosted conventional compositor runtime** that fills exactly that gap, using tools already present in the
environment — **no paid generative AI, no network, no external model**:

- `scripts/ad-compositor/compositor.mjs` — the reusable render worker. Consumes a `render_spec` (scenes + brand +
  formats) and renders a real `.mp4` per platform format with **ffmpeg 6.x + ImageMagick**:
  - synthetic/owned frame assets composed with ImageMagick (`convert`);
  - **scene assembly + timeline** (per-scene durations);
  - **Ken Burns motion** (`zoompan`);
  - **transitions** (`xfade`: fade / wipe / slide);
  - **text overlays + captions + branding** (headline, sub-caption, brand wordmark, palette + type);
  - **synthetic soundtrack** bed (accepts a provided voiceover/soundtrack track in place of the synthetic bed);
  - **platform formatting**: vertical 1080×1920, square 1080×1080, landscape 1920×1080.
- `fn_ad_compositor_runtime_manifest()` (mig_604) — in-DB capability declaration: internal compositor `AVAILABLE_NOW`,
  paid generative-AI video `SEPARATE_OPTIONAL` + founder-gated, and the asset-rights boundary.
- `fn_ad_compositor_validate_output(expected, probe)` (mig_604) — pure output validator for worker callbacks
  (dimensions, duration range, codec, audio present, nonzero bytes → `RENDERED` | `RENDER_FAILED`), enabling status
  tracking + failure recovery against `media_video_jobs.render_state` / `render_asset_ref`.
- `fn_ad_compositor_runtime_selftest()` — 9/9 (manifest + validator positive/negative cases).

## 3. Actual rendering demonstration (verified)

`node scripts/ad-compositor/compositor.mjs --demo <outDir>` produced three real videos from synthetic assets, rendered
in ~14 s total:

| Format | Resolution | Duration | Codec | Audio | Size |
|---|---|---|---|---|---|
| vertical | 1080×1920 | 11.10 s | h264 (high) | aac | ~0.87 MB |
| square | 1080×1080 | 11.10 s | h264 (high) | aac | ~0.83 MB |
| landscape | 1920×1080 | 11.10 s | h264 (high) | aac | ~0.82 MB |

Every frame carries a `SYNTHETIC TEST FIXTURE · NOT A COMMERCIAL AD` label — these are engineering fixtures, not
commercial creatives.

## 4. Determination

**The internal compositor produces high-quality conventional ad videos (motion, transitions, captions, branding,
platform formats) from authorized/synthetic assets with zero paid per-creative calls.** Paid generative-AI image→motion
(Veo / MiniMax / Wan) remains a **separate, founder-gated, optional** enhancement — it is not required for conventional
ads and is never executed without explicit founder authorization.

## 5. Asset-rights boundary (enforced by the canonical PAL engine)

Advertising/video creatives require **owned / licensed / synthetic** assets (PAL `commercial_advertising` /
`video_production` use). **Supplier images are `storefront_display`-only and are NEVER ad/video-eligible** without
owned/licensed rights. This is the same `fn_asset_use_eligibility` engine that gates storefront publication; it keeps
the Discovery / Store Creation / Creative contexts independent.

## 6. Controls

No spend, no paid generation, no network, no publish. The runtime is additive to the existing job orchestration; it does
not alter `media_video_jobs` lifecycle functions. Outputs above are reproducible test fixtures (not committed as binaries).
