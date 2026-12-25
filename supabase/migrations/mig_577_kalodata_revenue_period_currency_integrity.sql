-- mig_577 (APPLIED 2026-12-25 — BE674 Task 1: Kalodata revenue-period + currency integrity).
-- Finding: the £44,745.87 GB footwear signals (d3716c67 subscriber 28a6f4a2; 2e9741ba founder de943fc4) are
-- CORRECT: reporting_window=LAST_7_DAYS with authoritative commerce_products.price_currency=GBP (price 15.03,
-- 2977 units, 44745.87/2977=15.03). No backend function derives monthly revenue from the 7-day figure; both
-- explorers label 7-day + currency; the historical catalogue "monthly" mislabel was already fixed (frontend
-- 67f7f0b). Residual gap: the revenue SIGNAL carried no explicit currency (redundant with the authoritative
-- product price_currency). This migration self-contains the signal currency + adds a regression guard.

update public.commerce_signals s
set value = jsonb_set(s.value, '{currency}', to_jsonb(cp.price_currency), true)
from public.commerce_products cp
where cp.id = s.product_id
  and s.signal_type = 'COMMERCE_PRODUCT_NATIVE'
  and lower(coalesce(s.value->>'source','')) = 'kalodata'
  and (s.value->>'currency') is null
  and cp.price_currency is not null;

create or replace function public.fn_kalodata_revenue_integrity_selftest()
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v jsonb := '[]'::jsonb; v_pass int := 0; v_fail int := 0; v_ok boolean; v_n int; v_bad int;
begin
  select count(*) into v_n
    from public.commerce_signals s join public.commerce_products cp on cp.id=s.product_id
   where (s.value->>'revenue')='44745.87' and (s.value->>'reporting_window')='LAST_7_DAYS'
     and cp.price_currency='GBP' and upper(coalesce(cp.extended->>'market',''))='GB';
  v_ok := (v_n >= 2);
  v := v || jsonb_build_array(jsonb_build_object('check','named_44745_87_is_7day_GBP','pass',v_ok,'matched',v_n));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  select count(*) into v_bad from public.commerce_signals s
   where s.signal_type='COMMERCE_PRODUCT_NATIVE' and lower(coalesce(s.value->>'source',''))='kalodata'
     and (coalesce(s.value->>'reporting_window','') ilike '%month%'
          or coalesce(s.value->>'reporting_window','') ilike '%30%'
          or coalesce(s.value->>'reporting_period','') ilike '%month%');
  v_ok := (v_bad = 0);
  v := v || jsonb_build_array(jsonb_build_object('check','no_kalodata_native_monthly_window','pass',v_ok,'monthly_rows',v_bad));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  select count(*) into v_bad from public.commerce_signals s
   where s.signal_type='COMMERCE_PRODUCT_NATIVE' and lower(coalesce(s.value->>'source',''))='kalodata'
     and (s.value->>'revenue') ~ '^[0-9.]+$' and (s.value->>'sales_units') ~ '^[0-9]+$'
     and (s.value->>'price') ~ '^[0-9.]+$' and (s.value->>'sales_units')::numeric > 0
     and abs( (s.value->>'revenue')::numeric / nullif((s.value->>'sales_units')::numeric,0) - (s.value->>'price')::numeric )
         > greatest(0.02 * (s.value->>'price')::numeric, 0.01);
  v_ok := (v_bad = 0);
  v := v || jsonb_build_array(jsonb_build_object('check','revenue_units_price_internally_consistent','pass',v_ok,'inconsistent_rows',v_bad));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  select count(*) into v_n from public.commerce_signals s
   where (s.value->>'revenue')='44745.87' and (s.value->>'currency')='GBP';
  v_ok := (v_n >= 2);
  v := v || jsonb_build_array(jsonb_build_object('check','named_signals_currency_self_contained_GBP','pass',v_ok,'matched',v_n));
  if v_ok then v_pass:=v_pass+1; else v_fail:=v_fail+1; end if;

  return jsonb_build_object('suite','kalodata_revenue_integrity','pass',v_pass,'fail',v_fail,'checks',v,
    'note','Guards that Kalodata 7-day revenue is never represented as monthly and is internally consistent + currency-stamped from the authoritative product price_currency.');
end; $function$;
