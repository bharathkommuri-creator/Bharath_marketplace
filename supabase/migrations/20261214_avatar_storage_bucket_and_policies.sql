-- ============================================================================
-- ResaleHub Avatar Storage Setup & Hardening (Non-Destructive & Idempotent)
-- Safe to run in Supabase Dashboard -> SQL Editor -> Run.
--
-- Covers:
--   1. Ensure public.profiles.avatar_url column & UPDATE grant exist
--   2. Create public `avatar-images` bucket with 1 MB file cap & image MIME whitelist
--   3. Configure SELECT, INSERT, UPDATE (required for upsert), and DELETE RLS
--      policies scoped strictly to each user's `{userId}/` folder
-- ============================================================================

-- 1. Ensure avatar_url column & column-level UPDATE grant exist on profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS avatar_url TEXT DEFAULT '';

GRANT UPDATE (full_name, business_name, phone, avatar_url)
  ON TABLE public.profiles TO authenticated;

-- 2. Create / ensure public `avatar-images` Storage bucket
INSERT INTO storage.buckets (id, name, public)
VALUES ('avatar-images', 'avatar-images', true)
ON CONFLICT (id) DO UPDATE
  SET public = true;

DO $$
BEGIN
  UPDATE storage.buckets
  SET file_size_limit = 1048576, -- 1 MB server cap (client shrinks to ~15-35 KB)
      allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp']
  WHERE id = 'avatar-images';
EXCEPTION
  WHEN undefined_column THEN
    NULL;
END $$;

-- 3. RLS Policies on storage.objects for `avatar-images`
DROP POLICY IF EXISTS "Avatar images are publicly readable" ON storage.objects;
CREATE POLICY "Avatar images are publicly readable"
  ON storage.objects
  FOR SELECT
  USING (bucket_id = 'avatar-images');

DROP POLICY IF EXISTS "Users can upload their own avatar" ON storage.objects;
DROP POLICY IF EXISTS "Users upload own avatars" ON storage.objects;
CREATE POLICY "Users upload own avatars"
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'avatar-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users can update their own avatar" ON storage.objects;
DROP POLICY IF EXISTS "Users update own avatars" ON storage.objects;
CREATE POLICY "Users update own avatars"
  ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'avatar-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'avatar-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

DROP POLICY IF EXISTS "Users delete own avatars" ON storage.objects;
CREATE POLICY "Users delete own avatars"
  ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'avatar-images'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );
