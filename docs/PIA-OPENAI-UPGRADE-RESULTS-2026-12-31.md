# PIA — OpenAI image-model upgrade + premium photographic breakthrough (2026-12-31)

Preserves commit dd4ead9, the secure signer (pia-ref-sign), verified authorization tests, the permanent creative Skill and all
PIA infrastructure. No benchmarks lowered. PIA.01–PIA.11 remain OPEN pending consistent quality + founder visual acceptance.

## 1. Corrected model diagnosis (authoritative, from our own account)
The earlier 400 was NOT only an org-verification issue: `gpt-image-1` was retired (23 Oct 2026). A live `GET /v1/models` with our
connected credential (org `user-b6j0ddbemgwtqc88slrmwlip`, project `proj_exdJP54Rz9YW51KztsKRRwjl`) returns current image models,
all active (`shutdown_date: null`) and requiring NO organization verification for our account:
- `gpt-image-2.6-sunburst`, `gpt-image-2.6-flare` (newest)
- `gpt-image-2.5-sunburst`, `gpt-image-2.5-flare`
- `gpt-image-2`, `gpt-image-2-2026-04-21` (sunset 2027-02-10)

Endpoint compatibility confirmed empirically: `gpt-image-2.6-sunburst` works on the existing `POST /v1/images/edits` multipart
flow (image + prompt + size + quality), returns `data[0].b64_json`, honours `quality:"high"` and `size:"1024x1024"` /
`"1536x1024"`. (OpenAI's doc hosts are not on this environment's network allowlist, so model identifiers/params were verified
against the live account API rather than the docs page.)

## 2. Adapter upgrade (reused, not duplicated)
`Strateloq - Creative Image Executor` (n8n `xgqAoBnZbI2vwFPW`) upgraded in place:
- Configurable model: `body.model` (default `gpt-image-2.6-sunburst`) — future retirements no longer break the pipeline.
- Configurable `body.quality` (default `high`) and safe `body.size` default (`1024x1024`); removed the hard-coded retired
  `gpt-image-1`.
- Added persistence: Normalize → Upload To Storage (service-role) → Result, writing to `pulse-generated-media/openai-commercial/`
  and returning a `storage_ref`, so outputs are evaluable and PAL-governed like the Gemini path.
- Credentials, endpoint, secure reference signing (`pia-ref-sign`), tenant isolation and expenditure controls unchanged.

## 3. Controlled model comparison (identical reference + identical photographic brief)
Same signed URL of the identity-correct Strateloq studio reference (v5) and the same photographic prompt sent to both models:

| Model | looks_like_photo | pads | LED | identity | photorealism | total | critical_fail |
|---|---|---|---|---|---|---|---|
| Gemini 2.5 flash image | false | 6 | P03 | 95 | 40 | 66 | TRUE (CGI) |
| **OpenAI gpt-image-2.6-sunburst** | **true** | 6 | P03 | 95 | 90 | **93** | **false** |

Conclusion: the CGI appearance was driven by the **model**, not by identity, the prompt, or the synthetic reference — the same
synthetic reference yields authentic photography under gpt-image-2.6-sunburst. (This also answers §3's reference question: the
synthetic reference is not the cause; a reference-conditioned gpt-image-2.6 edit is photographic.)

## 4. Two priority outputs (operational evaluator, real pixels)
Both PASS the 90 threshold, no critical fails; confirmed by eye and against the archived benchmarks:
- **Standalone** `openai-commercial/oai26-standalone-30879.png` (1024²): total **93** — photo=true, 6 pads, P03, identity 95,
  photorealism 90, materials 90, lighting 90, composition 95, plausibility 95. No deficiencies. Compared to Benchmark A: matches
  studio realism.
- **Adult in-action** `openai-commercial/oai26-inaction-30880.png` (1536×1024): total **92** — photo=true, 6 pads, P03, identity
  95, photorealism 90. Minor notes: slightly smooth athlete skin; glove contact a touch light. Compared to Benchmark B: equal
  photographic/ad-grade realism, device identity intact, believable athlete, scale and gym scene.

Final acceptance remains the founder's visual call — not claimed here as accepted.

## 5. Budget reconciliation (within the $3 pilot ceiling)
OpenAI image-token usage recorded per generation (gpt-image-2.6-sunburst, quality high): test edit 1756, standalone 1756,
in-action 1372 image-output tokens (+~3.8k input image tokens total). Exact per-image gpt-image-2.6 price could not be fetched
(OpenAI docs host not allowlisted); even at the prior gpt-image-1 high-quality rate the three OpenAI images add well under
$0.55. Combined with prior Gemini generations and (cheap) vision-judge calls, estimated cumulative pilot spend ≈ **$0.65–0.90 of
$3**. No new subscription/provider/video spend; no org verification/purchase required.

## 6. Remaining to automate (founder-requested; no founder photo dependency)
Automatic creation from My Searches products stays the objective — no mandatory founder-owned photography. Still to build:
- Authenticated **My Searches PAL wrapper** (verify_jwt edge function: user session + founder authorization + tenant/PAL
  ownership check, fronting `pia-ref-sign`) before frontend rollout.
- Secure **reference-storage automation** (register a product's Strateloq-authored reference to storage automatically on
  selection, service-role, PAL-governed).
- Automated **quality-improvement workflow** (generate → operational evaluator → auto-correct/regenerate under threshold → stop
  at pass, bounded spend).
- Second-category demonstration to prove reuse.

## 7. Provenance / rights
Both outputs are Strateloq-generated via OpenAI gpt-image-2.6-sunburst from a Strateloq-authored reference representation. No
supplier/benchmark imagery used as a generation input. PAL, tenant isolation, provider budgets and security intact.
