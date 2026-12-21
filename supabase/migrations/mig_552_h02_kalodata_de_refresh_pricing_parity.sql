-- mig_552 — H.02 image closeout: resolve internal config defect (DE Kalodata refresh pricing).
--
-- The authenticated DE image-refresh quote returned PRICING_NOT_CONFIGURED because the DE
-- discovery_credit_price row was active=false (left from the 2026-11-10 bounded test), while the parity
-- markets GB/US/IT/SG hold ACTIVE founder-trial internal metering (1 credit/refresh) since 2026-12-08. DE was
-- missed in that activation — an internal configuration defect, not an external dependency. This reconciles DE
-- to parity (reversible internal metering; NOT a subscription price). Config only; NO provider call, NO spend.
--
-- After this fix the DE quote returns required_credits=1 (pricing resolved). The remaining quote gate,
-- provider_authorized=false / PROVIDER_NOT_AUTHORIZED, is NOT a config defect: fn_discovery_refresh_quote
-- computes it as "EXISTS an active, non-exhausted, non-expired Kalodata budget for the market" — i.e. the
-- expenditure control. Recovering the 19 stale (Nov-10) Kalodata-origin products would require a new bounded
-- budget and is intentionally NOT done (directive: do not spend credits recovering stale products merely to
-- increase coverage). The pathway is now functional for FRESH products (future discovery runs create bounded
-- budgets per run, acquire Product Rank images, and the mig_551 cron auto-caches them).
--
-- Parity note: FR/ES/MY/PH are KALODATA-enabled discovery markets that likewise lack active refresh pricing;
-- left as-is pending founder direction (not unilaterally activated). Applied via MCP execute_sql; reconciled.

UPDATE public.discovery_credit_price
   SET active = true,
       note = 'BE389 founder-trial internal metering (1 credit/refresh; NOT subscription price); reversible | H.02 closeout 2026-12-21: DE reconciled to GB/US/IT/SG parity to resolve PRICING_NOT_CONFIGURED internal config defect'
 WHERE market = 'DE';
