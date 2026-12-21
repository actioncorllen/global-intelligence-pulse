-- mig_553 — H.02 closeout: Kalodata refresh-pricing parity for FR/ES/MY/PH (internal config omission).
--
-- FR/ES/MY/PH are KALODATA-enabled discovery markets (enabled+supported, product_rank) but had NO
-- discovery_credit_price row at all, so their refresh quote returns PRICING_NOT_CONFIGURED — the same defect
-- class resolved for DE in mig_552. Reconcile to the approved founder-trial policy (1 credit/refresh;
-- reversible internal metering; NOT a subscription price), matching GB/US/IT/SG/DE. After this, all 9
-- KALODATA-enabled markets have active parity pricing.
--
-- Config only: NO provider call, NO new budget, NO expansion of expenditure authorization. Actual refresh
-- still requires an active, non-exhausted Kalodata budget (fn_discovery_refresh_quote.provider_authorized),
-- so this does not itself enable or increase any spend. Applied via MCP execute_sql; reconciled.

INSERT INTO public.discovery_credit_price (market, credits_per_refresh, active, note)
SELECT m, 1, true,
  'BE389 founder-trial internal metering (1 credit/refresh; NOT subscription price); reversible | H.02 closeout 2026-12-21 mig_553: '||m||' reconciled to GB/US/IT/SG/DE parity (internal config omission)'
FROM (VALUES ('FR'),('ES'),('MY'),('PH')) AS v(m)
WHERE NOT EXISTS (SELECT 1 FROM public.discovery_credit_price p WHERE p.market=v.m);
