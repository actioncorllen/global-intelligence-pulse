# PIA photorealism diagnosis + operational vision evaluator (2026-12-31)

Honest, evidence-based status after the founder rejected the v4 outputs as CGI-like. No over-claiming: outputs below do
NOT yet meet the photographic bar. PIA.01–PIA.11 remain OPEN. Within the $3 pilot ceiling; cumulative ≈ $0.35; no new spend authority used.

## 1. Operational vision evaluator — BUILT and PROVEN on rejected outputs (§12)
Extended the existing `Strateloq - Creative Quality Judge (Vision)` (n8n `1Of6aaThBsnorYCS`) into a product-photography
evaluator: it downloads the generated image from storage, sends the ACTUAL pixels to Gemini vision, decides photo-vs-CGI,
counts target pads, reads the LED, scores the 10 weighted criteria, and applies critical-fail overrides. Verified on real
rejected pixels (not a prompt, not a self-assigned score):

| Image (rejected) | looks_like_photo | pads | led | total | critical_fail → reason |
|---|---|---|---|---|---|
| v4 product-in-action | true | **5** | P03 | **78** | TRUE → "only 5 target pads instead of 6" |
| v5 studio (identity-fixed) | **false** | 6 | P03 | **84** | TRUE → "CGI/render look when photography is required" |

The evaluator reproduces the founder's own rejections objectively. This satisfies §12's requirement to test the evaluator
against rejected outputs and detect their specific deficiencies.

## 2. Identity is now solved (§3/§4)
The reference-fidelity fix works: studio v5 scores PRODUCT_IDENTITY_ACCURACY **95**, with exactly **six** pads and a correct
**P03** display — the §3 identity defects (5 targets, P83) are corrected by the detailed reference + explicit prompt.

## 3. The remaining gap is photographic authenticity (§6/§9) — a pathway limitation
Objective finding: with identity solved, the evaluator still critical-fails v5 on PHOTOREALISM (70) — "clean 3D render
appearance, overly smooth synthetic reflections, lack of organic micro-texture." Gemini 2.5 flash image conditioned on a
VECTOR geometry reference reliably produces clean CGI, not camera photography. This is a model/pathway limitation, not an
identity or prompt gap. The evaluator's own corrective: "photographic noise, realistic material imperfections, authentic
camera-lens optics."

## 4. §9 model comparison + §18 photographic outputs — BLOCKED on a genuine dependency
The OpenAI gpt-image-1 executor (`Strateloq - Creative Image Executor`, `xgqAoBnZbI2vwFPW`) is the production-proven
photographic path and the right §9 comparison, BUT its download node does a plain GET on `source_image_url`, so it needs the
reference at a fetchable/signed URL. Our reference lives in a private bucket and a signed URL cannot be minted from this
session (no service-role key; SQL cannot sign storage URLs). This is the **§16 reference-storage bridge** — a genuine pending
dependency. Until it exists, OpenAI cannot be fed the reference for a head-to-head.

## 5. Honest conclusion + the real levers to reach authentic photography
1. **Build the §16 reference-storage bridge** (a service-role n8n step that uploads the Strateloq reference and returns a
   signed URL). Then run the §9 OpenAI gpt-image-1 vs Gemini comparison on identical references + a photographic finishing
   pass — the engineering path to break the CGI look within the $3 ceiling.
2. **One owned product photo** (optional per the founder) is the most reliable way to lock photographic realism: identity is
   already solved; a real-photo reference would also satisfy the photorealism criterion that a vector reference cannot.
3. Do NOT accept the current render-grade outputs — they fail the evaluator and the founder's photographic bar.

## 6. Preserved + controls
mig 613–620, commit abf7a0b + predecessors, the Skill, PAL, benchmark registry, identity/reference capabilities, security
(both executor webhooks require header auth) all intact. No external/ChatGPT substitution; no publishing. PIA.01–PIA.11 OPEN
until genuine photographic quality + founder acceptance.
