-- ============================================================
-- DROP LEGACY BOOKING_ID FOREIGN KEY & NOT NULL CONSTRAINTS
-- Run in Supabase SQL Editor
-- ============================================================

ALTER TABLE public.resale_listings DROP CONSTRAINT IF EXISTS resale_listings_booking_id_fkey;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' AND table_name = 'resale_listings' AND column_name = 'booking_id'
    ) THEN
        ALTER TABLE public.resale_listings ALTER COLUMN booking_id DROP NOT NULL;
    END IF;
END $$;
