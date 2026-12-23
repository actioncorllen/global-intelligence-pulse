-- BE674 Priority B: fix the demonstrated CJ barcode ingestion omission. A reusable mapper that turns a CJ
-- product.query `data` object into the enrichment shape fn_ingest_cj_product_media consumes, PRESERVING each
-- variant's supplier barcode with explicit provenance (NON_AUTHORITATIVE_SUPPLIER_CODE — CJ-internal factory
-- code, never a GS1/manufacturer GTIN), its variant association (kept inside the variant entry), and an
-- observation date. Does not classify the barcode as an authoritative cross-platform identifier.
-- Caller pattern: fn_ingest_cj_product_media(pid, fn_map_cj_product_detail_enrichment(pid, cj_data)).
CREATE OR REPLACE FUNCTION public.fn_map_cj_product_detail_enrichment(p_pid text, p_cj_data jsonb)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  SELECT jsonb_build_object(
    'cj_pid', p_pid, 'cj_result','true', 'cj_code','200', 'probe_ok', true,
    'detail_observed_at', now()::text,
    'primary_image', p_cj_data->>'bigImage',
    'product_sku', p_cj_data->>'productSku',
    'barcode_capture_contract','pulse_cj_detail_mapper_v1_barcode_preserved_nonauthoritative',
    'variant_catalog', coalesce((
      SELECT jsonb_agg(jsonb_strip_nulls(jsonb_build_object(
        'vid', v->>'vid',
        'sku', v->>'variantSku',
        'key', v->>'variantKey',
        'price_usd', v->>'variantSellPrice',
        'weight_g', v->>'variantWeight',
        'image', v->>'variantImage',
        'supplier_barcode', nullif(btrim(v->>'barcode'),''),
        'barcode_authority', CASE WHEN nullif(btrim(v->>'barcode'),'') IS NOT NULL
                                  THEN 'NON_AUTHORITATIVE_SUPPLIER_CODE' ELSE NULL END,
        'barcode_observed_at', CASE WHEN nullif(btrim(v->>'barcode'),'') IS NOT NULL
                                    THEN now()::text ELSE NULL END)))
      FROM jsonb_array_elements(coalesce(p_cj_data->'variants','[]'::jsonb)) v), '[]'::jsonb));
$function$;
