-- ============================================================
-- FIX LISTINGS INSERT RLS POLICY (Run in Supabase SQL Editor)
-- Allows authenticated users to create listings matching their seller_id
-- ============================================================

DROP POLICY IF EXISTS "Sellers can create their own listings" ON public.resale_listings;

CREATE POLICY "Sellers can create their own listings" ON public.resale_listings
    FOR INSERT TO authenticated
    WITH CHECK (seller_id = auth.uid());
