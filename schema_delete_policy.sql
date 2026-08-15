-- ============================================================
-- SUPABASE RLS DELETE POLICIES (Run in Supabase SQL Editor)
-- Allows authenticated sellers to delete their own listings & images
-- ============================================================

-- 1. Resale Listings Delete Policy
DROP POLICY IF EXISTS "Sellers can delete their own listings" ON public.resale_listings;
CREATE POLICY "Sellers can delete their own listings" ON public.resale_listings
    FOR DELETE TO authenticated
    USING (seller_id = auth.uid());

-- 2. Storage Image Delete Policy
DROP POLICY IF EXISTS "Allow authenticated delete of listing-images" ON storage.objects;
CREATE POLICY "Allow authenticated delete of listing-images" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'listing-images');
