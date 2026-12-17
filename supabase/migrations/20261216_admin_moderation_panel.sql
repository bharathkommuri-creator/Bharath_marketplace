-- ============================================================================
-- ResaleHub Migration: Founder Moderation Panel (/admin)
-- Non-destructive & idempotent — safe to run in Supabase SQL Editor.
--
-- Schema findings this migration is based on:
--   * public.resale_listings.status is the ENUM listing_status
--     ('active','pending_transfer','sold','cancelled','listed'). The feed shows
--     status = 'listed'. Adding an enum value cannot be used in the same
--     transaction, so takedowns use a separate soft flag: is_removed.
--   * is_verified lives ONLY on public.resale_listings (not on profiles).
--   * public.listing_reports already has status TEXT DEFAULT 'open'.
--   * Removing is a soft flag, so transfer_chats ad_id history stays intact.
--
-- Covers:
--   1. profiles.is_admin + public.is_admin() + privilege-escalation guard.
--   2. Moderation columns on listing_reports and resale_listings; public view
--      and authenticated read policy hide removed listings.
--   3. Admin-only RPCs (SECURITY DEFINER, strict is_admin() check).
--
-- AFTER RUNNING: make yourself admin once, from the SQL Editor:
--   UPDATE public.profiles SET is_admin = true WHERE email = 'YOUR_EMAIL';
-- ============================================================================

-- 1. Admin flag + helper -----------------------------------------------------
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS is_admin BOOLEAN NOT NULL DEFAULT false;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = (SELECT auth.uid()) AND is_admin = true
  );
$$;

REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;

-- Guard: API users (role 'authenticated') can never set/change is_admin
-- unless they are already admin. SQL Editor / service role are unaffected.
CREATE OR REPLACE FUNCTION public.prevent_profile_privilege_escalation()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.role() = 'authenticated' AND NOT public.is_admin() THEN
    IF TG_OP = 'INSERT' THEN
      IF COALESCE(NEW.is_admin, false) THEN
        RAISE EXCEPTION 'Unauthorized modification of protected profile fields';
      END IF;
    ELSIF NEW.is_admin IS DISTINCT FROM OLD.is_admin THEN
      RAISE EXCEPTION 'Unauthorized modification of protected profile fields';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_prevent_profile_privilege_escalation ON public.profiles;
CREATE TRIGGER trg_prevent_profile_privilege_escalation
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.prevent_profile_privilege_escalation();

-- 2. Moderation columns ------------------------------------------------------
ALTER TABLE public.listing_reports ADD COLUMN IF NOT EXISTS status TEXT NOT NULL DEFAULT 'open';
ALTER TABLE public.listing_reports ADD COLUMN IF NOT EXISTS admin_notes TEXT;
ALTER TABLE public.listing_reports ADD COLUMN IF NOT EXISTS reviewed_by UUID REFERENCES auth.users(id) ON DELETE SET NULL;
ALTER TABLE public.listing_reports ADD COLUMN IF NOT EXISTS reviewed_at TIMESTAMPTZ;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint
    WHERE conname = 'listing_reports_status_check'
      AND conrelid = 'public.listing_reports'::regclass
  ) THEN
    ALTER TABLE public.listing_reports
      ADD CONSTRAINT listing_reports_status_check
      CHECK (status IN ('open', 'resolved', 'dismissed'));
  END IF;
END $$;

CREATE INDEX IF NOT EXISTS idx_listing_reports_status_created
  ON public.listing_reports(status, created_at DESC);

ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS is_removed BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS removed_reason TEXT;
ALTER TABLE public.resale_listings ADD COLUMN IF NOT EXISTS removed_at TIMESTAMPTZ;

-- Reports RLS: users keep insert + own-read; admins read/update everything.
ALTER TABLE public.listing_reports ENABLE ROW LEVEL SECURITY;
GRANT UPDATE (status, admin_notes, reviewed_by, reviewed_at)
  ON TABLE public.listing_reports TO authenticated;

DROP POLICY IF EXISTS "Admins view all listing reports" ON public.listing_reports;
CREATE POLICY "Admins view all listing reports"
  ON public.listing_reports FOR SELECT TO authenticated
  USING ((SELECT public.is_admin()));

DROP POLICY IF EXISTS "Admins update listing reports" ON public.listing_reports;
CREATE POLICY "Admins update listing reports"
  ON public.listing_reports FOR UPDATE TO authenticated
  USING ((SELECT public.is_admin()))
  WITH CHECK ((SELECT public.is_admin()));

-- Hide removed listings from logged-in feed reads (sellers still see their own
-- in My Ads; admins can read everything for preview).
DROP POLICY IF EXISTS "Authenticated users read listings" ON public.resale_listings;
CREATE POLICY "Authenticated users read listings"
  ON public.resale_listings FOR SELECT TO authenticated
  USING (
    (status::text = 'listed' AND is_removed = false)
    OR seller_id = (SELECT auth.uid())
    OR (SELECT public.is_admin())
  );

-- Guest-safe view: identical columns/order/masking, plus removed filter.
CREATE OR REPLACE VIEW public.public_resale_listings
WITH (security_invoker = false) AS
SELECT
  id,
  title,
  category,
  location,
  event_date,
  original_price,
  deposit_paid,
  resale_price,
  discount_percentage,
  CASE WHEN auth.uid() IS NOT NULL THEN provider_name ELSE '' END AS provider_name,
  is_verified,
  image_url,
  image_urls,
  cancellation_reason,
  status,
  created_at,
  CASE WHEN auth.uid() IS NOT NULL THEN seller_id ELSE NULL END AS seller_id,
  CASE WHEN auth.uid() IS NOT NULL THEN provider_phone ELSE '' END AS provider_phone,
  description,
  CASE WHEN auth.uid() IS NOT NULL THEN map_url ELSE '' END AS map_url
FROM public.resale_listings
WHERE status::text = 'listed'
  AND is_removed = false;

GRANT SELECT ON public.public_resale_listings TO anon, authenticated;

-- 3. Admin RPCs --------------------------------------------------------------
DROP FUNCTION IF EXISTS public.admin_get_reports(TEXT);
CREATE FUNCTION public.admin_get_reports(p_status TEXT DEFAULT 'open')
RETURNS TABLE (
  report_id UUID,
  listing_id UUID,
  listing_title TEXT,
  listing_location TEXT,
  resale_price NUMERIC,
  event_date TIMESTAMPTZ,
  seller_id UUID,
  seller_name TEXT,
  is_removed BOOLEAN,
  is_verified BOOLEAN,
  reporter_name TEXT,
  reason TEXT,
  details TEXT,
  report_status TEXT,
  admin_notes TEXT,
  created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  RETURN QUERY
  SELECT
    r.id, l.id, l.title::text, l.location::text, l.resale_price, l.event_date,
    l.seller_id, COALESCE(sp.full_name, 'Unknown')::text,
    l.is_removed, l.is_verified,
    COALESCE(rp.full_name, 'Unknown')::text,
    r.reason::text, r.details::text, r.status::text, r.admin_notes::text,
    r.created_at
  FROM public.listing_reports r
  JOIN public.resale_listings l ON l.id = r.listing_id
  LEFT JOIN public.profiles sp ON sp.id = l.seller_id
  LEFT JOIN public.profiles rp ON rp.id = r.reporter_id
  WHERE (p_status IS NULL OR p_status = '' OR r.status = p_status)
  ORDER BY r.created_at DESC
  LIMIT 200;
END;
$$;

DROP FUNCTION IF EXISTS public.admin_moderate_report(UUID, TEXT, TEXT);
CREATE FUNCTION public.admin_moderate_report(
  p_report_id UUID,
  p_action TEXT,
  p_admin_notes TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_listing_id UUID;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  SELECT listing_id INTO v_listing_id
  FROM public.listing_reports WHERE id = p_report_id;
  IF v_listing_id IS NULL THEN
    RAISE EXCEPTION 'Report not found';
  END IF;

  IF p_action = 'dismiss' THEN
    UPDATE public.listing_reports
    SET status = 'dismissed', reviewed_by = auth.uid(),
        reviewed_at = now(), admin_notes = p_admin_notes
    WHERE id = p_report_id;

  ELSIF p_action = 'resolve' THEN
    UPDATE public.listing_reports
    SET status = 'resolved', reviewed_by = auth.uid(),
        reviewed_at = now(), admin_notes = p_admin_notes
    WHERE id = p_report_id;

  ELSIF p_action = 'takedown' THEN
    UPDATE public.resale_listings
    SET is_removed = true,
        removed_reason = COALESCE(NULLIF(btrim(p_admin_notes), ''), 'Removed after report review'),
        removed_at = now()
    WHERE id = v_listing_id;

    UPDATE public.listing_reports
    SET status = 'resolved', reviewed_by = auth.uid(),
        reviewed_at = now(), admin_notes = p_admin_notes
    WHERE listing_id = v_listing_id AND status = 'open';

  ELSE
    RAISE EXCEPTION 'Unknown moderation action: %', p_action;
  END IF;
END;
$$;

DROP FUNCTION IF EXISTS public.admin_get_listings(TEXT, BOOLEAN);
CREATE FUNCTION public.admin_get_listings(
  p_search TEXT DEFAULT '',
  p_only_removed BOOLEAN DEFAULT false
)
RETURNS TABLE (
  listing_id UUID,
  title TEXT,
  location TEXT,
  event_date TIMESTAMPTZ,
  resale_price NUMERIC,
  seller_id UUID,
  seller_name TEXT,
  is_verified BOOLEAN,
  is_removed BOOLEAN,
  removed_reason TEXT,
  open_report_count INTEGER,
  created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;

  RETURN QUERY
  SELECT
    l.id, l.title::text, l.location::text, l.event_date, l.resale_price,
    l.seller_id, COALESCE(sp.full_name, 'Unknown')::text,
    l.is_verified, l.is_removed, l.removed_reason::text,
    (SELECT COUNT(*)::integer FROM public.listing_reports r
      WHERE r.listing_id = l.id AND r.status = 'open'),
    l.created_at
  FROM public.resale_listings l
  LEFT JOIN public.profiles sp ON sp.id = l.seller_id
  WHERE (NOT p_only_removed OR l.is_removed)
    AND (
      COALESCE(btrim(p_search), '') = ''
      OR l.title ILIKE '%' || btrim(p_search) || '%'
      OR l.location ILIKE '%' || btrim(p_search) || '%'
      OR sp.full_name ILIKE '%' || btrim(p_search) || '%'
    )
  ORDER BY l.created_at DESC
  LIMIT 100;
END;
$$;

DROP FUNCTION IF EXISTS public.admin_toggle_verified(UUID, BOOLEAN);
CREATE FUNCTION public.admin_toggle_verified(
  p_target_id UUID,
  p_is_verified BOOLEAN
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;
  -- is_verified exists only on resale_listings
  UPDATE public.resale_listings
  SET is_verified = p_is_verified
  WHERE id = p_target_id;
END;
$$;

DROP FUNCTION IF EXISTS public.admin_set_listing_removed(UUID, BOOLEAN, TEXT);
CREATE FUNCTION public.admin_set_listing_removed(
  p_listing_id UUID,
  p_removed BOOLEAN,
  p_reason TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Admin privileges required';
  END IF;
  UPDATE public.resale_listings
  SET is_removed = p_removed,
      removed_reason = CASE WHEN p_removed
        THEN COALESCE(NULLIF(btrim(p_reason), ''), 'Removed by moderator')
        ELSE NULL END,
      removed_at = CASE WHEN p_removed THEN now() ELSE NULL END
  WHERE id = p_listing_id;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_get_reports(TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_reports(TEXT) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_moderate_report(UUID, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_moderate_report(UUID, TEXT, TEXT) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_get_listings(TEXT, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_get_listings(TEXT, BOOLEAN) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_toggle_verified(UUID, BOOLEAN) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_toggle_verified(UUID, BOOLEAN) TO authenticated;
REVOKE ALL ON FUNCTION public.admin_set_listing_removed(UUID, BOOLEAN, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_listing_removed(UUID, BOOLEAN, TEXT) TO authenticated;
