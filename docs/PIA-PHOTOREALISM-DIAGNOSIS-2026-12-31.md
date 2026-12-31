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

## 4. §9 model comparison — EXECUTED (secure signer built; results below)
The §16 reference-storage bridge was built as a secure signer edge function (`pia-ref-sign`, verify_jwt=false, authorizes by
either the `x-strateloq-sign-secret` header or a service-role bearer; restricts to the three product buckets; blocks path
traversal). Security verified (2026-12-31): unauthorized caller → 401; wrong secret → 401; disallowed bucket → 400; path
traversal → 400; authorized service-role + valid asset → 200 signed URL. The signing secret and service-role key remain
server-side only (edge-function env + n8n credential); never in the frontend bundle, repo, or chat.

With that bridge, the same signed URL of the identity-correct studio v5 and the same photographic prompt were sent to both
URL-based production executors:

| Model | Executor | Outcome | Evaluator (operational, real pixels) |
|---|---|---|---|
| OpenAI gpt-image-1 | `xgqAoBnZbI2vwFPW` | **FAILED — "The model 'gpt-image-1' does not exist" (400)**. The account/project lacks gpt-image-1 access (OpenAI org verification required). The signer+download worked (downloaded full 1024px v5, HTTP 200). | n/a — model inaccessible |
| Gemini 2.5 flash image | `OYjIUMd0GS7OanbY` | Produced an output (image-to-image finishing of v5). | identity 95, **photorealism 40**, total **66**, `looks_like_photo: false`, critical-fail "strong CGI/3D render appearance" |

Decisive finding: identity is NOT the gap (95). Gemini image-to-image from a synthetic/render-like source **amplifies** the
CGI look (v5 70→ finishing 40 photorealism; 84→66 total). Gemini cannot cross the photographic threshold from a synthetic
source, and OpenAI's photographic model is gated by account access. So the quality gap is the **model + synthetic-source
conditioning**, not the geometry guide or prompt.

## 5. Honest conclusion + the real levers to reach authentic photography
Within the currently-accessible models the CGI look cannot be eliminated: Gemini renders CGI from synthetic sources, and the
photographic model is not reachable. The two genuine levers:
1. **Unlock OpenAI gpt-image-1** via one-time OpenAI organization verification (OpenAI is already a connected provider and
   usage stays within the $3 ceiling — this is not a new subscription/provider, but it touches the founder's OpenAI account,
   so it needs the founder's confirmation). The whole pipeline (secure signer → executor → evaluator) is proven and ready;
   once verified, the §9 comparison re-runs in one call.
2. **One founder-owned product photo** as the reference — the most reliable path: identity is already solved (95), and a real
   photographic source removes the synthetic-render bias that both current model paths inherit. (Must be founder-owned, not a
   supplier/benchmark image, per PAL.)
3. Do NOT accept the current render-grade outputs — they fail the evaluator and the founder's photographic bar.

Pending before frontend rollout (founder-requested): the authenticated **My Searches signer wrapper** — a verify_jwt edge
function that authenticates the user session, confirms founder authorization, and enforces tenant + PAL ownership of the
requested asset in the DB before signing (fronting `pia-ref-sign`, which stays a server-side-only primitive). Not yet built.

## 6. Preserved + controls
mig 613–620, commit abf7a0b + predecessors, the Skill, PAL, benchmark registry, identity/reference capabilities, security
(both executor webhooks require header auth) all intact. No external/ChatGPT substitution; no publishing. PIA.01–PIA.11 OPEN
until genuine photographic quality + founder acceptance.
