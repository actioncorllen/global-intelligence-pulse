-- mig_473c (Assignment M4): correct a demonstrated classification defect — ordinary household
-- plastic consumables (garbage/trash bags, bin liners) defaulted to UNKNOWN because the benign
-- recogniser lacked bag/liner terms. Add a narrow benign-household-consumable recogniser BEFORE
-- the fail-closed default. Evidence: no electrical/battery/children's/chemical/ingestible risk;
-- same ordinary-commodity class as the existing benign 'cleaning'/'home' terms. Fail-closed is NOT
-- weakened: only these specific clearly-benign commodity terms are recognised; everything else still
-- fails closed. All other resolver behaviour (manual > EN pre-gate > DE layer > fail-closed) unchanged.
create or replace function public.fn_product_compliance_resolve(p_product_id uuid)
returns jsonb language plpgsql stable security definer set search_path to '' as $func$
declare
  p record; v_text text; v_pre jsonb; v_manual jsonb;
  v_de_elev text[] := array['elektrisch','elektrische','kühlschrank','kuhlschrank','netzbetrieben','netzteil','netzstrom','strombetrieben',
    'ladegerät','ladegeraet','akku','batterie','lithium','wiederaufladbar','aufladbar','powerbank','heizung','beheizt','heizelement',
    'druckluft','kompressor','spielzeug','kinder','baby','kleinkind','chemikalie','lebensmittel','lebensmittelecht','nahrungsmittel'];
  v_benign_consumable text[] := array['garbage bag','trash bag','bin liner','bin bag','rubbish bag','drawstring bag','drawstring garbage','trash can liner','refuse sack'];
  t text; v_hit text; v_has_de boolean := false; v_has_umlaut boolean; v_benign boolean := false;
begin
  select title, category, coalesce(extended->>'product_type','') as pt, extended as ext
    into p from public.commerce_products where id=p_product_id;
  if not found then
    return jsonb_build_object('risk_class','UNKNOWN','research_allowed',false,'store_allowed',false,'advertising_allowed',false,
      'required_conformity_evidence',jsonb_build_array('product_identity'),'restriction_label','product not found','confidence','LOW',
      'language','unknown','source','fail_closed','scope','RESEARCH_COMPLIANCE_RESTRICTION','not','legal_opinion|certification|declaration_of_compliance');
  end if;
  v_text := ' '||lower(coalesce(p.title,'')||' '||coalesce(p.category,'')||' '||coalesce(p.pt,''))||' ';
  v_has_umlaut := v_text ~ '[äöüß]';
  v_manual := p.ext->'compliance_manual';
  -- 1) manual override wins
  if v_manual is not null and (v_manual ? 'risk_class') then
    return jsonb_build_object(
      'risk_class', upper(v_manual->>'risk_class'),
      'research_allowed', coalesce((v_manual->>'research_allowed')::boolean, upper(coalesce(v_manual->>'risk_class','')) <> 'RESTRICTED_OR_UNSUITABLE'),
      'store_allowed', coalesce((v_manual->>'store_allowed')::boolean, false),
      'advertising_allowed', coalesce((v_manual->>'advertising_allowed')::boolean, false),
      'required_conformity_evidence', coalesce(v_manual->'required_conformity_evidence', jsonb_build_array()),
      'restriction_label', coalesce(v_manual->>'restriction_label','manual compliance classification'),
      'confidence','HIGH','language', coalesce(v_manual->>'language', case when v_has_umlaut then 'de' else 'en' end),
      'source','manual','scope','RESEARCH_COMPLIANCE_RESTRICTION','not','legal_opinion|certification|declaration_of_compliance');
  end if;
  -- 2) English deterministic pre-gate (reused)
  v_pre := public.fn_compliance_pregate(jsonb_build_object('title',p.title,'category',p.category,'product_type',p.pt));
  -- 3) German keyword layer (over-match = fail-safe)
  foreach t in array v_de_elev loop if position(t in v_text) > 0 then v_has_de := true; v_hit := t; exit; end if; end loop;
  if v_has_de then
    return jsonb_build_object('risk_class','ELEVATED_EVIDENCE_REQUIRED','research_allowed',true,'store_allowed',false,'advertising_allowed',false,
      'required_conformity_evidence', jsonb_build_array('applicable_conformity_or_certification_evidence','product_safety_evidence','intended_use_and_configuration'),
      'restriction_label','Elevated risk (de signal: '||v_hit||') — applicable conformity/safety evidence required before any sale or advertising',
      'confidence','MEDIUM','language','de','source','pregate_de','scope','RESEARCH_COMPLIANCE_RESTRICTION','not','legal_opinion|certification|declaration_of_compliance');
  end if;
  -- 4) map recognised English pre-gate result
  if (v_pre->>'risk_class') in ('RESTRICTED_OR_UNSUITABLE','ELEVATED_EVIDENCE_REQUIRED','LOW_REGULATORY_RISK') then
    return jsonb_build_object('risk_class', v_pre->>'risk_class',
      'research_allowed', (v_pre->>'research_allowed')::boolean,
      'store_allowed', (v_pre->>'store_allowed')::boolean,
      'advertising_allowed', (v_pre->>'advertising_allowed')::boolean,
      'required_conformity_evidence', coalesce(v_pre->'required_evidence', jsonb_build_array()),
      'restriction_label', case v_pre->>'risk_class'
        when 'LOW_REGULATORY_RISK' then 'Low regulatory risk (ordinary commodity; selling still requires the separate commercial gates)'
        when 'RESTRICTED_OR_UNSUITABLE' then 'Restricted/unsuitable category — excluded from store/advertising'
        else 'Elevated risk — applicable conformity/certification evidence required before any sale or advertising' end,
      'confidence', v_pre->>'confidence','language','en','source','pregate_en','scope','RESEARCH_COMPLIANCE_RESTRICTION','not','legal_opinion|certification|declaration_of_compliance');
  end if;
  -- 4.5) benign household-consumable recogniser (M4 defect fix; EN; narrow, evidence-supported; does NOT weaken fail-closed)
  foreach t in array v_benign_consumable loop if position(t in v_text) > 0 then v_benign := true; v_hit := t; exit; end if; end loop;
  if v_benign then
    return jsonb_build_object('risk_class','LOW_REGULATORY_RISK','research_allowed',true,'store_allowed',true,'advertising_allowed',true,
      'required_conformity_evidence', jsonb_build_array(),
      'restriction_label','Low regulatory risk (ordinary household plastic consumable: '||v_hit||'; selling still requires the separate commercial gates)',
      'confidence','MEDIUM','language','en','source','benign_household_consumable','scope','RESEARCH_COMPLIANCE_RESTRICTION','not','legal_opinion|certification|declaration_of_compliance');
  end if;
  -- 5) fail-closed: unknown/unrecognised language never becomes implicit commercial clearance
  return jsonb_build_object('risk_class','UNKNOWN','research_allowed',true,'store_allowed',false,'advertising_allowed',false,
    'required_conformity_evidence', jsonb_build_array('product_identity_and_compliance_review'),
    'restriction_label','Compliance not established — selling and advertising withheld until reviewed',
    'confidence','LOW','language', case when v_has_umlaut then 'de' else 'unknown' end,'source','fail_closed',
    'scope','RESEARCH_COMPLIANCE_RESTRICTION','not','legal_opinion|certification|declaration_of_compliance');
end; $func$;

-- re-backfill persisted restriction so persisted == live resolver
update public.platform_catalogue set compliance_restriction = public.fn_product_compliance_resolve(source_product_id), updated_at=now()
  where source_product_id is not null;
