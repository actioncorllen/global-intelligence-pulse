-- mig_535_be668_profit_screen_reader_access_control.sql
-- BE668 Package F §2 — targeted access-control reconciliation of the PUBLIC-open LEAN
-- profitability / screening readers.
--
-- Finding: three SECURITY DEFINER readers take an explicit p_tenant, do NOT self-check auth.uid(),
-- and (via Supabase default privileges) were executable by PUBLIC / anon / authenticated. Because
-- SECURITY DEFINER bypasses RLS, an anon or any-authenticated caller could pass another tenant's
-- uuid and read that tenant's screening / profitability output — a cross-tenant exposure.
--   * fn_profit_scenarios(uuid,uuid,text,jsonb,jsonb,jsonb,jsonb,boolean,timestamptz)   [LEAN.05/06]
--   * fn_profitability_simulator(uuid,uuid,text,jsonb)                                   [EXT.08]
--   * fn_progressive_product_screen(uuid,uuid,text)                                      [LEAN.01]
--
-- Fix: lock these to service_role only (owner postgres retains EXECUTE), matching the already-tight
-- BE666 readers and fn_saved_product_evidence_snapshot. Legitimate application access is PRESERVED
-- through the authorized, auth.uid()-scoped SECURITY DEFINER wrappers (fn_own_market_comparison,
-- fn_own_product_country_explorer, fn_own_country_evaluation_state, fn_ecommerce_product_intelligence,
-- get_own_* ...) which run as owner and therefore still call these readers. Verified: no SECURITY
-- INVOKER (secdef=false) function calls these three, so no owner-privileged path is broken.
--
-- NOT changed: fn_product_profitability_assessment and fn_candidate_research_priority are SECURITY
-- INVOKER (secdef=false) — they run with the caller's privileges and are therefore constrained by
-- RLS on the underlying tables; they cannot leak across tenants and need no grant change.
-- No canonical scoring / gate / behaviour change: grants only.

REVOKE EXECUTE ON FUNCTION public.fn_profit_scenarios(uuid,uuid,text,jsonb,jsonb,jsonb,jsonb,boolean,timestamptz) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.fn_profitability_simulator(uuid,uuid,text,jsonb) FROM PUBLIC, anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.fn_progressive_product_screen(uuid,uuid,text) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.fn_profit_scenarios(uuid,uuid,text,jsonb,jsonb,jsonb,jsonb,boolean,timestamptz) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_profitability_simulator(uuid,uuid,text,jsonb) TO service_role;
GRANT EXECUTE ON FUNCTION public.fn_progressive_product_screen(uuid,uuid,text) TO service_role;
