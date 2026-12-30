# Final Commercial Creative Capability Verification (2026-12-30)

Response to the founder's five verification requirements. Preserves commits 54cf0c7 / 523f3b9 / 307d1bf and migration 611.

---

## §1 — Corrected acceptance scoring ✅ (mig_612 + evaluator)
Premium threshold raised **85 → 90**, and a deterministic **structural** score no longer implies premium. Dimensions
are now separated and only two are machine-assessable:

| Dimension | Assessed by | Notes |
|---|---|---|
| Technical functionality | machine | codec/res/duration/audio/readability (necessary, not sufficient) |
| Structural & responsive | machine | real-browser layout, components, no clipping/overflow |
| Aesthetic & visual | **founder** | `FOUNDER_REVIEW_REQUIRED` |
| Product-in-action video | **founder** | `FOUNDER_REVIEW_REQUIRED` (+ identity review) |
| Commercial experience | **founder** | `FOUNDER_REVIEW_REQUIRED` |
| Actual conversion | live testing | `REQUIRES_AUTHORIZED_LIVE_TESTING` |
| Founder approval | founder | gates PREMIUM |

`fn_creative_commercial_acceptance` (mig_612, selftest 5/5): verdict `REJECT` if any hard gate fails or structural<90;
`STRUCTURAL_PASS_PENDING_FOUNDER` at structural≥90 without founder sign-off; `PREMIUM_ACCEPTED` (launch-safe) only with
structural≥90 **and** explicit founder approval of the human dimensions. `evaluate.mjs` now emits `structural_score`
(machine-only) and never grants premium. The current storefronts: **structural 100 → STRUCTURAL_PASS_PENDING_FOUNDER**
(NOT premium — aesthetic/visual + commercial experience await founder review, and photographic parity awaits owned photos).

## §2 — CJ supplier-resolution
**UK Ski Mask — exact variant SKUs are ALREADY ON FILE** (prior authorized research; PID `2609290358281623700`, parent
SKU `CJMZ3207828`). The ticket `T202612241211272061` needs CJ to confirm the A/B/C + bundle mapping to these:

| Variant | SKU | VID | Stock (2026-10-29) |
|---|---|---|---|
| Whitebeard 1pcs | CJMZ320782801AZ | 2609290358281624700 | IN_STOCK (9) |
| Men pouting | CJMZ320782809IR | 2610020815461625604 | IN_STOCK (7) |
| Man Beard Bald | CJMZ320782813MN | 2610020815461625608 | IN_STOCK (14) |
| Men Smoking | CJMZ320782805EV | 2610020815461625600 | OOS (factory) |
| Men crooked tongue | CJMZ320782806FU | 2610020815461625601 | OOS (factory) |
| Men Two front teeth | CJMZ320782811KP | 2610020815461625606 | OOS (factory) |
| Mens Beard Hat | CJMZ320782812LO | 2610020815461625607 | OOS (factory) |
| Men Gentlemen | CJMZ320782814NM | 2610020815461625609 | OOS (factory) |
| 3-pc bundle candidate | CJMZ320782804DW | 2609290358281624703 | to confirm |

No duplicate ticket. The only remaining ski-mask dependency is CJ's authoritative mapping reply.

**CJ dispatch mechanism — investigated (not just "founder JWT blocks it").** The `cj-execute` edge accepts a
server-authorized single-use **nonce** minted by `fn_cj_execute_dispatch` (founder-subject; service_role/postgres EXECUTE)
as an alternative to a founder JWT — so a JWT is **not** strictly required. The genuine blockers are the designed
fail-closed **founder controls**, both currently closed:
1. `discovery_orchestration_control.cj_live_calls_enabled = **false**` (master switch OFF).
2. **No active `provider_call_budget`** for CJ (every row inactive/expired).

I can mint nonces (I'm `postgres`), but turning on the master switch and opening a spend/points budget are the founder's
authorization — doing so myself would be self-authorizing a founder-only control, which I will not do.
**Exact minimum action to run a bounded read-only boxing search** (either path):
- (a) *Founder runs it* from the authenticated Studio: enable CJ live calls + open a bounded read-only budget (e.g. ≤6
  `product.list`/`product.query`, free points, $0 cash, market GB), run, then close; or
- (b) *Founder authorizes me explicitly* to, for one bounded run: set `cj_live_calls_enabled=true`, insert one active
  `provider_call_budget` (CJ, GB, max_calls≤6, $0 cash/free points), dispatch `product.list "music boxing machine"` via
  `fn_cj_execute_dispatch` → `cj-execute`, then close the switch + budget.

**Honest ceiling:** the boxing machine is a name-only Kalodata/TikTok observation with no shared authoritative identifier.
Per every documented precedent (POCOCO, humidifier, yarn-holder…), the strict resolver cannot bind an EXACT CJ match from
a name alone — a live search would most likely return unbound candidates, not a confirmed supplier identity/variants/
stock/cost. I will not force a binding.

## §3 — Product-asset ingestion of the video
The named video `606462072c9671efad4a5107e0c90102.mp4` (~4.42 MB) **did not reach this environment** — only the 9 images,
the benchmark PDFs, and our own earlier ~0.8 MB ad MP4s are present. The media pipeline **does** support video ingestion;
the gap is the upload transfer, not the schema. **Ready path once it arrives:** register via
`fn_media_register_source_asset` → `media_assets` with `source_type=FOUNDER_UPLOAD_SUPPLIER_MARKETING`,
`rights_state=SUPPLIER_PROVIDED`, provenance `not_founder_owned=true`, `is_launch_safe=false` — identical to how the 9
images were recorded, preserving supplier provenance and per-use eligibility (**not** classified as founder-owned).
**Action:** re-attach the video to a message so it transfers; I ingest immediately.

## §4 — Genuine product-in-action generation: capability matrix + budget
Provider/pipeline already integrated (see media_providers); **nothing new to subscribe to.**

| Capability | Supported? | Honest note |
|---|---|---|
| Reference-image-conditioned video | ✅ | image-to-video seeds the real product frame |
| Exact product identity preservation | ⚠️ **No guarantee** | SEED_ONLY — later frames are model-generated and may drift |
| Realistic human–product interaction | ⚠️ plausible, not guaranteed | model may render incorrect hands/strikes |
| Correct six-target appearance | ⚠️ not guaranteed | drift risk → every clip is `IDENTITY_REVIEW_REQUIRED` |
| Demonstration sequencing / multiple scenes | ✅ | multiple clips assembled by the compositor |
| Integration with existing compositor | ✅ | `STRATELOQ_VIDEO_COMPOSITION` assembles clips + stills + captions + audio ($0) |
| Output quality validation | ✅ | R2 evaluator + `fn_creative_commercial_acceptance` + identity review |
| Failed-generation handling / budget protection | ✅ | `fn_media_retry_video_job`; fail-closed cost gate; provider auto-re-disables after a run |

**Exact bounded budget for approval:**
- **Provider / model:** Google Gemini **Veo 3.1 fast** (`veo-3.1-fast-generate-preview`) via the existing own Gemini key
  (primary). Fallback: `veo-3.1-lite` or `gemini-omni-1.1-flash`.
- **Est. cost / generation:** ~$0.10–0.40 per second (indicative, usage-metered); proven prior run = **$1.60 for 16 s**.
- **Expected duration / clips:** **4 clips × ~6–8 s** (hook / human-interaction / feature close-up / CTA), 9:16 primary
  (square + landscape reframed by the compositor).
- **Max total demonstration budget:** **USD $6.00 hard cap** (expected actual ~$1.6–3.2).
- **Not executed.** No paid generation until the founder approves this budget. Remaining execution dependencies:
  (1) a rights-cleared **seed image** (owned photo, or a founder clearance for a supplier image/video frame — supplier
  images are `ai_input` BLOCKED); (2) founder spend authorization + Gemini billing confirmation; (3) deploy the
  `commercial-video-generate` edge + wire the n8n video workflow (a deployment step requiring founder authorization).

## §5 — Final demonstration readiness
- **Three premium storefronts:** built via the reusable engine (Minimalist / Conversion / Tech), structural 100 / pending
  founder; photographic parity with the benchmark packs awaits owned photos (then re-render `mode=owned`).
- **Product-in-action videos:** blocked on §4 (seed image + spend approval + edge deploy). **No further geometric
  illustration ads will be produced as substitutes.**
- Controls preserved; FE items reconciled into the 7-Jan-2027 list. Programme remains open pending founder review of the
  actual premium storefronts + playable product-in-action videos.
