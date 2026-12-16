-- ============================================================================
-- ResaleHub Migration: IST Auto-Expire Indexing, Listing View/Chat Stats RPCs,
-- and Edit Profile RLS Verification
-- Non-destructive & idempotent — safe to run in Supabase SQL Editor.
--
-- Covers:
--   1. IST (Asia/Kolkata) Auto-Expire query support:
--      - Ensures B-tree index on public.resale_listings(event_date).
--      - Preserves past-date rows in public.resale_listings and
--        public.public_resale_listings (along with guest host-contact masking)
--        so My Ads, BookingDetailScreen deep links, and ChatDetailScreen
--        (Pinned Listing Mini-Card & Past-Date Notice Pill) continue working.
--   2. Listing View Counter & Seller Traction Stats RPCs:
--      - Ensures view_count column exists on public.resale_listings.
--      - public.increment_listing_view(p_listing_id uuid) — increments views
--        for guests and non-owners while skipping self-views by the seller.
--      - public.get_my_listing_stats() — returns (listing_id, view_count,
--        chat_count) strictly for listings owned by auth.uid(), counting
--        distinct buyer chat threads in public.transfer_chats.
--   3. Verifies public.profiles column-level UPDATE grants & own-row RLS policy
--      for Edit Profile (full_name, phone) without privileged column escalation.
-- ============================================================================

-- 1. IST Auto-Expire Index & Chat Join Index
-- Database remains in UTC; IST calendar date is (now() AT TIME ZONE 'Asia/Kolkata')::date.
-- Past-date rows are intentionally preserved so My Ads and existing chat threads
-- continue resolving listing metadata by ID.
CREATE INDEX IF NOT EXISTS idx_resale_listings_event_date
  ON public.resale_listings(event_date);

CREATE INDEX IF NOT EXISTS idx_transfer_chats_ad_id
  ON public.transfer_chats(ad_id);

-- 2. Listing View Counter Column
ALTER TABLE public.resale_listings
  ADD COLUMN IF NOT EXISTS view_count INTEGER NOT NULL DEFAULT 0;

-- 3. RPC: Increment Listing View (skips seller self-views)
CREATE OR REPLACE FUNCTION public.increment_listing_view(p_listing_id UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF p_listing_id IS NULL THEN
    RETURN;
  END IF;

  UPDATE public.resale_listings
  SET view_count = COALESCE(view_count, 0) + 1
  WHERE id = p_listing_id
    AND (auth.uid() IS NULL OR seller_id IS DISTINCT FROM auth.uid());
END;
$$;

REVOKE ALL ON FUNCTION public.increment_listing_view(UUID) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.increment_listing_view(UUID) TO anon, authenticated;

-- 4. RPC: Get Authenticated Seller's Listing Stats (Views & Distinct Chat Threads)
CREATE OR REPLACE FUNCTION public.get_my_listing_stats()
RETURNS TABLE (
  listing_id UUID,
  view_count INTEGER,
  chat_count INTEGER
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    l.id AS listing_id,
    COALESCE(l.view_count, 0)::INTEGER AS view_count,
    COUNT(
      DISTINCT COALESCE(
        NULLIF(c.thread_id, ''),
        c.buyer_id::text,
        CASE
          WHEN c.sender_id IS NOT NULL AND c.sender_id IS DISTINCT FROM l.seller_id
          THEN c.sender_id::text
          ELSE NULL
        END
      )
    )::INTEGER AS chat_count
  FROM public.resale_listings l
  LEFT JOIN public.transfer_chats c
    ON c.ad_id = l.id::text
  WHERE auth.uid() IS NOT NULL
    AND l.seller_id = auth.uid()
  GROUP BY l.id, l.view_count;
$$;

REVOKE ALL ON FUNCTION public.get_my_listing_stats() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_listing_stats() TO authenticated;

-- 5. Idempotent Verification of public.profiles Edit Profile RLS & Column Grants
-- Ensures authenticated users can update their own full_name and phone (plus
-- business_name and avatar_url) while keeping role/email/id protected.
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

GRANT UPDATE (full_name, business_name, phone, avatar_url)
  ON TABLE public.profiles TO authenticated;

DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users update own profile" ON public.profiles;
CREATE POLICY "Users update own profile"
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);
