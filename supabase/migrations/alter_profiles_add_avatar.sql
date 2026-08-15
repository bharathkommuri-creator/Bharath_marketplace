-- Add avatar_url column if it does not exist (idempotent)
ALTER TABLE public.profiles ADD COLUMN IF NOT EXISTS avatar_url TEXT DEFAULT '';

-- The created_at column already exists per the schema.
-- No migration needed for created_at.

-- Create avatar-images storage bucket (run in Supabase Dashboard or CLI):
-- INSERT INTO storage.buckets (id, name, public) VALUES ('avatar-images', 'avatar-images', true) ON CONFLICT DO NOTHING;
-- CREATE POLICY "Users can upload their own avatar" ON storage.objects FOR INSERT WITH CHECK (bucket_id = 'avatar-images' AND (storage.foldername(name))[1] = auth.uid()::text);
-- CREATE POLICY "Avatar images are publicly readable" ON storage.objects FOR SELECT USING (bucket_id = 'avatar-images');
-- CREATE POLICY "Users can update their own avatar" ON storage.objects FOR UPDATE USING (bucket_id = 'avatar-images' AND (storage.foldername(name))[1] = auth.uid()::text);
