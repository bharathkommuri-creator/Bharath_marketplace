-- ============================================================================
-- ResaleHub UGC Safety Migration: Block User & Server-Side Chat Prevention
-- Apple App Store Guideline 1.2 & Google Play UGC Compliance
-- Non-destructive & idempotent — safe to run in Supabase SQL Editor.
--
-- Covers:
--   1. Create public.user_blocks with ON DELETE CASCADE, UNIQUE, self-block
--      CHECK constraint, and indexes on blocker_id & blocked_id.
--   2. Enable strict RLS on public.user_blocks (blocker-only SELECT/INSERT/DELETE
--      so blocked users cannot query who blocked them).
--   3. Create SECURITY DEFINER helper public.is_blocked_between(user_a, user_b).
--   4. Update public.transfer_chats INSERT policy to prevent message/thread
--      creation when either participant has blocked the other, while preserving
--      existing SELECT/DELETE policies and guest public_resale_listings access.
-- ============================================================================

-- 1. Table: public.user_blocks
CREATE TABLE IF NOT EXISTS public.user_blocks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  blocker_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  blocked_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT user_blocks_unique_pair UNIQUE (blocker_id, blocked_id),
  CONSTRAINT user_blocks_no_self_block CHECK (blocker_id <> blocked_id)
);

CREATE INDEX IF NOT EXISTS idx_user_blocks_blocker_id
  ON public.user_blocks(blocker_id);

CREATE INDEX IF NOT EXISTS idx_user_blocks_blocked_id
  ON public.user_blocks(blocked_id);

-- 2. Row-Level Security on public.user_blocks
ALTER TABLE public.user_blocks ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.user_blocks FROM PUBLIC, anon;
GRANT SELECT, INSERT, DELETE ON TABLE public.user_blocks TO authenticated;

DROP POLICY IF EXISTS "Users view own blocks" ON public.user_blocks;
CREATE POLICY "Users view own blocks"
  ON public.user_blocks
  FOR SELECT
  TO authenticated
  USING (auth.uid() = blocker_id);

DROP POLICY IF EXISTS "Users insert own blocks" ON public.user_blocks;
CREATE POLICY "Users insert own blocks"
  ON public.user_blocks
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = blocker_id AND blocker_id <> blocked_id);

DROP POLICY IF EXISTS "Users delete own blocks" ON public.user_blocks;
CREATE POLICY "Users delete own blocks"
  ON public.user_blocks
  FOR DELETE
  TO authenticated
  USING (auth.uid() = blocker_id);

-- 3. Server-Side Block Helper Function (SECURITY DEFINER)
CREATE OR REPLACE FUNCTION public.is_blocked_between(user_a UUID, user_b UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT CASE
    WHEN user_a IS NULL OR user_b IS NULL THEN false
    ELSE EXISTS (
      SELECT 1
      FROM public.user_blocks
      WHERE (blocker_id = user_a AND blocked_id = user_b)
         OR (blocker_id = user_b AND blocked_id = user_a)
    )
  END;
$$;

REVOKE ALL ON FUNCTION public.is_blocked_between(UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.is_blocked_between(UUID, UUID) TO authenticated;

-- 4. Enforce Server-Side Chat Prevention on public.transfer_chats INSERT
-- Preserves existing SELECT & DELETE policies on public.transfer_chats and
-- leaves public.public_resale_listings guest (anon) access untouched.
DROP POLICY IF EXISTS "Participants send own chat messages" ON public.transfer_chats;
CREATE POLICY "Participants send own chat messages"
  ON public.transfer_chats
  FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = sender_id
    AND (
      -- Buyer sending a message on a listing (blocked in neither direction)
      (
        buyer_id = auth.uid()
        AND NOT EXISTS (
          SELECT 1
          FROM public.resale_listings rl
          WHERE rl.id::text = transfer_chats.ad_id
            AND public.is_blocked_between(auth.uid(), rl.seller_id)
        )
      )
      OR
      -- Listing seller replying to buyer (blocked in neither direction)
      (
        EXISTS (
          SELECT 1
          FROM public.resale_listings rl
          WHERE rl.seller_id = auth.uid()
            AND rl.id::text = transfer_chats.ad_id
        )
        AND (
          buyer_id IS NULL
          OR NOT public.is_blocked_between(auth.uid(), buyer_id)
        )
        AND NOT public.is_blocked_between(
          auth.uid(),
          CASE
            WHEN split_part(COALESCE(transfer_chats.thread_id, ''), '_', 2) ~*
                 '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
            THEN split_part(transfer_chats.thread_id, '_', 2)::uuid
            ELSE NULL
          END
        )
      )
    )
  );
