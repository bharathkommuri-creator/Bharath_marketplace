-- ============================================================================
-- ResaleHub Production Readiness Migration: Profile Phone & Listing Reports
-- Non-destructive & idempotent — safe to run in Supabase SQL Editor.
--
-- Covers:
--   1. Ensure public.profiles.phone exists and update public.handle_new_user()
--      so raw_user_meta_data->>'phone' is persisted on sign-up.
--   2. Create public.listing_reports with ON DELETE CASCADE (compatible with
--      public.delete_own_account()) and strict authenticated-only RLS.
-- ============================================================================

-- 1. Profile Phone Column & Sign-Up Trigger Update
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS phone TEXT;

GRANT UPDATE (full_name, business_name, phone, avatar_url)
  ON TABLE public.profiles TO authenticated;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, full_name, phone, role)
  VALUES (
    NEW.id,
    NEW.email,
    COALESCE(
      NULLIF(btrim(NEW.raw_user_meta_data->>'full_name'), ''),
      split_part(NEW.email, '@', 1)
    ),
    NULLIF(btrim(NEW.raw_user_meta_data->>'phone'), ''),
    'buyer'
  )
  ON CONFLICT (id) DO UPDATE
    SET phone = COALESCE(public.profiles.phone, EXCLUDED.phone);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE PROCEDURE public.handle_new_user();

-- 2. In-App Listing Reports Table (Apple Guideline 1.2 & Google Play UGC)
-- Note: ON DELETE CASCADE on both listing_id and reporter_id ensures
-- public.delete_own_account() cleanly deletes users who have submitted or
-- received listing reports without foreign-key constraint errors.
CREATE TABLE IF NOT EXISTS public.listing_reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  listing_id UUID NOT NULL REFERENCES public.resale_listings(id) ON DELETE CASCADE,
  reporter_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  reason TEXT NOT NULL,
  details TEXT,
  status TEXT NOT NULL DEFAULT 'open',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (listing_id, reporter_id)
);

CREATE INDEX IF NOT EXISTS idx_listing_reports_listing_id
  ON public.listing_reports(listing_id);

CREATE INDEX IF NOT EXISTS idx_listing_reports_reporter_id
  ON public.listing_reports(reporter_id);

ALTER TABLE public.listing_reports ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.listing_reports FROM PUBLIC, anon;
GRANT SELECT, INSERT ON TABLE public.listing_reports TO authenticated;

DROP POLICY IF EXISTS "Users insert own listing reports" ON public.listing_reports;
CREATE POLICY "Users insert own listing reports"
  ON public.listing_reports
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = reporter_id);

DROP POLICY IF EXISTS "Users view own listing reports" ON public.listing_reports;
CREATE POLICY "Users view own listing reports"
  ON public.listing_reports
  FOR SELECT
  TO authenticated
  USING (auth.uid() = reporter_id);
