-- mig_460: Brand/IP registry coverage expansion (Assignment C §3).
--
-- Context: there is currently NO stored Kalodata product catalogue to mine (the GB/US/DE
-- Kalodata pilot was configured 2026-12-12 and has not yet produced product rows; discovery
-- demand presently comes from EBAY_BROWSE + PRICESAPI, and supplier rows are CJ-sourced). So
-- rather than claim to have "observed" brands in a Kalodata catalogue that does not yet exist,
-- this migration adds genuine, verifiable real-world trademarks that are high-prevalence on
-- TikTok Shop / the discovery markets and that fn_is_branded_or_ip_sensitive currently MISSES
-- (verified gap: e.g. "Ninja CRISPi" previously screened GENERIC_OK).
--
-- False-positive discipline (founder requirement "prevent false positives on generic or
-- ambiguous words"): fn_is_branded_or_ip_sensitive uses SUBSTRING match for tokens with a space
-- or >= 4 chars, and WORD-BOUNDARY match for short (<4, no-space) tokens. Therefore:
--   * ambiguous common words (ring, prime, celsius, alo, elf, beats, rhode) are added ONLY in
--     multi-word brand forms ("prime hydration", "beats by dre", ...), never bare;
--   * distinctive single tokens (kukirin, lyora, comfrt, cryoglow, laneige, medicube, ...) are
--     safe as substrings;
--   * "nyx" (3 chars, word-boundary) is distinctive and not an English word, so it is safe bare.
-- Brand screening is intentionally fail-safe: a false positive routes a product to review
-- (uncertain -> review), never to auto-publish, so erring toward flagging real brands is correct.
--
-- Idempotent: ON CONFLICT (brand_token) DO NOTHING, so existing rows are never overwritten.

INSERT INTO public.commerce_product_brand_registry (brand_token, brand_name, brand_category, confidence, active, source, notes)
SELECT v.brand_token, v.brand_name, v.brand_category, v.confidence, true, 'mig_460_tiktok_prevalent_verified', v.notes
FROM (VALUES
  -- SharkNinja "Ninja" product lines (multi-word; avoids bare "ninja" false positives on costumes/toys)
  ('ninja creami','Ninja Creami (SharkNinja)','BRAND','HIGH','SharkNinja product line'),
  ('ninja foodi','Ninja Foodi (SharkNinja)','BRAND','HIGH','SharkNinja product line'),
  ('ninja crispi','Ninja CRISPi (SharkNinja)','BRAND','HIGH','SharkNinja product line'),
  ('ninja woodfire','Ninja Woodfire (SharkNinja)','BRAND','HIGH','SharkNinja product line'),
  ('ninja slushi','Ninja Slushi (SharkNinja)','BRAND','HIGH','SharkNinja product line'),
  ('ninja blast','Ninja Blast (SharkNinja)','BRAND','HIGH','SharkNinja product line'),
  ('ninja thirsti','Ninja Thirsti (SharkNinja)','BRAND','HIGH','SharkNinja product line'),
  -- apparel / fashion
  ('north face','The North Face','BRAND','HIGH','apparel trademark'),
  ('gymshark','Gymshark','BRAND','HIGH','activewear trademark'),
  ('lululemon','Lululemon','BRAND','HIGH','activewear trademark'),
  ('comfrt','Comfrt','BRAND','HIGH','apparel trademark (distinctive)'),
  ('lyora','LYORA','BRAND','HIGH','fashion trademark (distinctive)'),
  ('skims','SKIMS','BRAND','HIGH','apparel trademark'),
  ('alo yoga','Alo Yoga','BRAND','HIGH','activewear (multi-word; bare "alo" too ambiguous)'),
  -- beverages / food
  ('au vodka','Au Vodka','BRAND','HIGH','spirits trademark'),
  ('more nutrition','More Nutrition','BRAND','MEDIUM','supplement brand; multi-word'),
  ('prime hydration','Prime Hydration','BRAND','HIGH','drink (multi-word; bare "prime" too ambiguous)'),
  ('liquid death','Liquid Death','BRAND','HIGH','beverage trademark'),
  ('celsius energy','Celsius Energy','BRAND','MEDIUM','energy drink (multi-word; bare "celsius" = temperature)'),
  -- beauty / cosmetics / skincare
  ('nyx','NYX Professional Makeup','BRAND','HIGH','cosmetics (word-boundary; distinctive non-word)'),
  ('p.louise','P.Louise','BRAND','HIGH','cosmetics trademark'),
  ('plouise','P.Louise','BRAND','HIGH','cosmetics trademark alias'),
  ('rare beauty','Rare Beauty','BRAND','HIGH','cosmetics trademark'),
  ('charlotte tilbury','Charlotte Tilbury','BRAND','HIGH','cosmetics trademark'),
  ('sol de janeiro','Sol de Janeiro','BRAND','HIGH','beauty trademark'),
  ('drunk elephant','Drunk Elephant','BRAND','HIGH','skincare trademark'),
  ('the ordinary','The Ordinary','BRAND','MEDIUM','skincare trademark; multi-word'),
  ('elf cosmetics','e.l.f. Cosmetics','BRAND','HIGH','cosmetics (multi-word; bare "elf" too ambiguous)'),
  ('e.l.f. cosmetics','e.l.f. Cosmetics','BRAND','HIGH','cosmetics alias'),
  ('rhode skin','Rhode','BRAND','HIGH','beauty (multi-word; bare "rhode" = place name)'),
  ('laneige','Laneige','BRAND','HIGH','skincare trademark'),
  ('medicube','Medicube','BRAND','HIGH','skincare trademark'),
  ('cerave','CeraVe','BRAND','HIGH','skincare trademark'),
  ('olaplex','Olaplex','BRAND','HIGH','haircare trademark'),
  ('touchland','Touchland','BRAND','HIGH','sanitizer trademark'),
  ('glossier','Glossier','BRAND','HIGH','beauty trademark'),
  ('fenty','Fenty','BRAND','HIGH','beauty trademark'),
  ('tirtir','TIRTIR','BRAND','HIGH','cosmetics trademark'),
  ('cryoglow','CryoGlow','BRAND','HIGH','LED beauty device trademark'),
  ('currentbody','CurrentBody','BRAND','HIGH','beauty device trademark'),
  -- electronics / appliances / tech
  ('kukirin','KuKirin','BRAND','HIGH','e-scooter trademark (distinctive)'),
  ('nespresso','Nespresso','BRAND','HIGH','appliance trademark'),
  ('keurig','Keurig','BRAND','HIGH','appliance trademark'),
  ('instant pot','Instant Pot','BRAND','HIGH','appliance trademark'),
  ('garmin','Garmin','BRAND','HIGH','electronics trademark'),
  ('beats by dre','Beats by Dre','BRAND','HIGH','audio (multi-word; bare "beats" = common word)'),
  ('beats studio','Beats Studio','BRAND','HIGH','audio product line'),
  ('beats solo','Beats Solo','BRAND','HIGH','audio product line'),
  ('jbl','JBL','BRAND','HIGH','audio trademark (word-boundary)'),
  ('owala','Owala','BRAND','HIGH','drinkware trademark'),
  -- jewellery / accessories
  ('swarovski','Swarovski','BRAND','HIGH','jewellery trademark'),
  ('pandora','Pandora','BRAND','MEDIUM','jewellery trademark'),
  -- collectible IP / characters
  ('squishmallow','Squishmallows','IP','HIGH','collectible IP (distinctive)'),
  ('sonny angel','Sonny Angel','IP','HIGH','collectible IP'),
  ('smiski','Smiski','IP','HIGH','collectible IP (distinctive)')
) AS v(brand_token, brand_name, brand_category, confidence, notes)
ON CONFLICT (brand_token) DO NOTHING;
