# BE674 §C — Frontend patch spec: wire the Workspace Recommendations UI to the 13-gate premium reader

**Status:** ✅ DEPLOYED (2026-12-23) via GitHub sync — repo `actioncorllen/https-www-globalintelligenceactions-com`, commit `5c668da` on `main`; Lovable synced (`latest_commit_sha=5c668da`, status ready, no build error). Verified: tsc 0 errors · vitest 1299/1299 · vite build ✓. **0 Lovable credits spent.** See BE674 findings §14.
**Backend ready:** `get_own_premium_recommendations(p_limit int)` is live, `authenticated`-granted, returns
`{status, premium[], premium_count, premium_blocked[], premium_blocked_count, candidate_rows_scanned, premium_market_set}`.
Each `premium[]` item: `{product_id, market, product, score, premium_qualification:{premium_qualified, passed_count, requirements{cq01..cq13}, blockers[], evidence{...}}}`.

**Lovable project:** `12db6c84-161b-4c23-aac4-e19e8cd24ab1`. **Design:** reuse existing cards/section components; add ONE section + ONE fetch. No redesign.

## Exact changes

### 1. `src/lib/business-discovery/opportunity-recommendations-api.ts` (add, do not change existing)
Add a sibling fetch + decoder next to `fetchOwnRecommendations` (which calls `supabase.rpc("get_own_opportunity_recommendations",{p_limit:20})`):

```ts
export interface PremiumRecommendation {
  productId: string | null; market: string | null; product: string | null;
  score: RecScalar | null; passedCount: number | null; premiumQualified: boolean;
  requirements: Record<string, boolean>; blockers: string[];
  earlyOpportunityState: string | null; commercialLifecycleState: string | null;
}
export type PremiumOutcome =
  | { status: "ok"; premium: PremiumRecommendation[]; premiumCount: number | null;
      premiumBlocked: { product: string|null; market: string|null; passed: number|null; blockers: string[] }[];
      premiumBlockedCount: number | null; candidateRowsScanned: number | null }
  | { status: "unauthenticated" } | { status: "temporary_failure" };

export async function fetchOwnPremiumRecommendations(): Promise<PremiumOutcome> {
  try {
    const { data, error } = (await supabase.rpc(
      "get_own_premium_recommendations" as never, { p_limit: 10 } as never,
    )) as unknown as { data: unknown; error: unknown };
    if (error) return { status: "temporary_failure" };
    return decodePremium(data); // fail-closed decoder mirroring decodeRecommendations (only documented keys; no 0/placeholder fill)
  } catch { return { status: "temporary_failure" }; }
}
```
`decodePremium` follows the same fail-closed rules already in this file (isObj/str/num guards; `premiumQualified` only on explicit `true`; `requirements` read each `cq01..cq13` as explicit boolean; `blockers`/`premiumBlocked` via the existing `strings()`/guards).

### 2. `src/components/business-discovery/opportunity-recommendations-view.tsx` (add one section)
- Add a top section **"Premium — commercially qualified (13/13)"** fed by `fetchOwnPremiumRecommendations()`, rendered with the existing recommendation card component.
- Honest empty state when `premiumCount === 0`: _"No products currently meet all 13 commercial qualification requirements. {candidateRowsScanned} candidates evaluated across US/GB/DE/AU/SG."_ Optionally list the top `premiumBlocked[]` with humanised `blockers` (reuse `humanizeReasonCode`).
- **Distinguish the legacy badge:** the existing `tier: "PREMIUM"|"GOLD"|"PLATINUM"` is an EVIDENCE-QUALITY badge. Relabel its UI heading to **"Evidence tier"** (or "Research quality") so it is visually and textually separate from the new commercial-premium section. Do not remove it; it stays on the existing ready-to-test/watchlist cards.

### 3. Guardrails (no bypass)
- The premium section’s source of truth is ONLY `get_own_premium_recommendations`. The legacy readers/badges never populate the premium section.
- Display-only; nothing here feeds commerce, creative, storefront, ads, publishing or Product Asset Lock (same invariant as the existing file header).

## Credit estimate
Single focused Lovable change (one API function + decoder + one view section + badge relabel + empty state), delivered as ONE `send_message` with this spec, plus one verification iteration: **~3–5 Lovable credits** (of 13 remaining). Bundled — not fragmented. **Requires founder authorization to spend; not executed here.**

## Acceptance after deployment
- Premium section renders `premium[]` (currently empty → honest empty state), with `premium_blocked[]` reasons.
- Legacy "Evidence tier" badge visibly distinct from "Commercially qualified (13/13)".
- No console/network calls to the premium reader with a client-supplied tenant (tenant is server-derived from `auth.uid()`).
