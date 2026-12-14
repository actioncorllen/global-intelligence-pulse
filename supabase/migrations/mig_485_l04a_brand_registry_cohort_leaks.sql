-- mig_485_l04a_brand_registry_cohort_leaks
-- L04-A (review follow-on to mig_484): the §A.2 contamination review of the 73 filtered-cycle
-- candidates surfaced additional brand leaks of the SAME class as Hulken — real brands returned
-- GENERIC_OK by fn_is_branded_or_ip_sensitive because their tokens were not yet in
-- commerce_product_brand_registry. Seed the clearly-identifiable ones demonstrated in this cohort
-- (same curated-registry maintenance pattern as mig_460/466/471/480). This is NOT an exhaustive
-- brand list and NOT a new engine: a token registry has inherent long-tail coverage limits, so
-- the combined safeguard remains brand-registry + fn_compliance_pregate + the existing
-- founder-reviewable publication-approval step (not per-launch manual screening).
--
--   Aoxun          — DE "Aoxun Mülltonnenbox" (storage-box brand), surfaced DE rank-1 generic
--   ISEE HAIR      — GB "ISEE HAIR 3 In 1 Half Wig" (wig/hair brand)
--   HOMCOM         — DE "HOMCOM Tisch-Weihnachtsbaum" (Aosom furniture brand)
--   Joma Jewellery — GB "Joma Jewellery Christmas Bracelet" (UK jewellery brand)
--   Litpot         — US "【Litpot】Adults' Foldable Electric Bike" (brand; the item is ALSO e-bike
--                    → already ELEVATED via fn_compliance_pregate, so doubly screened)
--
-- Legitimate seasonal items in the same cohort (Christmas gift bags, garlands, trees, bracelets)
-- are deliberately NOT excluded — they remain eligible generic opportunities.

INSERT INTO public.commerce_product_brand_registry (brand_token, brand_name, brand_category, confidence, active, source, notes)
SELECT v.brand_token, v.brand_name, 'BRAND', 'HIGH', true, 'assignment_L04_cohort_review', v.notes
FROM (VALUES
  ('aoxun','Aoxun','Aoxun — storage/outdoor-box brand; DE cycle rank-1 generic leak'),
  ('isee hair','ISEE HAIR','ISEE HAIR — wig/hair brand; GB cycle generic leak'),
  ('homcom','HOMCOM','HOMCOM — Aosom furniture/home brand; DE cycle generic leak'),
  ('joma jewellery','Joma Jewellery','Joma Jewellery — UK jewellery brand; GB cycle generic leak'),
  ('litpot','Litpot','Litpot — brand on a US e-bike listing (also ELEVATED via compliance pregate)')
) AS v(brand_token, brand_name, notes)
WHERE NOT EXISTS (
  SELECT 1 FROM public.commerce_product_brand_registry b WHERE b.brand_token = v.brand_token
);
