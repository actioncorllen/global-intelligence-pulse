-- mig_598 (APPLIED 2026-12-30, P1 Shopify sync): schema for product/variant mapping + synchronization audit. Reuses
-- existing merchant connection infra (commerce_store_connections). Dedup via unique(connection_id, product_page_id);
-- idempotency via unique(connection_id, idempotency_key). RLS enabled with no policies: all access is through SECURITY
-- DEFINER functions that enforce founder + owner isolation (direct table access denied). No live OAuth; no network.
CREATE TABLE IF NOT EXISTS public.commerce_shopify_product_map (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL,
  connection_id uuid NOT NULL,
  product_page_id uuid NOT NULL,
  product_id uuid,
  shopify_product_gid text,
  variant_map jsonb NOT NULL DEFAULT '[]'::jsonb,
  authorized_image_count int NOT NULL DEFAULT 0,
  content_hash text,
  sync_state text NOT NULL DEFAULT 'PENDING',
  last_synced_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (connection_id, product_page_id)
);
CREATE INDEX IF NOT EXISTS idx_shopify_product_map_tenant ON public.commerce_shopify_product_map(tenant_id);
CREATE INDEX IF NOT EXISTS idx_shopify_product_map_conn ON public.commerce_shopify_product_map(connection_id);

CREATE TABLE IF NOT EXISTS public.commerce_shopify_sync_log (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL,
  connection_id uuid NOT NULL,
  product_page_id uuid,
  idempotency_key text NOT NULL,
  operation text NOT NULL,
  status text NOT NULL,
  attempt int NOT NULL DEFAULT 1,
  request_fingerprint text,
  response_summary jsonb,
  error_detail text,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (connection_id, idempotency_key)
);
CREATE INDEX IF NOT EXISTS idx_shopify_sync_log_tenant ON public.commerce_shopify_sync_log(tenant_id);
CREATE INDEX IF NOT EXISTS idx_shopify_sync_log_conn ON public.commerce_shopify_sync_log(connection_id, created_at DESC);

ALTER TABLE public.commerce_shopify_product_map ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.commerce_shopify_sync_log ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.commerce_shopify_product_map FROM PUBLIC, anon, authenticated;
REVOKE ALL ON public.commerce_shopify_sync_log FROM PUBLIC, anon, authenticated;
