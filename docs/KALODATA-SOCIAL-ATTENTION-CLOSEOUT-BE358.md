# BE358 — Kalodata social-attention evidence closeout (GPD.07)

**Executed:** 2026-11-30 · **Authority:** founder "complete the existing Kalodata social-attention integration using authorized Product Detail evidence; no duplicated infrastructure, no weakened rights, no unapproved cost." **Reuse-first; free diagnostics only — NO chargeable Kalodata call made; no source-rights change; CJ supplier verification NOT reopened; GS1/Oxylabs/Bright Data NOT started.**

---

## §1 Reuse-first inspection
The Kalodata stack is fully present and was reused, not rebuilt: the Product Detail broker (`fn_kalodata_detail_request`, `fn_kalodata_run_product_detail` with `p_dry_run`), the persist function (`fn_persist_kalodata_product_detail` — stores the **entire** Product Detail response verbatim into `commerce_products.extended->'kalodata_detail'`), the video pathway (`fn_kalodata_run_video_rank/detail`, `fn_persist_kalodata_video_detail`, `kalodata_video_research`), the broker lifecycle (`fn_kalodata_op_reserve/fire/complete_from_edge` + single-use `fn_kalodata_consume_invoke_nonce`), usage recording (`fn_kalodata_record_usage`), the customer reader `fn_gpd07_social_attention_display`, and `fn_gpd07_social_attention_selftest`. `commerce_signals` social rows (COMMUNITY_ATTENTION 11, COMMUNITY_CREATOR_EVIDENCE 1 — TENANT_PRIVATE/aged) preserved. KALODATA rights `analyse_cleared=true, display_derived_cleared=true`.

## §2 Available evidence (material change since BE293)
**Three products now carry genuine Kalodata Product Detail with real creator/video/livestream counts** (all numeric) — previously all-NULL:
- **caa240db** (DE, kid 1729949823689857299, "Shark BlastBoss…"): creator **109** · video **220** · live **124** — fresh (retrieved 2026-11-26).
- **7ec7ad53** (US, kid 1732780116498617149, "Insignia 40″ Fire TV"): creator **424** · video **341** · live **1223** — fresh (2026-11-26).
- **ca4a79b0** (DE, "Hit the Slab"): creator **1** · video **0** · live **6** — aged (2026-10-14).

Markets with counts: **DE×2, US×1**; **GB / IE / IT = none**. 30 other products hold a `kalodata_product_id` but no detail. NULLs are **not** coerced to zero (the reader reports `*_present=false` and the value stays NULL — proven by the selftest's `zero_vs_missing` case). All three are founder-tenant (`7c8ddf9d…`), region-confirmed.

## §3 Data pathway — complete
The pathway is end-to-end complete: the persist stores the full detail (nothing dropped), and `fn_gpd07_social_attention_display` surfaces **creator/video/livestream counts + selected market + observation period (`last7Day`) + provider attribution (Kalodata) + observation timestamp (`acquired_at`)**. The **one** item from §3's list not previously surfaced — **product identity confidence** — is added by **mig_387** as `product_identity_confidence='EXACT_NATIVE_KALODATA_ID'` + `identity_basis` (the match is by the product's own stored native Kalodata id with `product_region`=market; not fabricated). No other change — only this demonstrated-missing field. Social attention is kept strictly distinct from demand (label unchanged).

## §4 Spending controls
Product Detail = 0.1 credit/call. **All diagnostics here were free (DB reads).** The fresh counts already exist (2026-11-26), so **no chargeable call was needed or made**. Kalodata spend is gated by the single-use invoke-nonce + usage recording (no hard budget table like DataForSEO). **Recorded blocker:** social-attention counts for **GB/IE/IT** (and the 30 detail-less products) would each require a chargeable 0.1-credit Product Detail call **plus an approved spending allowance**; none is assumed, so those remain unavailable (recorded honestly, not fabricated).

## §5 Frontend + security (backend contract verified)
`fn_gpd07_social_attention_display` preserves every control:
- **Rights gate** — `RIGHTS_BLOCKED` when KALODATA `display_derived_cleared=false` (selftest-proven).
- **Tenant isolation** — wrong tenant → `NOT_OWNED_OR_NOT_FOUND`.
- **Country/region isolation** — cross-market → `UNAVAILABLE_NO_EVIDENCE (market_mismatch)`; region≠market → `UNAVAILABLE_REGION_MISMATCH`.
- **Source attribution** — `attribution=Kalodata`, `provider=KALODATA`.
- **Honest missing-evidence** — `UNAVAILABLE_*` states; **NULL≠zero** (present flags).
- **No media download / no video playback** — the reader returns **counts only** (no video URLs/media); `kalodata_video_research` is **empty** (no unlicensed video storage/playback); reference images are a separate PAL-governed, reference-only path.
- **Social-attention ≠ demand** — label fixed on every response.

Frontend: the customer FE lives only in Lovable (no credits this session), so the on-screen social-attention display is **not re-sightable here**; the backend contract it consumes is verified above.

## §6 Acceptance + regression + GOLD
**Regression — all green:** `fn_gpd07_social_attention_selftest` 8/8, `fn_kalodata_commerce_adapter_selftest` 17/17, `fn_kalodata_product_detail_selftest` 8/8, `fn_kalodata_video_selftest` 10/10, `fn_kalodata_product_images_selftest` 11/11, `fn_kalodata_caller_lifecycle_selftest` 12/12.

**GPD.07 — STILL OPEN / NOT ACCEPTED (`ACCEPTED=FALSE`).** The social-attention evidence leg is now genuinely populated + displayed (DE+US, fresh) — a real advance from "all NULL" — but GPD.07's original criterion ("search **and** social **demand**") is not fully satisfied: (1) social **attention** is explicitly **not demand** (the directive requires preserving this distinction, and the label enforces it); (2) the **search leg** remains GPD.06/GPD.01-blocked; (3) coverage is DE/US only. No checkbox flipped. GOLD 11/22 unchanged. Evidence recorded in LIVE MASTER — GOLD row 8 (GPD.07).

## Outcome / remaining to accept GPD.07
The Kalodata social-attention integration is **complete and verified** (pathway + genuine fresh evidence for DE+US + all security controls). To accept GPD.07 against its original criteria would require: genuine **demand** evidence (social attention alone does not qualify), the **search leg** unblocked (GPD.06 DataForSEO display clarification / GPD.01), and — for GB/IE/IT — chargeable Product Detail calls under an approved spending allowance. No CJ reopen; no new-provider work. Next BE id: **BE359**.
