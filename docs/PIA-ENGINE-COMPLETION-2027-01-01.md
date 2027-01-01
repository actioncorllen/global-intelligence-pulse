# PIA engine completion — §1–§8 progress (2027-01-01)

Preserves commit 94209cb, the GPT Image 2.6 Sunburst integration, secure signer (pia-ref-sign), permanent Skill, benchmark
registry and all PIA.01–PIA.11 infrastructure. PIA.01–PIA.11 remain OPEN pending the full automated workflow + founder visual
acceptance. No benchmarks lowered. Within the $3 pilot ceiling; no new subscription/provider/video spend.

## §1 Premium model registered + provider-independent selection — DONE
- `fn_pia_model_selection(deliverable, tier)` (mig_621): premium ⇒ OpenAI `gpt-image-2.6-sunburst` (pilot-validated) with Gemini
  fallback; draft ⇒ Gemini. Lists active account models; flags `gpt-image-1` retired (2026-10-23). Selection governed by
  quality/capability/cost; model is configurable per request (`body.model`/`quality`/`size`) — retirements are config, not code.
- `fn_pia_image_creative_direction` (mig_622) now emits the selected model/provider/fallback + reference_mode
  (REFERENCE_CONDITIONED or FROM_SPECIFICATION) + the four commercial aspect ratios. Verified: creative-direction returns
  `gpt-image-2.6-sunburst`.

## §2 Successful methodology recorded in the Skill — DONE
`skills/premium-product-visual/SKILL.md` §10 records: the decisive lesson (CGI was the MODEL, not reference/prompt — Gemini 66
vs gpt-image-2.6 92–93 on identical inputs), validated settings (edits + generations endpoints, native sizes incl. 2K),
the winning anti-CGI photographic prompt pattern, the in-action pattern, the validated results table, and cost discipline.
Future products inherit this automatically via the Skill + `fn_pia_model_selection`.

## §5 Production resolution + commercial aspect ratios — DONE (native, not upscaled)
gpt-image-2.6-sunburst generates **native 2K (`2048x2048`)** — verified genuine detail (evaluator 91, looks_like_photo=true,
6 pads, P03; mesh micro-texture slightly soft on extreme close inspection only). Native sizes: 1:1=1024²/2048², portrait
1024×1536, landscape 1536×1024. The four commercial ratios are produced by cropping native output (no upscaling that fakes
detail): 1:1, 4:5 (1024×1280), 9:16 (864×1536), 16:9 (1536×864). 4K would require upscaling, which adds pixels not captured
detail — not represented as real detail.

## §6 Cross-category reusability — DONE
Different category (Men's RFID Minimalist Bifold Wallet, `45d76312-…`) produced through the SAME engine with **no
product-specific code** and **no stored reference** — FROM_SPECIFICATION text-to-image via the upgraded executor. Operational
evaluator: **total 92, looks_like_photo=true**, realistic leather + brushed-metal materials, no critical fail. Confirms the
workflow generalises across categories.

## §3 Automatic My Searches production integration — IN PROGRESS
Chain My Searches → Selected Product → Verified Spec → Eligible Reference Resolution → Creative Director → Premium Generation →
Quality Evaluation → Correction → Commercial Asset Library. Built: creative director, model selection, reference resolution,
executors (edits + generations, persist to storage), secure signer, evaluator. REMAINING (needs an edge-function deploy, which
the session safeguard gates for founder approval): the authenticated founder-only My Searches wrapper (verify_jwt + tenant +
PAL ownership check fronting `pia-ref-sign`) and automatic reference-storage registration on product selection. No routine
manual uploads/encoding/founder intervention in the target design.

## §4 Automated quality-improvement loop — IN PROGRESS
Components exist and are proven individually (generate → operational pixel evaluator → benchmark thresholds → defect list →
correction prompt → bounded regenerate). REMAINING: wire them into one bounded controller (generate→evaluate→if<90 or
critical_fail, correct+regenerate up to N, preserve the best passing result, reject inferior) so the founder need not manually
flag obvious defects. To be built in n8n (no approval needed) next.

## §7 Remaining commercial image package — GATED on founder acceptance of the two priority outputs
Alt angles, detail/macro, lifestyle, feature/benefit, storefront hero, static ad — each at premium quality, identity + rights
preserved. Not yet generated (budget-gated + acceptance-gated).

## §8 Budget reconciliation (within $3; no new authority used)
OpenAI gpt-image-2.6-sunburst generations this programme: 7 (1024², 1536×1024, 1024×1536, 2048², plus the earlier two priority
+ test). Per-generation image-token usage is recorded in the executions. Exact per-image gpt-image-2.6 price is not confirmable
from here (OpenAI docs/billing hosts are not on the network allowlist). Estimated cumulative pilot spend is **~$1.1 (token-rate
basis) to ~$2.0 (per-image high-tier basis)** of $3 — under the ceiling but non-trivial, so §7's additional generations should
wait for founder acceptance and a billing-dashboard confirmation of actual charges. Gemini remains the low-cost draft tier.

## Validated outputs (operational evaluator, real pixels)
standalone 93 · in-action 92 · native-2K studio 91 · cross-category wallet 92 — all looks_like_photo=true, no critical fail.
Final commercial/visual acceptance remains the founder's. Provenance: Strateloq-generated via gpt-image-2.6-sunburst from
Strateloq-authored references or verified specifications; no supplier/benchmark imagery used as a generation input; PAL,
tenant isolation, provider budgets and security intact.
