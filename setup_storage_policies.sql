-- ============================================================
-- STORAGE RLS POLICIES (Run in Supabase SQL Editor)
-- Grants permission to upload & view listing photos
-- ============================================================

-- Drop old policies if they exist
DROP POLICY IF EXISTS "Allow authenticated upload to listing-images" ON storage.objects;
DROP POLICY IF EXISTS "Allow public read of listing-images" ON storage.objects;

-- Enable upload for authenticated users
CREATE POLICY "Allow authenticated upload to listing-images"
ON storage.objects FOR INSERT TO authenticated
WITH CHECK (bucket_id = 'listing-images');

-- Enable public read for all visitors
CREATE POLICY "Allow public read of listing-images"
ON storage.objects FOR SELECT TO public, anon, authenticated
USING (bucket_id = 'listing-images');
