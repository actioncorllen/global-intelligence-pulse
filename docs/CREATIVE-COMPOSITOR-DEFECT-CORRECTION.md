# Creative Ad Studio — Compositor Defect Correction & Premium Upgrade (v2)

_Strateloq Technologies · 30 December 2026 · continues from `9f64ed0` · `scripts/ad-compositor/compositor.mjs`_

The founder accepted the v1 **technical rendering** (real mp4s, correct formats/codecs, no paid AI) but **rejected premium
quality** (~35/100 vs a 90/100 target). This upgrade corrects the demonstrated defects in the existing compositor (no
rebuild) and adds four creative directions, with before/after evidence. **Outputs remain synthetic test fixtures** — not
accepted commercial advertisements.

## Defects corrected (every item from the acceptance note)

| Defect (v1) | Correction (v2) | Evidence |
|---|---|---|
| Clipped headlines (vertical) | Caption-based **auto-fit + auto-wrap** typography sized to a safe box | No clipped headline in any of 8 renders; frames verified |
| Unintended text overlap on transitions | Each text block rendered in its **own non-overlapping safe-zone box** | Pre-render check: scene asset dims == format; no overlap by construction |
| Excessive empty space | Device illustration now on **every** scene (incl. hook/cta), scaled per role | Hook/CTA frames filled; balanced composition |
| Weak visual hierarchy | Explicit **eyebrow → headline → sub → CTA → brand** scale + colour system | Frames verified |
| Repetitive scene compositions | **Dynamic per-scene** gradient (linear/radial alternation) + layout | 4 scene types, alternating backgrounds |
| Insufficient motion variety | Per-scene **zoom-in / zoom-out / pan-left / pan-right** cycle | zoompan variants in filtergraph |
| Poor opening hooks | Scene 0 = large device reveal + punchy headline + faster zoom | Hook scene |
| Extremely quiet audio (−47.5 dBFS) | **EBU R128 loudnorm** to I=−16 LUFS, TP −1.5 | measured: **−48.4 → −16.0 LUFS** on every render |
| Missing product-focused storytelling | Scene arc: **hook → feature → benefit → CTA**, product-specific copy | 4-scene narrative |
| Weak calls to action | Dedicated **CTA button** (ghost/solid/sharp/button per direction) | CTA frames |

## New capabilities implemented

Automatic typography scaling + wrapping; platform-specific safe zones (vertical reserves top/bottom UI area); smooth
gradient readability scrims (seam removed); text collision/overflow avoidance (per-box layout); audio normalization;
caption readability (scrim + muted-sub contrast); aspect-ratio-specific layout (landscape = left text column + right
device via rule-of-thirds; vertical/square = stacked); **automated pre-render QA** (scene-asset dimension check) and
**post-render QA** (ffprobe dimensions/duration/codec/audio + ebur128 integrated loudness within −18…−13 LUFS). A render
fails QA if any check fails.

## Four creative directions (§4) — materially different

| Direction | Palette / accent | Type | Motion | CTA |
|---|---|---|---|---|
| **CINEMATIC** | charcoal → warm, gold | serif display | slow zoom-in | ghost outline |
| **LIFESTYLE** | warm light cream, terracotta (light theme) | sans | gentle pan | solid |
| **TECH** | dark teal, cyan | sans | zoom-out + pan | sharp |
| **DIRECT_RESPONSE** | dark warm, bold orange | sans | punchy zoom | button |

All 8 renders (4 directions × {vertical 1080×1920, landscape 1920×1080}) pass QA; square also supported. Loudness −16 LUFS
on every output. (Full-set ffprobe/QA JSON produced by the worker.)

## Before / after (measured)

- Audio integrated loudness: **−48.4 LUFS → −16.0 LUFS** (target −16; TP −1.5). mean_volume −47.5 dB → normalized.
- Typography: headline clipping present → **none** (auto-fit caption boxes).
- Composition: text-only top third with empty lower half → **full-frame balanced** composition with device + hierarchy.
- QA: none → **automated pre/post-render gates** on every render.

## Honest benchmark position (§11) — not fabricated

This is a qualitative **engineering** assessment of composition craft, not a commercial-performance score and not a
founder acceptance. Measured conversion performance is not claimed.

- The v2 compositor materially raises composition craft (typography, hierarchy, motion, audio, QA, format adaptation)
  well above the rejected v1 baseline.
- **Ceiling constraint:** outputs use a *synthetic geometric device*, not real product photography/footage. A
  synthetic-asset ad cannot legitimately reach the 90/100 premium-commercial bar; that requires authorized product
  imagery/footage (see §10 dependency below) **and** the founder's visual sign-off.
- Therefore I do **not** claim premium commercial acceptance. I claim: the demonstrated defects are fixed, and the
  conventional compositor is capable of premium-grade composition once fed authorized product assets.

## Smallest remaining imagery/generation dependency (§10)

The one blocker to commercial-grade creatives is **authorized product imagery/footage** for the selected workspace
product (3-Channel Dash Cam, `product_id 66b60d77-d5a3-43a6-8d02-d5020ee50e50`, supplier_product_id `1980170173102026754`).
Options, cheapest first:
1. **Founder-owned product photography** (if the founder has/takes photos) — $0, immediately usable for ads (owned lane).
2. **Properly licensed supplier imagery** with written advertising/derivative rights — supplier-dependent; CJ has stated
   it does not issue commercial licences for product images (per the completed 22-Nov-2026 determination; not re-opened).
3. **Paid AI product/lifestyle imagery** — founder cost-gated, ~$0.02–0.19/image (ESTIMATE); optional enhancement.
4. **Physical product sample** for original photography — requires founder approval with full costing (not requested here;
   provide product/supplier/variant/market/product cost/shipping/total if the founder wants to pursue this).

No purchase, no paid generation, and no live advertisement were executed.

## Controls

No spend, no publish, no paid generation, no network. Outputs are reproducible synthetic fixtures (gitignored). PAL,
tenant/country isolation, founder-only controls, GOLD 11/22, 2,423 PricesAPI credits, CJ closure + ticket — all preserved.
