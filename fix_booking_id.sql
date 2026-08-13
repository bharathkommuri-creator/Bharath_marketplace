-- Relax booking_id constraint on existing table
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns 
        WHERE table_schema = 'public' AND table_name = 'resale_listings' AND column_name = 'booking_id'
    ) THEN
        ALTER TABLE public.resale_listings ALTER COLUMN booking_id DROP NOT NULL;
    END IF;
END $$;
