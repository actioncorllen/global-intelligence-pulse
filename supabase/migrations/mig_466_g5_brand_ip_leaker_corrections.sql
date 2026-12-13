-- mig_466 — G5 residual brand/IP classifier corrections (Kalodata discovery leakage)
--
-- CONTEXT: fn_catalogue_publish's brand/IP gate (fn_is_branded_or_ip_sensitive) is the fail-closed control that
-- keeps branded/IP products out of the generic-only subscriber catalogue (confirmed G4: KALODATA display rights
-- ARE cleared, so the brand screen — not candidate_source_enabled — is what blocks branded Kalodata rows).
-- Three demonstrated leakers classified GENERIC_OK: "Grand Theft Auto 6 (GTA VI) ... PS5", "Ninja Luxe Café" /
-- "Ninja CrushBOSS", "One Piece TCG ... OP18". Inventory scan surfaced equivalent obvious leakage (Lenovo IdeaPad,
-- HONOR Magic9, Tefal, Moulinex/Cookeo, SodaStream, Maybelline, Labello, Vera Bradley, Jacquemus, Bear Brand).
--
-- FIX: reuse the existing registry + classifier. Add ONLY distinctive, low-false-positive tokens (multi-word brand
-- lines or unambiguous marks). Deliberately NOT adding blanket 'ninja' / 'honor' / 'one piece' / 'ulta' / 'kinder'
-- (common words → false positives on generic one-piece swimwear, ninja costumes, honor-roll, etc.). The niche
-- beauty/fragrance long tail (d'Alba, Skintific, BPerfect, GRWM, blk cosmetics, Purelei, Harumiya, Rayhaan, ...) is
-- flagged for FOUNDER REVIEW in the report rather than bulk-added blind.
-- Idempotent (ON CONFLICT DO NOTHING). No change to the classifier function itself.

INSERT INTO public.commerce_product_brand_registry (brand_token, brand_name, brand_category, confidence, active, source, notes) VALUES
  ('grand theft auto','Grand Theft Auto (Rockstar)','IP','HIGH',true,'mig_466_g5','GTA VI/6 leaker'),
  ('gta vi','Grand Theft Auto VI (Rockstar)','IP','HIGH',true,'mig_466_g5','GTA VI leaker'),
  ('gta 6','Grand Theft Auto 6 (Rockstar)','IP','HIGH',true,'mig_466_g5','GTA 6 leaker'),
  ('playstation','Sony PlayStation','BRAND','HIGH',true,'mig_466_g5','console brand'),
  ('ps5','Sony PlayStation 5','BRAND','HIGH',true,'mig_466_g5','console brand (word-boundary)'),
  ('one piece tcg','One Piece (Bandai TCG)','IP','HIGH',true,'mig_466_g5','One Piece TCG leaker (NOT blanket one-piece)'),
  ('dominance of god','One Piece OP-18 (Bandai)','IP','HIGH',true,'mig_466_g5','One Piece OP18 set name'),
  ('ninja luxe','Ninja (SharkNinja)','BRAND','HIGH',true,'mig_466_g5','Ninja Luxe Café leaker'),
  ('ninja crushboss','Ninja (SharkNinja)','BRAND','HIGH',true,'mig_466_g5','Ninja CrushBOSS leaker'),
  ('ninja crispi','Ninja (SharkNinja)','BRAND','HIGH',true,'mig_466_g5','SharkNinja line'),
  ('ninja foodi','Ninja (SharkNinja)','BRAND','HIGH',true,'mig_466_g5','SharkNinja line'),
  ('ninja creami','Ninja (SharkNinja)','BRAND','HIGH',true,'mig_466_g5','SharkNinja line'),
  ('ninja blast','Ninja (SharkNinja)','BRAND','HIGH',true,'mig_466_g5','SharkNinja line'),
  ('lenovo','Lenovo','BRAND','HIGH',true,'mig_466_g5','laptop brand'),
  ('ideapad','Lenovo IdeaPad','BRAND','HIGH',true,'mig_466_g5','Lenovo line'),
  ('honor magic','Honor','BRAND','HIGH',true,'mig_466_g5','Honor phone line (NOT blanket honor)'),
  ('tefal','Tefal','BRAND','HIGH',true,'mig_466_g5','appliance brand'),
  ('moulinex','Moulinex','BRAND','HIGH',true,'mig_466_g5','appliance brand'),
  ('cookeo','Moulinex Cookeo','BRAND','HIGH',true,'mig_466_g5','Moulinex line'),
  ('sodastream','SodaStream','BRAND','HIGH',true,'mig_466_g5','appliance brand'),
  ('maybelline','Maybelline','BRAND','HIGH',true,'mig_466_g5','cosmetics brand'),
  ('labello','Labello (Nivea)','BRAND','HIGH',true,'mig_466_g5','lip-care brand'),
  ('vera bradley','Vera Bradley','BRAND','HIGH',true,'mig_466_g5','bag brand'),
  ('jacquemus','Jacquemus','BRAND','HIGH',true,'mig_466_g5','fashion brand'),
  ('bear brand','Bear Brand (Nestlé)','BRAND','HIGH',true,'mig_466_g5','milk brand')
ON CONFLICT (brand_token) DO NOTHING;

-- Regression selftest: 3 named leakers + equivalents flag TRUE; genuine-generic terms stay GENERIC_OK (no false positive).
CREATE OR REPLACE FUNCTION public.fn_brand_g5_selftest()
 RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO '' AS $function$
DECLARE
  v_pos text[] := ARRAY[
    'Grand Theft Auto 6 (GTA VI) Edición Estándar PS5 (codigo en caja)',
    'Cafetera expresso Ninja Luxe Café Premier, 3 funciones - ES601',
    'Ninja CrushBOSS 3-in-1-Küchensystem mit Food Processor und Blender',
    'One Piece TCG: Japan OP18 The Dominance of God Booster Box',
    'OP-18 The Dominance of God',
    'LENOVO IDEAPAD 5 2-IN-1 14IPH11',
    '[Pre-Order] HONOR Magic9 Pro Max 5G Smartphone 12GB+512GB',
    'Airfryer Tefal Easy Fry Mega Ez855hf0 7,5 L Bleu',
    'Multicuiseur Moulinex Cookeo+ STD CE85B8F0 Noir',
    'Sodastream Multi-Drink Machine à Soda et Eau Gazeuse, Noire',
    'Maybelline New York Lip Blader Brush-On Lip Stain',
    'BEAR BRAND Powdered Milk Drink 2.4kg',
    'Vera Bradley OUTLET XL Travel Duffel',
    'BORSA JACQUEMUS LE GRAND BAMBINO 8 COLORI'];
  v_neg text[] := ARRAY[
    'One Piece Swimsuit Women High Waist',          -- generic apparel, must NOT flag
    'Ninja Costume Kids Halloween Dress Up',        -- generic costume, must NOT flag
    'Honor Roll Award Certificate Frame',           -- generic, must NOT flag
    'Aromatherapy Essential Oil Diffuser 550ml Wood Grain',
    'Iridescent Ambient Light Projection Alarm Clock',
    'sunrise alarm clock wake up light',
    'Rain Cloud Air Humidifier 7 Color Night Light Mini Aroma Diffuser',
    'Folding Compact Mirror PU Leather'];
  t text; v_fp text[] := ARRAY[]::text[]; v_fn text[] := ARRAY[]::text[];
BEGIN
  FOREACH t IN ARRAY v_pos LOOP
    IF NOT coalesce((public.fn_is_branded_or_ip_sensitive(t)->>'flagged')::boolean,false) THEN v_fn := array_append(v_fn,t); END IF;
  END LOOP;
  FOREACH t IN ARRAY v_neg LOOP
    IF coalesce((public.fn_is_branded_or_ip_sensitive(t)->>'flagged')::boolean,false) THEN v_fp := array_append(v_fp,t); END IF;
  END LOOP;
  RETURN jsonb_build_object(
    'all_pass', (array_length(v_fn,1) IS NULL AND array_length(v_fp,1) IS NULL),
    'positives_total', array_length(v_pos,1), 'negatives_total', array_length(v_neg,1),
    'false_negatives', to_jsonb(v_fn), 'false_positives', to_jsonb(v_fp),
    'contract','pulse_brand_g5_selftest_v1');
END; $function$;
