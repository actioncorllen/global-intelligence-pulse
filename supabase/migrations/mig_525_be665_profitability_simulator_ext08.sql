-- BE665 Package C — EXT.08 Product Profitability Simulator (backend)
-- mig_525: hypothetical economics simulator + tenant-isolated scenario persistence.
--
-- REUSE: the simulator does NOT contain its own economics math. It loads the VERIFIED
-- baseline via fn_profit_scenarios (which uses the canonical engine) and runs the SAME
-- shared core fn_profit_scenario_model on user-adjusted inputs. Hypothetical results are
-- returned ALONGSIDE verified, clearly separated; nothing is written to verified product
-- evidence; no automatic product promotion. Country currency/tax assumptions supported.
-- Tenant-isolated scenario storage via RLS. $0 provider / $0 Lovable. No canonical change.

-- =====================================================================================
-- Tenant-isolated scenario storage
-- =====================================================================================
CREATE TABLE IF NOT EXISTS public.product_scenario_simulation (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL,
  product_id uuid NOT NULL,
  country_code text NOT NULL,
  label text,
  inputs jsonb NOT NULL DEFAULT '{}'::jsonb,
  result_snapshot jsonb,
  created_by uuid,  -- set explicitly by fn_save_profit_scenario (= auth.uid()); no DDL-time default
  created_at timestamptz NOT NULL DEFAULT now()
);
COMMENT ON TABLE public.product_scenario_simulation IS
  'BE665 EXT.08: tenant-isolated saved hypothetical profitability scenarios. Stores INPUT ASSUMPTIONS + a result snapshot only; never alters verified product evidence. RLS: own-tenant only.';
CREATE INDEX IF NOT EXISTS idx_prod_scenario_sim_tenant_product
  ON public.product_scenario_simulation(tenant_id, product_id, country_code);

ALTER TABLE public.product_scenario_simulation ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS product_scenario_simulation_select_own ON public.product_scenario_simulation;
CREATE POLICY product_scenario_simulation_select_own ON public.product_scenario_simulation
  FOR SELECT TO authenticated USING (tenant_id = auth.uid());
DROP POLICY IF EXISTS product_scenario_simulation_insert_own ON public.product_scenario_simulation;
CREATE POLICY product_scenario_simulation_insert_own ON public.product_scenario_simulation
  FOR INSERT TO authenticated WITH CHECK (tenant_id = auth.uid());
DROP POLICY IF EXISTS product_scenario_simulation_update_own ON public.product_scenario_simulation;
CREATE POLICY product_scenario_simulation_update_own ON public.product_scenario_simulation
  FOR UPDATE TO authenticated USING (tenant_id = auth.uid()) WITH CHECK (tenant_id = auth.uid());
DROP POLICY IF EXISTS product_scenario_simulation_delete_own ON public.product_scenario_simulation;
CREATE POLICY product_scenario_simulation_delete_own ON public.product_scenario_simulation
  FOR DELETE TO authenticated USING (tenant_id = auth.uid());
DROP POLICY IF EXISTS product_scenario_simulation_service_all ON public.product_scenario_simulation;
CREATE POLICY product_scenario_simulation_service_all ON public.product_scenario_simulation
  FOR ALL TO service_role USING (true) WITH CHECK (true);

-- =====================================================================================
-- EXT.08 simulator (compute-only; writes NOTHING to verified evidence)
-- =====================================================================================
CREATE OR REPLACE FUNCTION public.fn_profitability_simulator(
  p_tenant uuid, p_product uuid, p_market text, p_overrides jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_gid uuid := public.fn_global_intelligence_uid();
  v_owner uuid; v_vis text; v_obs_price numeric; v_price_ccy text;
  v_ccy text; v_scen jsonb; v_vmodel jsonb; v_vvalid boolean;
  v_ov jsonb := coalesce(p_overrides,'{}'::jsonb);
  v_base jsonb; v_hyp_in jsonb; v_hyp jsonb;
  v_landed_base numeric; v_price_base numeric; v_cac_base numeric;
  v_landed_h numeric; v_price_h numeric;
  v_prov jsonb := '{}'::jsonb;
  v_applied text[] := ARRAY[]::text[];
BEGIN
  IF p_tenant IS NULL OR v_mkt='' THEN
    RETURN jsonb_build_object('status','tenant_and_market_required','contract','pulse_profit_simulator_v1'); END IF;

  -- Ownership / isolation: the tenant's own product, or the GLOBAL_SAFE baseline. Fail closed otherwise.
  SELECT user_id, visibility, observed_price, price_currency
    INTO v_owner, v_vis, v_obs_price, v_price_ccy
    FROM public.commerce_products WHERE id = p_product;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('status','PRODUCT_NOT_FOUND','contract','pulse_profit_simulator_v1'); END IF;
  IF NOT ((v_owner = p_tenant) OR (v_owner = v_gid AND v_vis = 'GLOBAL_SAFE')) THEN
    RETURN jsonb_build_object('status','PRODUCT_NOT_FOUND_OR_NOT_OWNED','contract','pulse_profit_simulator_v1'); END IF;

  v_ccy := upper(coalesce(nullif(btrim(v_ov->>'display_currency'),''), public.fn_currency_for_country(v_mkt), v_price_ccy, 'USD'));

  -- Verified baseline (uses canonical engine via the LEAN.05 wrapper). May be insufficient.
  v_scen := public.fn_profit_scenarios(p_tenant, p_product, v_mkt);
  v_vmodel := v_scen->'scenario_model';
  v_vvalid := coalesce((v_vmodel->>'valid')::boolean, false);
  v_price_base := CASE WHEN v_vvalid THEN nullif(v_vmodel->>'price','')::numeric ELSE v_obs_price END;
  v_landed_base := CASE WHEN v_vvalid THEN nullif(v_vmodel->>'cogs_landed','')::numeric ELSE NULL END;
  v_cac_base := coalesce(nullif(v_vmodel#>>'{scenarios,base,cac}','')::numeric, 10);

  -- Build hypothetical inputs: verified value unless the user overrode it (USER_ENTERED).
  -- Price
  IF v_ov ? 'price' THEN v_price_h := nullif(btrim(v_ov->>'price'),'')::numeric; v_applied := array_append(v_applied,'price');
                         v_prov := v_prov || jsonb_build_object('price','USER_ENTERED');
  ELSE v_price_h := v_price_base; v_prov := v_prov || jsonb_build_object('price', CASE WHEN v_vvalid THEN 'VERIFIED' ELSE 'OBSERVED_BASELINE' END); END IF;
  -- Landed (explicit landed override, else supplier_cost[+shipping], else verified)
  IF v_ov ? 'landed' THEN v_landed_h := nullif(btrim(v_ov->>'landed'),'')::numeric; v_applied := array_append(v_applied,'landed');
                          v_prov := v_prov || jsonb_build_object('landed','USER_ENTERED');
  ELSIF v_ov ? 'supplier_cost' THEN
     v_landed_h := coalesce(nullif(btrim(v_ov->>'supplier_cost'),'')::numeric,0) + coalesce(nullif(btrim(v_ov->>'shipping'),'')::numeric,0);
     v_applied := array_append(v_applied,'supplier_cost');
     v_prov := v_prov || jsonb_build_object('landed','USER_ENTERED');
  ELSE v_landed_h := v_landed_base; v_prov := v_prov || jsonb_build_object('landed', CASE WHEN v_vvalid THEN 'VERIFIED' ELSE 'MISSING' END); END IF;

  v_hyp_in := jsonb_build_object(
    'display_currency', v_ccy, 'price', v_price_h, 'landed', v_landed_h, 'landed_excludes_freight', false,
    'payment_fee_pct', coalesce(nullif(v_ov->>'payment_fee_pct','')::numeric, 0.015),
    'payment_fee_fixed', coalesce(nullif(v_ov->>'payment_fee_fixed','')::numeric, 0.25),
    'platform_fee_pct', coalesce(nullif(v_ov->>'platform_fee_pct','')::numeric, 0.00),
    'import_duty_pct', coalesce(nullif(v_ov->>'import_duty_pct','')::numeric, 0.00),
    'import_vat_nonrecoverable', coalesce(nullif(v_ov->>'import_vat_nonrecoverable','')::numeric, 0.00),
    'vat_sales_tax_pct', nullif(v_ov->>'vat_sales_tax_pct','')::numeric,
    'returns_pct', coalesce(nullif(v_ov->>'returns_pct','')::numeric, 0.05),
    'packaging', nullif(v_ov->>'packaging','')::numeric,
    'other', coalesce(nullif(v_ov->>'other','')::numeric, 0.00),
    'cac_base', coalesce(nullif(v_ov->>'cac_base','')::numeric, v_cac_base),
    'overhead', nullif(v_ov->>'overhead','')::numeric,
    'target_margin', coalesce(nullif(v_ov->>'target_margin','')::numeric, 0.20),
    'strong_margin', coalesce(nullif(v_ov->>'strong_margin','')::numeric, 0.30),
    'provenance', v_prov);

  -- record which named cost keys the user supplied
  SELECT v_applied || coalesce(array_agg(k),ARRAY[]::text[]) INTO v_applied
    FROM (SELECT jsonb_object_keys(v_ov) k) q
    WHERE k IN ('payment_fee_pct','payment_fee_fixed','platform_fee_pct','import_duty_pct',
                'import_vat_nonrecoverable','vat_sales_tax_pct','returns_pct','packaging','other',
                'cac_base','overhead','target_margin','strong_margin','shipping');

  v_hyp := public.fn_profit_scenario_model(v_hyp_in);

  RETURN jsonb_build_object(
    'status','ok','contract','pulse_profit_simulator_v1',
    'tenant_scoped', true, 'product_id', p_product, 'market', v_mkt, 'display_currency', v_ccy,
    'writes_verified_evidence', false, 'auto_promotion', false, 'is_net_profit', false,
    'verified', jsonb_build_object(
       'profitability_state', v_scen->>'profitability_state',
       'stage5_classification', v_scen->>'stage5_classification',
       'figures', v_scen->'verified',
       'scenario_model', v_vmodel),
    'hypothetical', v_hyp,
    'overrides_applied', to_jsonb(v_applied),
    'deltas', CASE WHEN v_vvalid AND coalesce((v_hyp->>'valid')::boolean,false) THEN jsonb_build_object(
       'contribution_profit', round((v_hyp->>'contribution_profit')::numeric - (v_vmodel->>'contribution_profit')::numeric, 2),
       'estimated_net_profit', round((v_hyp->>'estimated_net_profit')::numeric - (v_vmodel->>'estimated_net_profit')::numeric, 2),
       'estimated_net_operating_profit', round((v_hyp->>'estimated_net_operating_profit')::numeric - (v_vmodel->>'estimated_net_operating_profit')::numeric, 2))
     ELSE jsonb_build_object('note','delta unavailable — verified baseline economics insufficient; hypothetical shown on its own') END,
    'separation', jsonb_build_object(
       'verified_is_authoritative', true,
       'hypothetical_is_planning_only', true,
       'hypothetical_never_satisfies_commercial_acceptance', true,
       'hypothetical_never_promotes_product', true),
    'disclaimer','Simulator output is a hypothetical planning model only. It does not change verified product evidence, does not promote any product, and never satisfies verified supplier or commercial-profitability acceptance. Inputs you change are tagged USER_ENTERED; verified figures remain the authoritative record.',
    'note','EXT.08 simulator reuses the same economics core (fn_profit_scenario_model) as LEAN.05/06; adjustable price/cost/fee/CAC/overhead/tax assumptions; country currency assumption; tenant-isolated.');
END; $function$;

COMMENT ON FUNCTION public.fn_profitability_simulator(uuid,uuid,text,jsonb) IS
  'BE665 EXT.08 Product Profitability Simulator: hypothetical economics for a product+country via user overrides, reusing fn_profit_scenario_model. Returns verified vs hypothetical + deltas, tenant-isolated, writes no verified evidence, performs no promotion.';

-- =====================================================================================
-- Save / list tenant-isolated scenarios (DEFINER; enforce auth.uid() + ownership)
-- =====================================================================================
CREATE OR REPLACE FUNCTION public.fn_save_profit_scenario(
  p_product uuid, p_market text, p_label text, p_overrides jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 VOLATILE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid(); v_mkt text := upper(btrim(coalesce(p_market,'')));
  v_sim jsonb; v_id uuid;
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthorized'); END IF;
  v_sim := public.fn_profitability_simulator(v_uid, p_product, v_mkt, p_overrides);
  IF (v_sim->>'status') <> 'ok' THEN RETURN v_sim; END IF;
  INSERT INTO public.product_scenario_simulation(tenant_id, product_id, country_code, label, inputs, result_snapshot, created_by)
  VALUES (v_uid, p_product, v_mkt, nullif(btrim(coalesce(p_label,'')),''), coalesce(p_overrides,'{}'::jsonb), v_sim, v_uid)
  RETURNING id INTO v_id;
  RETURN jsonb_build_object('status','saved','id',v_id,'result',v_sim);
END; $function$;

CREATE OR REPLACE FUNCTION public.fn_list_profit_scenarios(p_product uuid DEFAULT NULL, p_market text DEFAULT NULL)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE v_uid uuid := auth.uid(); v_mkt text := upper(btrim(coalesce(p_market,'')));
BEGIN
  IF v_uid IS NULL THEN RETURN jsonb_build_object('status','unauthorized'); END IF;
  RETURN jsonb_build_object('status','ok','scenarios', coalesce((
    SELECT jsonb_agg(jsonb_build_object(
      'id', id, 'product_id', product_id, 'country_code', country_code,
      'label', label, 'inputs', inputs, 'created_at', created_at) ORDER BY created_at DESC)
    FROM public.product_scenario_simulation
    WHERE tenant_id = v_uid
      AND (p_product IS NULL OR product_id = p_product)
      AND (v_mkt = '' OR country_code = v_mkt)), '[]'::jsonb));
END; $function$;

COMMENT ON FUNCTION public.fn_save_profit_scenario(uuid,text,text,jsonb) IS
  'BE665 EXT.08: save a tenant-isolated hypothetical scenario (tenant_id = auth.uid()); runs the simulator and stores inputs + snapshot. Writes no verified evidence.';
COMMENT ON FUNCTION public.fn_list_profit_scenarios(uuid,text) IS
  'BE665 EXT.08: list the caller''s own saved scenarios (tenant-isolated).';
