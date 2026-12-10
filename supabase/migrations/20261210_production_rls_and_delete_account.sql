-- ============================================================================
-- ResaleHub Production Hardening Migration (Non-Destructive & Idempotent)
--
-- IMPORTANT ORDER: Deploy your updated `build/web` to Netlify FIRST, then run
-- this script once in Supabase Dashboard -> SQL Editor -> Run.
--
-- Covers:
--   0. Ensure all expected columns & enum values exist (prevents 42703 errors)
--   1. Revoke anonymous access on base tables (blocks REST API scraping)
--   2. Tighten RLS & column grants on resale_listings, profiles, transfer_chats
--   3. Tighten Storage DELETE policies to each user's own {userId}/ folder
--   4. Create guest-safe public_resale_listings view (hides phone/map/seller_id
--      from unauthenticated anon requests at the database level)
--   5. Create secure delete_own_account() RPC for Apple/Google store compliance
-- ============================================================================

-- 0. Idempotent schema & enum guards
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_type WHERE typname = 'listing_status') THEN
    ALTER TYPE public.listing_status ADD VALUE IF NOT EXISTS 'listed';
    ALTER TYPE public.listing_status ADD VALUE IF NOT EXISTS 'sold';
  END IF;
END $$;

ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS discount_percentage INT NOT NULL DEFAULT 0;
ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS provider_phone TEXT NOT NULL DEFAULT '';
ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS description TEXT NOT NULL DEFAULT '';
ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS map_url TEXT NOT NULL DEFAULT '';
ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS image_urls TEXT[] NOT NULL DEFAULT '{}';

ALTER TABLE public.transfer_chats ADD COLUMN IF NOT EXISTS ad_id TEXT;
ALTER TABLE public.transfer_chats ADD COLUMN IF NOT EXISTS thread_id TEXT;
ALTER TABLE public.transfer_chats ADD COLUMN IF NOT EXISTS buyer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL;

-- 1. Lock down base table privileges (guests read ONLY through public_resale_listings)
REVOKE ALL ON TABLE public.resale_listings FROM anon;
REVOKE ALL ON TABLE public.profiles FROM anon;
REVOKE ALL ON TABLE public.transfer_chats FROM anon;

GRANT SELECT, INSERT, DELETE ON TABLE public.resale_listings TO authenticated;
GRANT UPDATE (
  title, category, location, event_date, original_price, deposit_paid,
  resale_price, discount_percentage, provider_name, provider_phone,
  description, image_url, image_urls, map_url, cancellation_reason, status
) ON TABLE public.resale_listings TO authenticated;

GRANT SELECT, INSERT ON TABLE public.profiles TO authenticated;
GRANT UPDATE (full_name, business_name, phone, avatar_url) ON TABLE public.profiles TO authenticated;

GRANT SELECT, INSERT, DELETE ON TABLE public.transfer_chats TO authenticated;

-- 2. Tighten resale_listings RLS policies
ALTER TABLE public.resale_listings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Active listings are viewable by all" ON public.resale_listings;
DROP POLICY IF EXISTS "Allow public read on listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Public can read listed listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Authenticated users read listings" ON public.resale_listings;
CREATE POLICY "Authenticated users read listings"
  ON public.resale_listings FOR SELECT TO authenticated
  USING (status::text = 'listed' OR seller_id = auth.uid());

DROP POLICY IF EXISTS "Allow public insert on listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Sellers can insert resale listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Sellers can create their own listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Sellers insert own listings" ON public.resale_listings;
CREATE POLICY "Sellers insert own listings"
  ON public.resale_listings FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = seller_id);

DROP POLICY IF EXISTS "Allow public update on listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Allow sellers to update own listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Sellers and assigned buyers can update listing status" ON public.resale_listings;
DROP POLICY IF EXISTS "Sellers can update their own listed listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Sellers update own listings" ON public.resale_listings;
CREATE POLICY "Sellers update own listings"
  ON public.resale_listings FOR UPDATE TO authenticated
  USING (auth.uid() = seller_id)
  WITH CHECK (auth.uid() = seller_id);

DROP POLICY IF EXISTS "Allow sellers to delete own listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Sellers can delete their own listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Sellers delete own listings" ON public.resale_listings;
CREATE POLICY "Sellers delete own listings"
  ON public.resale_listings FOR DELETE TO authenticated
  USING (auth.uid() = seller_id);

-- 3. Tighten profiles RLS policies (logged-in users can view seller names/avatars, edit own)
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public profiles are readable by everyone" ON public.profiles;
DROP POLICY IF EXISTS "Allow public read of profiles" ON public.profiles;
DROP POLICY IF EXISTS "Users can read their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Authenticated users can view profiles" ON public.profiles;
CREATE POLICY "Authenticated users can view profiles"
  ON public.profiles FOR SELECT TO authenticated
  USING (true);

DROP POLICY IF EXISTS "Allow public insert on profiles" ON public.profiles;
DROP POLICY IF EXISTS "Users can insert their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users insert own profile" ON public.profiles;
CREATE POLICY "Users insert own profile"
  ON public.profiles FOR INSERT TO authenticated
  WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Allow users to update own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users update own profile" ON public.profiles;
CREATE POLICY "Users update own profile"
  ON public.profiles FOR UPDATE TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- 4. Tighten transfer_chats RLS policies (remove old demo public policies)
ALTER TABLE public.transfer_chats ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public read on chats" ON public.transfer_chats;
DROP POLICY IF EXISTS "Allow public insert on chats" ON public.transfer_chats;
DROP POLICY IF EXISTS "Authenticated users can read transfer chats" ON public.transfer_chats;
DROP POLICY IF EXISTS "Users can send their own transfer chats" ON public.transfer_chats;
DROP POLICY IF EXISTS "Private 1-1 chat: buyer and seller only" ON public.transfer_chats;
DROP POLICY IF EXISTS "Authenticated users can send messages" ON public.transfer_chats;
DROP POLICY IF EXISTS "Participants read own chat threads" ON public.transfer_chats;
DROP POLICY IF EXISTS "Participants send own chat messages" ON public.transfer_chats;
DROP POLICY IF EXISTS "Participants delete own chat messages" ON public.transfer_chats;

CREATE POLICY "Participants read own chat threads"
  ON public.transfer_chats FOR SELECT TO authenticated
  USING (
    auth.uid() = sender_id
    OR auth.uid() = buyer_id
    OR EXISTS (
      SELECT 1 FROM public.resale_listings rl
      WHERE rl.seller_id = auth.uid()
        AND rl.id::text = transfer_chats.ad_id
    )
  );

CREATE POLICY "Participants send own chat messages"
  ON public.transfer_chats FOR INSERT TO authenticated
  WITH CHECK (
    auth.uid() = sender_id
    AND (
      buyer_id = auth.uid()
      OR EXISTS (
        SELECT 1 FROM public.resale_listings rl
        WHERE rl.seller_id = auth.uid()
          AND rl.id::text = transfer_chats.ad_id
      )
    )
  );

CREATE POLICY "Participants delete own chat messages"
  ON public.transfer_chats FOR DELETE TO authenticated
  USING (
    auth.uid() = sender_id
    OR auth.uid() = buyer_id
    OR EXISTS (
      SELECT 1 FROM public.resale_listings rl
      WHERE rl.seller_id = auth.uid()
        AND rl.id::text = transfer_chats.ad_id
    )
  );

-- 5. Tighten Storage DELETE policies to each user's own {userId}/ folder
DROP POLICY IF EXISTS "Allow authenticated delete of listing-images" ON storage.objects;
DROP POLICY IF EXISTS "Users delete own listing images" ON storage.objects;
CREATE POLICY "Users delete own listing images"
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id = 'listing-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users delete own avatars" ON storage.objects;
CREATE POLICY "Users delete own avatars"
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id = 'avatar-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

-- 6. Guest-safe read view
-- Runs with view-owner privileges (security_invoker = false) so anon can read
-- active listings ONLY through this view while direct table access on
-- public.resale_listings remains revoked for anon.
DROP VIEW IF EXISTS public.public_resale_listings;
CREATE VIEW public.public_resale_listings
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
  CASE WHEN auth.uid() IS NOT NULL THEN provider_name ELSE '' END AS provider_name,
  is_verified,
  image_url,
  image_urls,
  cancellation_reason,
  status,
  created_at,
  CASE WHEN auth.uid() IS NOT NULL THEN seller_id ELSE NULL END AS seller_id,
  CASE WHEN auth.uid() IS NOT NULL THEN provider_phone ELSE '' END AS provider_phone,
  description,
  CASE WHEN auth.uid() IS NOT NULL THEN map_url ELSE '' END AS map_url
FROM public.resale_listings
WHERE status::text = 'listed';

GRANT SELECT ON public.public_resale_listings TO anon, authenticated;

-- 7. In-app Account Deletion RPC (Apple Guideline 5.1.1(v) & Google Play Data Safety)
CREATE OR REPLACE FUNCTION public.delete_own_account()
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required to delete account.';
  END IF;

  -- Clean up legacy transactions rows if the table exists (prevents FK restrict errors)
  IF to_regclass('public.transactions') IS NOT NULL THEN
    EXECUTE
      'DELETE FROM public.transactions
       WHERE buyer_id = $1
          OR seller_id = $1
          OR listing_id IN (SELECT id FROM public.resale_listings WHERE seller_id = $1)'
      USING v_uid;
  END IF;

  -- Remove chats where user is sender, buyer, or owner of the listing
  DELETE FROM public.transfer_chats
  WHERE sender_id = v_uid
     OR buyer_id = v_uid
     OR ad_id IN (SELECT id::text FROM public.resale_listings WHERE seller_id = v_uid);

  -- Remove user's listings and profile
  DELETE FROM public.resale_listings WHERE seller_id = v_uid;
  DELETE FROM public.profiles WHERE id = v_uid;

  -- Permanently remove auth account
  DELETE FROM auth.users WHERE id = v_uid;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_own_account() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_own_account() TO authenticated;
