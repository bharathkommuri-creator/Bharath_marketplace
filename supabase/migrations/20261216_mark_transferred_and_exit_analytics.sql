-- ============================================================================
-- ResaleHub Migration: Mark as Transferred + Persistent Exit Analytics
-- Non-destructive & idempotent — safe to run in Supabase SQL Editor.
--
-- Schema findings this migration builds on:
--   * public.resale_listings.status is ENUM public.listing_status, and
--     20261216_admin_moderation_panel.sql added soft flag is_removed BOOLEAN.
--     Using soft flags is_transferred BOOLEAN + transferred_at TIMESTAMPTZ
--     avoids single-transaction PostgreSQL ENUM restrictions while keeping
--     transfer_chats.ad_id history intact.
--   * public.public_resale_listings has 20 existing columns. Appending
--     is_transferred and transferred_at as trailing columns preserves 100%
--     backward-compatible column order/types while masking host contact and
--     secondary gallery/proof images once a listing is transferred.
--
-- Covers:
--   1. is_transferred + transferred_at on public.resale_listings, updated
--      authenticated SELECT policy, and contact-masked public_resale_listings.
--   2. Persistent public.listing_exit_analytics table (survives hard deletes;
--      cascades cleanly on account deletion via auth.users FK) + strict RLS.
--   3. Atomic seller RPC public.close_my_listing(...) and anonymized public
--      social-proof RPC public.get_recent_transferred_deals(p_limit).
-- ============================================================================

-- 0. Ensure admin helper exists idempotently so policies compile in any order
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = (SELECT auth.uid()) AND is_admin = true
  );
$$;

REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;

-- 1. Soft-Transfer Columns & Listing Visibility / Contact Masking ------------
ALTER TABLE public.resale_listings
  ADD COLUMN IF NOT EXISTS is_removed BOOLEAN NOT NULL DEFAULT false;

ALTER TABLE public.resale_listings
  ADD COLUMN IF NOT EXISTS is_transferred BOOLEAN NOT NULL DEFAULT false;

ALTER TABLE public.resale_listings
  ADD COLUMN IF NOT EXISTS transferred_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_resale_listings_active_feed
  ON public.resale_listings(status, is_removed, is_transferred, event_date);

-- Unmasked base table: non-owners can ONLY read active, non-removed,
-- non-transferred listings so closed listings never expose host phone/map_url
-- via direct PostgREST queries. Owners still read their own in My Ads, and
-- admins read all for moderation.
DROP POLICY IF EXISTS "Authenticated users read listings" ON public.resale_listings;
CREATE POLICY "Authenticated users read listings"
  ON public.resale_listings FOR SELECT TO authenticated
  USING (
    (status::text = 'listed' AND is_removed = false AND is_transferred = false)
    OR seller_id = (SELECT auth.uid())
    OR (SELECT public.is_admin())
  );

-- Guest & chat-fallback view:
--   * Preserves exact 20 existing columns + appends trailing is_transferred &
--     transferred_at.
--   * Active feed queries filter WHERE is_transferred = false.
--   * Direct ID lookups (for existing chat mini-cards on closed deals) still
--     resolve basic listing metadata while masking provider_name,
--     provider_phone, map_url, and secondary image_urls whenever a listing is
--     transferred (unless the caller is the seller; admins read base table).
--   * NOTE: Do NOT call public.is_admin() inside this view because PostgreSQL
--     checks function EXECUTE privileges against CURRENT_USER (anon), and
--     public.is_admin() is intentionally revoked from anon.
CREATE OR REPLACE VIEW public.public_resale_listings
WITH (security_invoker = false) AS
SELECT
  id,
  title,
  category,
  location,
  event_date,
  original_price,
  deposit_paid,
  resale_price,
  discount_percentage,
  CASE
    WHEN auth.uid() IS NOT NULL
      AND (NOT is_transferred OR seller_id = auth.uid())
    THEN provider_name
    ELSE ''
  END AS provider_name,
  is_verified,
  image_url,
  CASE
    WHEN NOT is_transferred
      OR (auth.uid() IS NOT NULL AND seller_id = auth.uid())
    THEN image_urls
    ELSE '{}'::text[]
  END AS image_urls,
  cancellation_reason,
  status,
  created_at,
  CASE WHEN auth.uid() IS NOT NULL THEN seller_id ELSE NULL END AS seller_id,
  CASE
    WHEN auth.uid() IS NOT NULL
      AND (NOT is_transferred OR seller_id = auth.uid())
    THEN provider_phone
    ELSE ''
  END AS provider_phone,
  description,
  CASE
    WHEN auth.uid() IS NOT NULL
      AND (NOT is_transferred OR seller_id = auth.uid())
    THEN map_url
    ELSE ''
  END AS map_url,
  is_transferred,
  transferred_at
FROM public.resale_listings
WHERE status::text IN ('listed', 'sold')
  AND is_removed = false;

GRANT SELECT ON public.public_resale_listings TO anon, authenticated;

-- 2. Persistent Exit Analytics Table -----------------------------------------
CREATE TABLE IF NOT EXISTS public.listing_exit_analytics (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  listing_id UUID, -- intentionally no FK cascade so analytics survive hard delete
  seller_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  exit_type TEXT NOT NULL CHECK (exit_type IN ('transferred', 'deleted')),
  exit_reason TEXT NOT NULL,
  exit_note TEXT CHECK (exit_note IS NULL OR char_length(exit_note) <= 300),
  category TEXT,
  city TEXT,
  original_price NUMERIC,
  resale_price NUMERIC,
  deposit_paid NUMERIC,
  days_to_close INTEGER,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_listing_exit_analytics_lookup
  ON public.listing_exit_analytics(exit_type, exit_reason, created_at DESC);

ALTER TABLE public.listing_exit_analytics ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.listing_exit_analytics FROM PUBLIC, anon;
GRANT SELECT, INSERT ON TABLE public.listing_exit_analytics TO authenticated;

DROP POLICY IF EXISTS "Sellers insert own exit analytics" ON public.listing_exit_analytics;
CREATE POLICY "Sellers insert own exit analytics"
  ON public.listing_exit_analytics
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = seller_id);

DROP POLICY IF EXISTS "Admins and owners read exit analytics" ON public.listing_exit_analytics;
CREATE POLICY "Admins and owners read exit analytics"
  ON public.listing_exit_analytics
  FOR SELECT
  TO authenticated
  USING ((SELECT public.is_admin()) OR auth.uid() = seller_id);

-- 3. Atomic Seller Close RPC -------------------------------------------------
CREATE OR REPLACE FUNCTION public.close_my_listing(
  p_listing_id UUID,
  p_exit_type TEXT,
  p_exit_reason TEXT,
  p_exit_note TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_listing public.resale_listings%ROWTYPE;
  v_clean_reason TEXT := NULLIF(btrim(COALESCE(p_exit_reason, '')), '');
  v_clean_note TEXT := LEFT(NULLIF(btrim(COALESCE(p_exit_note, '')), ''), 300);
  v_city TEXT;
  v_days INTEGER;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF p_exit_type NOT IN ('transferred', 'deleted') THEN
    RAISE EXCEPTION 'Invalid exit_type: %', p_exit_type;
  END IF;

  IF v_clean_reason IS NULL THEN
    RAISE EXCEPTION 'Exit reason is required';
  END IF;

  SELECT *
  INTO v_listing
  FROM public.resale_listings
  WHERE id = p_listing_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Listing not found';
  END IF;

  IF v_listing.seller_id IS DISTINCT FROM v_uid THEN
    RAISE EXCEPTION 'Unauthorized: you can only close your own listing';
  END IF;

  v_city := NULLIF(btrim(split_part(COALESCE(v_listing.location, ''), ',', 1)), '');
  v_days := GREATEST(
    0,
    EXTRACT(DAY FROM (now() - COALESCE(v_listing.created_at, now())))::INTEGER
  );

  -- Avoid duplicate transfer analytics if seller double-taps on an already transferred listing
  IF NOT (p_exit_type = 'transferred' AND COALESCE(v_listing.is_transferred, false)) THEN
    INSERT INTO public.listing_exit_analytics (
      listing_id,
      seller_id,
      exit_type,
      exit_reason,
      exit_note,
      category,
      city,
      original_price,
      resale_price,
      deposit_paid,
      days_to_close
    ) VALUES (
      v_listing.id,
      v_uid,
      p_exit_type,
      v_clean_reason,
      v_clean_note,
      v_listing.category,
      v_city,
      v_listing.original_price,
      v_listing.resale_price,
      v_listing.deposit_paid,
      v_days
    );
  END IF;

  IF p_exit_type = 'transferred' THEN
    UPDATE public.resale_listings
    SET is_transferred = true,
        transferred_at = COALESCE(transferred_at, now())
    WHERE id = p_listing_id
      AND seller_id = v_uid;
  ELSIF p_exit_type = 'deleted' THEN
    DELETE FROM public.resale_listings
    WHERE id = p_listing_id
      AND seller_id = v_uid;
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.close_my_listing(UUID, TEXT, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.close_my_listing(UUID, TEXT, TEXT, TEXT) TO authenticated;

-- 4. Anonymized Social-Proof RPC ---------------------------------------------
CREATE OR REPLACE FUNCTION public.get_recent_transferred_deals(p_limit INTEGER DEFAULT 6)
RETURNS TABLE (
  category TEXT,
  city TEXT,
  original_price NUMERIC,
  resale_price NUMERIC,
  discount_percent INTEGER,
  savings_amount NUMERIC,
  transferred_at TIMESTAMPTZ
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    COALESCE(NULLIF(btrim(a.category), ''), 'Booking')::TEXT AS category,
    COALESCE(NULLIF(btrim(a.city), ''), 'India')::TEXT AS city,
    a.original_price,
    a.resale_price,
    ROUND(((a.original_price - a.resale_price) / a.original_price) * 100)::INTEGER AS discount_percent,
    (a.original_price - a.resale_price) AS savings_amount,
    a.created_at AS transferred_at
  FROM public.listing_exit_analytics a
  WHERE a.exit_type = 'transferred'
    AND a.exit_reason = 'transferred_on_resalehub'
    AND a.original_price > 0
    AND a.resale_price > 0
    AND a.resale_price < a.original_price
  ORDER BY a.created_at DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit, 6), 1), 10);
$$;

REVOKE ALL ON FUNCTION public.get_recent_transferred_deals(INTEGER) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.get_recent_transferred_deals(INTEGER) TO anon, authenticated;
