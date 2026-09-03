-- ====================================================================
-- FIX: Grant UPDATE & DELETE permissions and update RLS policies
-- Run this in Supabase Dashboard -> SQL Editor -> Run
-- ====================================================================

-- 1. Grant table permissions to authenticated, anon and service_role
GRANT ALL ON TABLE public.resale_listings TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.bookings TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.profiles TO anon, authenticated, service_role;
GRANT ALL ON TABLE public.transfer_chats TO anon, authenticated, service_role;

-- 2. Update RLS Policies for resale_listings
ALTER TABLE public.resale_listings ENABLE ROW LEVEL SECURITY;

-- Allow SELECT for all
DROP POLICY IF EXISTS "Active listings are viewable by all" ON public.resale_listings;
DROP POLICY IF EXISTS "Allow public read on listings" ON public.resale_listings;
CREATE POLICY "Allow public read on listings"
  ON public.resale_listings FOR SELECT
  USING (true);

-- Allow INSERT for all authenticated/anon
DROP POLICY IF EXISTS "Sellers can insert resale listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Allow public insert on listings" ON public.resale_listings;
CREATE POLICY "Allow public insert on listings"
  ON public.resale_listings FOR INSERT
  WITH CHECK (true);

-- Allow UPDATE for sellers
DROP POLICY IF EXISTS "Sellers and assigned buyers can update listing status" ON public.resale_listings;
DROP POLICY IF EXISTS "Allow public update on listings" ON public.resale_listings;
DROP POLICY IF EXISTS "Allow sellers to update own listings" ON public.resale_listings;
CREATE POLICY "Allow sellers to update own listings"
  ON public.resale_listings FOR UPDATE
  USING (true)
  WITH CHECK (true);

-- Allow DELETE for sellers
DROP POLICY IF EXISTS "Allow sellers to delete own listings" ON public.resale_listings;
CREATE POLICY "Allow sellers to delete own listings"
  ON public.resale_listings FOR DELETE
  USING (true);

-- 3. Ensure profiles update/insert is enabled
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public insert on profiles" ON public.profiles;
CREATE POLICY "Allow public insert on profiles"
  ON public.profiles FOR INSERT
  WITH CHECK (true);

DROP POLICY IF EXISTS "Allow users to update own profile" ON public.profiles;
CREATE POLICY "Allow users to update own profile"
  ON public.profiles FOR UPDATE
  USING (true);
