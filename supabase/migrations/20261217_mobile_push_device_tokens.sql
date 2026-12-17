-- ============================================================================
-- ResaleHub Migration: Mobile Push Notification Device Tokens (FCM HTTP v1)
-- Non-destructive & idempotent — safe to run in Supabase SQL Editor.
--
-- Covers:
--   1. public.user_device_tokens table (cascades cleanly on Delete Account)
--      with (user_id, notifications_enabled) lookup index and own-row RLS.
--   2. Narrow SECURITY DEFINER RPCs:
--      - public.upsert_device_token(p_fcm_token, p_platform, p_notifications_enabled)
--        Safely reassigns a physical phone's FCM token when switching accounts
--        without hitting cross-user RLS conflicts.
--      - public.remove_device_token(p_fcm_token)
--        Detaches the device token on sign-out so logged-out phones never
--        receive private chat pushes.
--      - public.set_push_notifications_enabled(p_enabled)
--        Syncs the My Account notification mute switch to OS push delivery.
-- ============================================================================

-- 1. Device Tokens Table
CREATE TABLE IF NOT EXISTS public.user_device_tokens (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  fcm_token TEXT NOT NULL UNIQUE,
  platform TEXT NOT NULL CHECK (platform IN ('android', 'ios')),
  notifications_enabled BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_user_device_tokens_user_enabled
  ON public.user_device_tokens(user_id, notifications_enabled);

ALTER TABLE public.user_device_tokens ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.user_device_tokens FROM PUBLIC, anon;
GRANT SELECT, UPDATE, DELETE ON TABLE public.user_device_tokens TO authenticated;

DROP POLICY IF EXISTS "Users read own device tokens" ON public.user_device_tokens;
CREATE POLICY "Users read own device tokens"
  ON public.user_device_tokens
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users update own device tokens" ON public.user_device_tokens;
CREATE POLICY "Users update own device tokens"
  ON public.user_device_tokens
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users delete own device tokens" ON public.user_device_tokens;
CREATE POLICY "Users delete own device tokens"
  ON public.user_device_tokens
  FOR DELETE
  TO authenticated
  USING (auth.uid() = user_id);

-- 2. RPC: Upsert / Reassign Device Token on Sign-In or Token Refresh
CREATE OR REPLACE FUNCTION public.upsert_device_token(
  p_fcm_token TEXT,
  p_platform TEXT,
  p_notifications_enabled BOOLEAN DEFAULT true
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_token TEXT := NULLIF(btrim(COALESCE(p_fcm_token, '')), '');
  v_platform TEXT := lower(btrim(COALESCE(p_platform, '')));
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Authentication required';
  END IF;

  IF v_token IS NULL THEN
    RETURN;
  END IF;

  IF v_platform NOT IN ('android', 'ios') THEN
    RAISE EXCEPTION 'Unsupported push platform: %', v_platform;
  END IF;

  INSERT INTO public.user_device_tokens (
    user_id,
    fcm_token,
    platform,
    notifications_enabled,
    updated_at
  ) VALUES (
    v_uid,
    v_token,
    v_platform,
    COALESCE(p_notifications_enabled, true),
    now()
  )
  ON CONFLICT (fcm_token) DO UPDATE
    SET user_id = v_uid,
        platform = EXCLUDED.platform,
        notifications_enabled = EXCLUDED.notifications_enabled,
        updated_at = now();
END;
$$;

-- 3. RPC: Remove Device Token on Sign-Out
CREATE OR REPLACE FUNCTION public.remove_device_token(p_fcm_token TEXT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_token TEXT := NULLIF(btrim(COALESCE(p_fcm_token, '')), '');
BEGIN
  IF v_uid IS NULL OR v_token IS NULL THEN
    RETURN;
  END IF;

  DELETE FROM public.user_device_tokens
  WHERE fcm_token = v_token
    AND user_id = v_uid;
END;
$$;

-- 4. RPC: Sync Notification Mute Toggle Across User's Registered Devices
CREATE OR REPLACE FUNCTION public.set_push_notifications_enabled(p_enabled BOOLEAN)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid UUID := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RETURN;
  END IF;

  UPDATE public.user_device_tokens
  SET notifications_enabled = COALESCE(p_enabled, true),
      updated_at = now()
  WHERE user_id = v_uid;
END;
$$;

REVOKE ALL ON FUNCTION public.upsert_device_token(TEXT, TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.upsert_device_token(TEXT, TEXT, BOOLEAN) TO authenticated;

REVOKE ALL ON FUNCTION public.remove_device_token(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.remove_device_token(TEXT) TO authenticated;

REVOKE ALL ON FUNCTION public.set_push_notifications_enabled(BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_push_notifications_enabled(BOOLEAN) TO authenticated;
