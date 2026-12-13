-- mig_473 (Assignment M2): per-product compliance-restriction contract.
-- Reuses fn_compliance_pregate (no duplicate engine). Adds: (a) manual classifications on the
-- known elevated DE products (incorporates the I-doc manual review + verified attributes),
-- (b) fn_product_compliance_resolve = single resolver (manual > EN pre-gate > DE keyword layer >
-- fail-closed UNKNOWN), fail-closed so missing/unrecognised language never = implicit commercial
-- clearance; research_allowed is independent of store/advertising (research never overrides selling
-- restriction), (c) a persisted platform_catalogue.compliance_restriction column set at publish,
-- (d) fn_catalogue_browse v5 that live-resolves the restriction per item (reassesses on evidence change).

-- (a) manual compliance classifications (German electrical/battery/children's/chemical/food-contact)
update public.commerce_products set extended = extended || jsonb_build_object('compliance_manual', jsonb_build_object(
  'risk_class','ELEVATED_EVIDENCE_REQUIRED','research_allowed',true,'store_allowed',false,'advertising_allowed',false,'language','de',
  'required_conformity_evidence', jsonb_build_array('EU CE (LVD/EMC)','WEEE registration','energy labelling','product safety evidence'),
  'restriction_label','Electrical (thermoelectric cooler, mains+12V) — EU CE/LVD/EMC + WEEE + energy labelling required before any sale or advertising'))
where id='6fd164b8-d7ce-402e-b8b2-6c144631a09d';
update public.commerce_products set extended = extended || jsonb_build_object('compliance_manual', jsonb_build_object(
  'risk_class','ELEVATED_EVIDENCE_REQUIRED','research_allowed',true,'store_allowed',false,'advertising_allowed',false,'language','de',
  'required_conformity_evidence', jsonb_build_array('UN38.3 lithium transport','EU CE/EMC','EU Battery Regulation','product safety evidence'),
  'restriction_label','Lithium battery + electrical (cordless air duster) — UN38.3 + CE/EMC + EU Battery Regulation required before any sale or advertising'))
where id='69df10ac-f5b1-4efc-afe8-951aa2e1a7ba';
update public.commerce_products set extended = extended || jsonb_build_object('compliance_manual', jsonb_build_object(
  'risk_class','ELEVATED_EVIDENCE_REQUIRED','research_allowed',true,'store_allowed',false,'advertising_allowed',false,'language','de',
  'required_conformity_evidence', jsonb_build_array('UN38.3 lithium transport','EU CE','EU 1935/2004 food-contact','product safety evidence'),
  'restriction_label','Lithium battery + heating + food-contact (heated lunchbox) — UN38.3 + CE + EU 1935/2004 required before any sale or advertising'))
where id='2bfcf383-3235-45cb-b7ca-b8ccd773f6ee';
update public.commerce_products set extended = extended || jsonb_build_object('compliance_manual', jsonb_build_object(
  'risk_class','ELEVATED_EVIDENCE_REQUIRED','research_allowed',true,'store_allowed',false,'advertising_allowed',false,'language','de',
  'required_conformity_evidence', jsonb_build_array('EU Toy Safety Directive EN71','REACH/phthalates','small-parts/choking assessment'),
  'restriction_label','Children''s toy + chemical (DIY squishy kit) — EN71 + REACH + small-parts assessment required before any sale or advertising'))
where id='209e24bd-09b7-4108-84a1-10653cb5bca6';
update public.commerce_products set extended = extended || jsonb_build_object('compliance_manual', jsonb_build_object(
  'risk_class','ELEVATED_EVIDENCE_REQUIRED','research_allowed',true,'store_allowed',false,'advertising_allowed',false,'language','de',
  'required_conformity_evidence', jsonb_build_array('EN71 (incl. EN71-1/2/3)','optical/laser radiation safety','RED (if wireless)','battery safety'),
  'restriction_label','Children''s electronic + optical (projector shooting game) — EN71 + optical safety + RED + battery safety required before any sale or advertising'))
where id='9ce2beea-9aa8-4aa6-9803-4c5b4f92bb71';

-- (b) single resolver
create or replace function public.fn_product_compliance_resolve(p_product_id uuid)
returns jsonb language plpgsql stable security definer set search_path to '' as $func$
declare
  p record; v_text text; v_pre jsonb; v_manual jsonb;
  v_de_elev text[] := array['elektrisch','elektrische','kühlschrank','kuhlschrank','netzbetrieben','netzteil','netzstrom','strombetrieben',
    'ladegerät','ladegeraet','akku','batterie','lithium','wiederaufladbar','aufladbar','powerbank','heizung','beheizt','heizelement',
    'druckluft','kompressor','spielzeug','kinder','baby','kleinkind','chemikalie','lebensmittel','lebensmittelecht','nahrungsmittel'];
  t text; v_hit text; v_has_de boolean := false; v_has_umlaut boolean;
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
  -- 1) manual override wins (existing manual compliance classifications + verified attributes)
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
  -- 2) English deterministic pre-gate (reused, not duplicated)
  v_pre := public.fn_compliance_pregate(jsonb_build_object('title',p.title,'category',p.category,'product_type',p.pt));
  -- 3) German keyword layer (pregate is EN-only); over-match is fail-safe (more restrictive)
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
  -- 5) fail-closed: unknown/unrecognised language never becomes implicit commercial clearance
  return jsonb_build_object('risk_class','UNKNOWN','research_allowed',true,'store_allowed',false,'advertising_allowed',false,
    'required_conformity_evidence', jsonb_build_array('product_identity_and_compliance_review'),
    'restriction_label','Compliance not established — selling and advertising withheld until reviewed',
    'confidence','LOW','language', case when v_has_umlaut then 'de' else 'unknown' end,'source','fail_closed',
    'scope','RESEARCH_COMPLIANCE_RESTRICTION','not','legal_opinion|certification|declaration_of_compliance');
end; $func$;

-- (c) persisted column
alter table public.platform_catalogue add column if not exists compliance_restriction jsonb;
