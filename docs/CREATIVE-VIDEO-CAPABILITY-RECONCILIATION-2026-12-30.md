# Creative visual-generation reconciliation & product-in-action video path (2026-12-30)

Written after the founder rejected the synthetic-illustration ads and the 94/100 self-assessment. This is the §4
"reconcile visual-generation technology" deliverable + the §3 product-in-action dependency analysis. **No new synthetic
illustration ads were produced.** Honest finding: genuine product-in-action video is achievable with **existing, already-
built** infrastructure, but it needs two founder-owned dependencies — it cannot be done for free or without a rights-
cleared product image.

---

## A. Visual-generation technology that ALREADY EXISTS (media_providers)

| Provider | Type | Enabled | What it does | Cost | State |
|---|---|---|---|---|---|
| `STRATELOQ_VIDEO_COMPOSITION` | VIDEO | ✅ | Self-hosted FFmpeg **composition** (Ken Burns / transitions / text / audio over stills). This is the compositor used so far. | $0 | Works. **Cannot** synthesise a person striking the product. |
| `OPENAI_GPT_IMAGE` (gpt-image-1) | IMAGE | ✅ | `IMAGE_EDIT_FROM_PRODUCT_ASSET` + `TEXT_TO_IMAGE` (AI lifestyle/product imagery) | ~$0.04/image | Enabled, **paid**. Needs a rights-cleared source asset to edit. |
| `GEMINI_VEO_VIDEO` (veo-3.1-fast/lite) | VIDEO | ⛔ disabled | **IMAGE_TO_VIDEO** — seeds the real product frame, generates ~8s of motion | ~$0.10–0.40/s | **READY, PROVEN**: a prior bounded run produced 4 clips / 16s for **$1.60** on the existing own Gemini key, delivered for review, then re-disabled. |
| `GEMINI_OMNI_VIDEO` (gemini-omni-1.1-flash) | VIDEO | ⛔ disabled | IMAGE_TO_VIDEO + native audio, 3–10s, scene-extension to 40s | ~$0.03–0.15/s | Staged; intended PRIMARY; pending cost approval. |
| `ALIBABA_QWEN_WAN_VIDEO` | VIDEO | (enabled) | image-to-video 5–10s | ~$0.03/s | **Gateway not entitled** — blocked without an own DashScope key. |

Pipeline is complete and fail-closed: edge `commercial-video-generate` → `fn_media_dispatch_video_job` →
provider (n8n) → `fn_media_complete_video_real`; cost gate `fn_video_generation_authorization_state`
(current state: `BLOCKED_PENDING_FOUNDER_AUTHORIZATION`, provider disabled). Output is stored privately, always
`IDENTITY_REVIEW_REQUIRED`, never auto-launch-safe, never published.

### Distinctions the founder asked for (§4)
- **Existing product footage:** NONE for the boxing machine. Only 9 supplier marketing images arrived; no genuine
  product video reached the environment (the two MP4s present are our own earlier 11.1s compositor outputs, not founder
  footage). The media pipeline *does* support video assets — the gap is the upload transfer, not the ingestion schema.
- **Conventional composition** (`STRATELOQ_VIDEO_COMPOSITION`): real motion over stills; **cannot** show realistic human
  interaction. This is what produced the rejected ads — correctly rejected for a product-in-action brief.
- **Image-to-video / reference-conditioned product-preserving generation** (`GEMINI_VEO_VIDEO` / `GEMINI_OMNI_VIDEO`):
  the genuine route to realistic motion. **Seed-only**: the real product frame anchors the first frame; later frames are
  model-generated and may drift, so identity is NOT guaranteed → every clip returns `IDENTITY_REVIEW_REQUIRED` (aligns
  with "final acceptance belongs to the founder").
- **AI lifestyle imagery** (`OPENAI_GPT_IMAGE`): available, paid, same seed-rights dependency.
- **Original/authorized audio:** the compositor already produces original synthesised audio (−16 LUFS); Omni can also
  generate native audio.

---

## B. The two genuine dependencies for product-in-action video (both are the founder's to resolve)

1. **A rights-cleared product reference image to seed the generation.**
   Image-to-video must be seeded with the real product frame. The supplied supplier images are `ai_input = BLOCKED`
   (verified via `fn_asset_use_eligibility`). The **EUIP Helpdesk response (EUIP-26680, 2026-12-21)** independently
   confirms this posture: *"Particular attention should be paid to product photographs… A provider's permission cannot,
   by itself, authorise uses of intellectual property rights that the provider does not control."* So the seed must be:
   - **founder-owned product photography** (→ PAL `CUSTOMER_OWNED`, unlocks `ai_input` + storefront + ads, £0), or
   - a founder-recorded own-store/AI-input clearance for a specific supplier image (accepting the IP risk the EUIP flagged).

2. **Founder authorization of a bounded video-generation spend.**
   Fail-closed by design. To dispatch one bounded run I need: (a) confirmation that billing is enabled on the existing
   Google Gemini key, (b) a founder-set max spend, and then I enable the provider and the cost gate opens for exactly
   that run (provider auto-re-disables after, as before).

**Bounded demonstration budget (exact, for authorization):**
- Proposed cap: **USD $5.00** (hard gate). Expected actual: **~$1.60–3.00** for ~16–24s across 3–4 short clips
  (hook / strike-interaction / feature close-up), based on the proven prior run ($1.60 / 16s). Veo 3.1 **fast/lite**
  tiers; 9:16 + 1:1 + 16:9 derived by reframe.
- Zero spend until the founder authorizes; nothing is published; clips return for founder identity review.

> Without (1) there is nothing legitimate to seed; without (2) no paid call can run. Neither can be manufactured here.
> This is the genuine expenditure + rights escalation §4/§8 anticipate.

---

## C. Built WITHOUT expenditure — DONE (independently authorized)

1. **R1 — Reusable, category-aware storefront composition engine** ✅ (`scripts/storefront-engine/`, commit 54cf0c7).
   One data-driven engine composes a premium storefront for ANY product (descriptor + category profile + design system);
   replaces the hardcoded per-product renderers. Full component set (hero, benefit row, featured product w/ variant
   selector + purchase-trust, feature cards, diagram band, campaign band, step sequence, spec table, in-the-box, trust
   row, FAQ, newsletter footer, mobile sticky cart, safe checkout). Proven reusable: boxing + dash cam through the same
   engine. Rights-aware media resolver fills every photographic slot from founder-owned photos (`mode=owned`) the moment
   they arrive. Benchmark-aligned to MIRELLE / VANTAGE ROAD / AEREN / HAVEN FIELD.
2. **R2 — Automated commercial quality-rejection engine** ✅ (`scripts/creative-qa/evaluate.mjs` + `mig_611`, commit 523f3b9).
   The "legitimate evaluator" `fn_creative_quality_review` requires. Deterministic artifact inspection incl. prohibited
   claims, **clipped text + overflow measured in a real browser**, asset-permission labelling, generic copy, placeholder
   repetition, purchasing-component completeness, and **"composition-only is NOT product-in-action"**. DB gate
   `fn_creative_commercial_acceptance` (selftest 5/5): launch-safe ONLY with hard gates passing, score ≥85, and explicit
   founder acceptance. **Proven:** it REJECTS the earlier synthetic ads, and it caught (then we fixed) a real 14px mobile
   overflow in the new storefront.

### Re-score of current outputs through R2
- 3 boxing storefronts (reusable engine): **100 / ACCEPT_PENDING_FOUNDER** (hard gates pass; final acceptance is the founder's).
- Earlier synthetic ads: **REJECT** (`product_in_action` — composition is not product-in-action). This is why they were right to be rejected.
- Storefronts remain imagery-gated: true photographic parity with the benchmark packs needs founder-owned photography.

## D. §2 supplier resolution status
- **UK Ski Mask:** CJ ticket `T202612241211272061` is `SUBMITTED / AWAITING_CJ_REPLY`. Correctly **not** duplicated.
- **Smart Music Boxing Machine:** no CJ identity on file (name-only Kalodata/TikTok observation). CJ live search runs
  through the **founder-only `cj-execute` edge function** (authenticated founder JWT + `fn_cj_execute_gate` + provider
  budget). This backend session has **no founder JWT**, so it cannot invoke the live CJ call — the resolution must be run
  from the founder's authenticated session (I can prepare the exact bounded search params). Per the documented name-only
  limitation (no shared authoritative identifier), an EXACT bind is unlikely regardless; no identity will be forced.

## E. FE reconciliation into the 7-Jan-2027 execution list (§8)
New FE-dependent items (no duplication; see FE-EXECUTION-LIST-2027-01-07.md addendum): (1) owned-photo upload →
PAL `CUSTOMER_OWNED` ingestion UI; (2) Creative/Store quality-gate verdict surfaced in the Studio (ACCEPT/REVISE/REJECT
+ reasons); (3) product-in-action video review/approve (IDENTITY_REVIEW_REQUIRED) UI; (4) reusable-engine storefront
preview surface. Backend for all four is ready or gated only on the dependencies in §B.

## F. Controls
No expenditure incurred. PAL, tenant/country isolation, CJ technical closure, PricesAPI 2,423 credits and founder-only
controls preserved. No publishing, no deployment, no paid generation.
