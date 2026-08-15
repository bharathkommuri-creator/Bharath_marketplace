-- Add provider_phone and description columns to public.resale_listings if they do not exist
ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS provider_phone TEXT DEFAULT '';
ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS description TEXT DEFAULT '';
