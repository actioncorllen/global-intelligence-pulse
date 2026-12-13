-- mig_471 (Assignment I4): residual brand/IP screening tokens.
-- =====================================================================
-- Scanned the CURRENT inventory (473 distinct product titles; 107 already
-- flagged by fn_is_branded_or_ip_sensitive) for clearly-branded names the
-- registry did not yet catch. Adds distinctive brand tokens — the three the
-- founder named (Beckett, Cecotec, Halara) plus other clearly-branded items
-- present in inventory. Reuses the existing classifier + registry (PK =
-- brand_token; short <4-char single-word tokens match on word boundary,
-- longer/multi-word tokens match as substrings).
--
-- DISCIPLINE (per brief):
--  * Only distinctive / coined brand names, or recognizable brands, or multi-
--    word brand phrases. HIGH = recognizable or coined-distinctive; MEDIUM =
--    clearly branded but less famous or mildly ambiguous (still flags → review).
--  * DELIBERATELY EXCLUDED ambiguous blanket tokens that would over-match
--    generic inventory: "nebula", "galaxy" (stays inactive), "discovery",
--    "reef" (bare), "kinder" (German "für Kinder"/Kinder chocolate; heavy
--    generic use), "frankly", "grind", "based", "sega" (bare — used "homestar"
--    + "sega toys"). "kittens" NOT added (colourway, not a brand).
--  * Idempotent: ON CONFLICT reactivates / refreshes.
--
-- SEPARATE REVIEW FINDING (recorded in docs, not auto-classified here):
--   The I2 batch items "Kittens XL Hair Towel Wrap" (e5413704) and "Satin
--   Pillowcase in Kittens" (0ded9b6d) share the "Kittens" line with the
--   explicitly-Kitsch "Kitsch Kittens Hair Perfume Duo" (11b34b18). Kitsch
--   sells exactly those product types in a "Kittens" print, so #2/#3 are
--   PLAUSIBLY Kitsch-branded with the brand dropped from the title. Their
--   titles carry no brand token, so they are NOT auto-flagged; instead they
--   are downgraded from APPROVE to HOLD_FOR_BRAND_REVIEW in the publication
--   records (require founder confirmation of brand status before publication).
-- =====================================================================

INSERT INTO public.commerce_product_brand_registry (brand_token, brand_name, brand_category, confidence, active, source, notes) VALUES
  -- Founder-named
  ('beckett','Beckett (Beckett Grading)','BRAND','HIGH',true,'be_i4','Beckett Prime Box'),
  ('cecotec','Cecotec','BRAND','HIGH',true,'be_i4','appliance brand'),
  ('halara','Halara','BRAND','HIGH',true,'be_i4','apparel brand'),
  -- Recognizable brands present in inventory
  ('l''oréal','L''Oréal','BRAND','HIGH',true,'be_i4','L''Oréal Paris'),
  ('l''oreal','L''Oréal','BRAND','HIGH',true,'be_i4','ascii variant'),
  ('loreal','L''Oréal','BRAND','HIGH',true,'be_i4','no-apostrophe variant'),
  ('dolce & gabbana','Dolce & Gabbana','BRAND','HIGH',true,'be_i4','luxury'),
  ('dolce gabbana','Dolce & Gabbana','BRAND','HIGH',true,'be_i4','no-ampersand variant'),
  ('rabanne','Rabanne (Paco Rabanne)','BRAND','HIGH',true,'be_i4','fragrance'),
  ('victoria''s secret','Victoria''s Secret','BRAND','HIGH',true,'be_i4','apostrophe variant'),
  ('victorias secret','Victoria''s Secret','BRAND','HIGH',true,'be_i4','no-apostrophe variant'),
  ('victoria´s secret','Victoria''s Secret','BRAND','HIGH',true,'be_i4','acute-accent variant (seen in inventory)'),
  ('skintific','SKINTIFIC','BRAND','HIGH',true,'be_i4','SEA skincare'),
  ('melaxin','Dr.Melaxin','BRAND','HIGH',true,'be_i4','K-beauty; catches Dr.Melaxin'),
  ('d''alba','d''Alba','BRAND','HIGH',true,'be_i4','K-beauty'),
  ('bellavita','BellaVita Luxury','BRAND','HIGH',true,'be_i4','fragrance; one-word token avoids generic "bella vita"'),
  ('siemens','Siemens','BRAND','HIGH',true,'be_i4','appliance'),
  ('roborock','Roborock','BRAND','HIGH',true,'be_i4','vacuum'),
  ('vevor','VEVOR','BRAND','HIGH',true,'be_i4','equipment'),
  ('toniebox','tonies (Toniebox)','BRAND','HIGH',true,'be_i4','kids audio; licensed content'),
  ('tonies','tonies','BRAND','HIGH',true,'be_i4','kids audio'),
  ('tymo','TYMO','BRAND','HIGH',true,'be_i4','hair tools'),
  ('moulin roty','Moulin Roty','BRAND','HIGH',true,'be_i4','kids brand'),
  ('purelei','Purelei','BRAND','HIGH',true,'be_i4','jewellery'),
  ('national geographic','National Geographic','BRAND','HIGH',true,'be_i4','brand/IP'),
  ('homestar','SEGA Homestar','BRAND','HIGH',true,'be_i4','SEGA planetarium line'),
  ('sega toys','SEGA Toys','BRAND','HIGH',true,'be_i4','SEGA (bare "sega" excluded)'),
  ('thames & kosmos','Thames & Kosmos','BRAND','HIGH',true,'be_i4','science toys'),
  ('thames kosmos','Thames & Kosmos','BRAND','HIGH',true,'be_i4','no-ampersand variant'),
  ('blisslights','BlissLights','BRAND','HIGH',true,'be_i4','projector brand'),
  ('pococo','POCOCO','BRAND','HIGH',true,'be_i4','projector brand'),
  ('hamleys','Hamleys','BRAND','HIGH',true,'be_i4','toy retailer brand'),
  ('ariat','Ariat','BRAND','HIGH',true,'be_i4','western apparel'),
  ('trespass','Trespass','BRAND','HIGH',true,'be_i4','outdoor apparel'),
  ('karaca','Karaca','BRAND','HIGH',true,'be_i4','homeware'),
  ('rayhaan','Rayhaan','BRAND','HIGH',true,'be_i4','fragrance'),
  ('woltu','Woltu','BRAND','HIGH',true,'be_i4','furniture'),
  ('wellgard','Wellgard','BRAND','HIGH',true,'be_i4','supplements'),
  ('kaiia','Kaiia','BRAND','HIGH',true,'be_i4','fashion'),
  ('feward','Feward','BRAND','HIGH',true,'be_i4','e-bike'),
  ('bperfect','BPerfect Cosmetics','BRAND','HIGH',true,'be_i4','cosmetics'),
  ('grwm cosmetics','GRWM Cosmetics','BRAND','HIGH',true,'be_i4','cosmetics (bare "grwm" excluded = generic acronym)'),
  ('red5','Red5','BRAND','HIGH',true,'be_i4','gadget retailer brand'),
  ('global gizmos','Global Gizmos','BRAND','HIGH',true,'be_i4','electronics brand'),
  ('beaba','Béaba','BRAND','HIGH',true,'be_i4','baby brand'),
  ('trousselier','Trousselier','BRAND','HIGH',true,'be_i4','kids brand'),
  ('johnco','Johnco','BRAND','HIGH',true,'be_i4','toys brand'),
  ('provecta','Provecta','BRAND','HIGH',true,'be_i4','projector brand'),
  ('brainstorm toys','Brainstorm Toys','BRAND','HIGH',true,'be_i4','toys brand'),
  ('kogan','Kogan','BRAND','HIGH',true,'be_i4','electronics brand'),
  ('grunwerg','Grunwerg','BRAND','HIGH',true,'be_i4','homeware'),
  ('navaris','Navaris','BRAND','HIGH',true,'be_i4','accessories brand'),
  ('ulta beauty','ULTA Beauty','BRAND','HIGH',true,'be_i4','retailer brand (bare "ulta" excluded as short)'),
  ('moccamaster','Moccamaster','BRAND','HIGH',true,'be_i4','coffee'),
  ('aeropress','AeroPress','BRAND','HIGH',true,'be_i4','coffee (trademarked)'),
  ('bodum','Bodum','BRAND','HIGH',true,'be_i4','coffee'),
  ('hario','Hario','BRAND','HIGH',true,'be_i4','coffee'),
  ('kinto','Kinto','BRAND','HIGH',true,'be_i4','coffee/homeware'),
  ('smeg','Smeg','BRAND','HIGH',true,'be_i4','appliance'),
  ('jura','Jura','BRAND','HIGH',true,'be_i4','premium coffee machines'),
  ('kitsch','Kitsch','BRAND','HIGH',true,'be_i4','haircare/accessories; catches "Kitsch Kittens Hair Perfume"'),
  -- Clearly branded but less famous / mild ambiguity -> MEDIUM (still flags -> review)
  ('blk cosmetics','blk cosmetics','BRAND','MEDIUM',true,'be_i4',null),
  ('science museum','Science Museum','BRAND','MEDIUM',true,'be_i4','licensed brand'),
  ('reef perfumes','REEF Perfumes','BRAND','MEDIUM',true,'be_i4','phrase (bare "reef" excluded)'),
  ('chayra beauty','Chayra Beauty','BRAND','MEDIUM',true,'be_i4',null),
  ('meroda','MERODA','BRAND','MEDIUM',true,'be_i4','cosmetics'),
  ('rosyfoxy','ROSYFOXY','BRAND','MEDIUM',true,'be_i4','skincare'),
  ('aurawell','Aurawell','BRAND','MEDIUM',true,'be_i4','supplements'),
  ('legami','Legami','BRAND','MEDIUM',true,'be_i4','stationery brand'),
  ('dr.reju-all','Dr.Reju-All','BRAND','MEDIUM',true,'be_i4','official store brand'),
  ('harumiya','Harumiya','BRAND','MEDIUM',true,'be_i4','fragrance'),
  ('dreamhug','DreamHug','BRAND','MEDIUM',true,'be_i4','bedding'),
  ('sodial','SODIAL','BRAND','MEDIUM',true,'be_i4','accessories brand'),
  ('la cafetière','La Cafetière','BRAND','MEDIUM',true,'be_i4','coffee brand (phrase; bare "cafetiere" generic)'),
  ('la cafetiere','La Cafetière','BRAND','MEDIUM',true,'be_i4','ascii variant'),
  ('flavia creation','Flavia Creation','BRAND','MEDIUM',true,'be_i4','coffee (phrase; bare "flavia" is a name)'),
  ('ener-j','Ener-J','BRAND','MEDIUM',true,'be_i4','smart lighting'),
  ('cult beauty','Cult Beauty','BRAND','MEDIUM',true,'be_i4','retailer'),
  ('the fragrance shop','The Fragrance Shop','BRAND','MEDIUM',true,'be_i4','retailer'),
  ('the beard struggle','The Beard Struggle','BRAND','MEDIUM',true,'be_i4','grooming brand'),
  ('moneymax','MoneyMax','BRAND','MEDIUM',true,'be_i4','jeweller'),
  ('mydora','MYDORA','BRAND','MEDIUM',true,'be_i4','jeweller'),
  ('toddy','Toddy','BRAND','MEDIUM',true,'be_i4','cold-brew brand (mild: "hot toddy")')
ON CONFLICT (brand_token) DO UPDATE
  SET brand_name=excluded.brand_name, brand_category=excluded.brand_category,
      confidence=excluded.confidence, active=true, source=excluded.source, notes=excluded.notes;

-- Selftest: new tokens flag; deliberately-excluded ambiguous terms stay generic.
CREATE OR REPLACE FUNCTION public.fn_brand_ip_residual_selftest()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_checks jsonb := '[]'::jsonb; v_all boolean := true;
  procedure_flag_expected CONSTANT text[] := ARRAY[
    'Beckett Prime Box',
    'Cecotec schmale Glätteisen mit Kabel – Keratin-Essenz',
    'Halara UltraSculpt Yoga-Leggings',
    '[NEW & EXCLUSIVE] L''Oréal Paris Collagen Extraordinary Glow',
    'SKINTIFIC PDRN RADIANCE GLOW DAILY MASK',
    'Dolce & Gabbana Q Eau de Parfum for Women',
    'Rabanne 1 Million Eau De Toilette',
    'Victoria´s Secret Bare Vanilla 236ml Body Lotion',
    'Jura E10 Bean-to-Cup Coffee Machine',
    'Moccamaster KBGT Coffee Machine',
    'AeroPress Go Coffee Maker',
    'Travel Coffee Press Bodum',
    'Hario Cold Brew Filter in Coffee Bottle',
    'Smeg Espresso Coffee Machine with Cold Brew in Cream',
    'Roborock F25 GT Neo Waschsauger',
    'tonies Toniebox 2 Bundle',
    'National Geographic Astro Planetarium Multimedia',
    'SEGA Homestar Matataki Home Planetarium Star Projector',
    'POCOCO Galaxy Projector',
    'Hamleys Moon Galaxy Projector',
    'Kitsch Kittens Hair Perfume Duo'];
  procedure_generic_expected CONSTANT text[] := ARRAY[
    '160‑Ct 13‑Gal Drawstring Garbage Bags Trash Bags',       -- I2 generic
    'Galaxy Projector 13 in 1 Planetarium Star Projector',     -- "galaxy" stays inactive
    'Nebula Ocean Wave Smart Galaxy Projector',                -- "nebula" deliberately excluded
    'Discovery Planetarium Projector',                         -- "discovery" deliberately excluded
    'Aromatherapy Essential Oil Diffuser 550ml',               -- generic
    'Kittens XL Hair Towel Wrap',                              -- no brand token (handled via review note)
    'Satin Pillowcase in Kittens'];                            -- no brand token (handled via review note)
  t text; v_flag boolean;
BEGIN
  FOREACH t IN ARRAY procedure_flag_expected LOOP
    v_flag := (public.fn_is_branded_or_ip_sensitive(t)->>'flagged')::boolean;
    v_checks := v_checks || jsonb_build_array(jsonb_build_object('expect','FLAG','title',left(t,48),'pass',v_flag));
    v_all := v_all AND v_flag;
  END LOOP;
  FOREACH t IN ARRAY procedure_generic_expected LOOP
    v_flag := (public.fn_is_branded_or_ip_sensitive(t)->>'flagged')::boolean;
    v_checks := v_checks || jsonb_build_array(jsonb_build_object('expect','GENERIC','title',left(t,48),'pass',(NOT v_flag)));
    v_all := v_all AND (NOT v_flag);
  END LOOP;
  RETURN jsonb_build_object('status', CASE WHEN v_all THEN 'OK' ELSE 'FAILED' END, 'all_pass', v_all, 'checks', v_checks);
END; $function$;

REVOKE ALL ON FUNCTION public.fn_brand_ip_residual_selftest() FROM PUBLIC, anon;
