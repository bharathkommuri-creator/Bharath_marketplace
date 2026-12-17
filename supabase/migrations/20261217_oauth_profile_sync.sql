-- ============================================================================
-- ResaleHub Migration: OAuth (Google / Apple) profile sync
-- Non-destructive & idempotent — safe to run in Supabase SQL Editor.
--
-- Why: the existing handle_new_user() (20261213_profile_phone_and_listing_reports)
-- only reads raw_user_meta_data->>'full_name'. Google sends 'full_name'/'name'
-- plus 'avatar_url'/'picture'; Apple sends little or nothing (and its email can
-- be a private relay or even missing). This keeps the phone logic from the
-- previous migration and adds name/avatar fallbacks.
--
-- Notes:
--   * public.profiles.phone is nullable -> OAuth users simply have no phone yet
--     (they can add it via My Account -> Edit Profile).
--   * profiles.email is NOT NULL UNIQUE, so a placeholder is used if a provider
--     returns no email at all.
--   * RLS policies and the prevent_profile_privilege_escalation trigger are
--     untouched (that trigger allows inserts where is_admin = false).
-- ============================================================================

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS avatar_url TEXT DEFAULT '';

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_email TEXT := NULLIF(btrim(COALESCE(NEW.email, '')), '');
  v_name TEXT;
  v_avatar TEXT;
BEGIN
  v_name := COALESCE(
    NULLIF(btrim(NEW.raw_user_meta_data->>'full_name'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data->>'name'), ''),
    NULLIF(split_part(COALESCE(v_email, ''), '@', 1), ''),
    'ResaleHub Member'
  );

  v_avatar := COALESCE(
    NULLIF(btrim(NEW.raw_user_meta_data->>'avatar_url'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data->>'picture'), '')
  );

  INSERT INTO public.profiles (id, email, full_name, phone, avatar_url, role)
  VALUES (
    NEW.id,
    COALESCE(v_email, NEW.id::text || '@users.noemail.resalehub.in'),
    v_name,
    NULLIF(btrim(NEW.raw_user_meta_data->>'phone'), ''),
    v_avatar,
    'buyer'
  )
  ON CONFLICT (id) DO UPDATE
    SET phone = COALESCE(public.profiles.phone, EXCLUDED.phone),
        avatar_url = COALESCE(
          NULLIF(public.profiles.avatar_url, ''),
          EXCLUDED.avatar_url
        );

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE PROCEDURE public.handle_new_user();
