-- Add map_url column to public.resale_listings if it does not exist
ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS map_url TEXT DEFAULT '';
