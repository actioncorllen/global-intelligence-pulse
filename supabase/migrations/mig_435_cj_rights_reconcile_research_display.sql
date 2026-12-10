-- mig_435 — BE389 provider-correspondence reconciliation: correct the CJ rights RECORD to reflect the
-- written limited authenticated research-display permission, WITHOUT granting any unsupported permission.
--
-- Founder relayed CJ developer-support correspondence (8 Dec 2026): CJ grants limited AUTHENTICATED
-- research-display of authorized catalogue / supplier / variant / price / inventory information; and
-- confirms NO API endpoint/field returns the product-page URL (official URL format to be confirmed), and
-- that products returned by product.query with verified cjInventory (stock/queryByVid) are API-orderable
-- whether or not they appear in website search (API sourcing availability != public website availability).
--
-- This UPDATE touches ONLY the text evidence/note (+ updated_at). The boolean flags are intentionally
-- left exactly as they are: analyse_cleared=true and display_derived_cleared=true already encode the
-- authenticated derived research-display; display_cleared=false (no raw public display),
-- display_cache_images_cleared=false (image restriction preserved), commercial_redistribution_cleared=false,
-- redistribute_raw_cleared=false, reuse_creative_cleared=false (no raw/commercial redistribution, no creative
-- reuse). No subscriber ordering is enabled anywhere (API order capability stays founder/commercial-gated).
-- Idempotent; grants nothing new.

UPDATE public.catalogue_source_rights
   SET rights_evidence = 'CJ developer-support correspondence relayed by founder 2026-12-08 (via founder Gmail review): '
         || 'LIMITED AUTHENTICATED research-display GRANTED for authorized catalogue/supplier/variant/price/inventory. '
         || 'No API field returns the product-page URL (official URL format to be confirmed). product.query items with '
         || 'verified cjInventory (stock/queryByVid) are API-orderable regardless of website search (API sourcing availability '
         || '!= public website availability). Supersedes the stale BE234 2026-11-20 "redistribution to confirm" note for the '
         || 'research-display scope only. Raw/public display, image cache, raw+commercial redistribution and creative reuse remain unconfirmed.',
       note = 'CJ supplier data: authenticated research-display of derived catalogue/supplier/variant/price/inventory is permitted '
         || '(encoded by analyse+display_derived). Image cache, raw public display, raw/commercial redistribution and creative reuse '
         || 'remain RESTRICTED (flags false) pending written confirmation. Official product-page URL = EXTERNAL dependency (no API field; '
         || 'CJ to confirm format). Freight is transactional/non-redistributable. Subscriber ordering NOT enabled.',
       updated_at = now()
 WHERE source_provider = 'CJ';