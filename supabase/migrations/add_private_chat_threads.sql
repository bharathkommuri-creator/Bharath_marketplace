-- ====================================================================
-- Private Buyer-Seller Direct Messaging
-- Adds thread_id and buyer_id to scope messages to private pairs
-- Run this in Supabase Dashboard → SQL Editor
-- ====================================================================

-- 1. Add thread_id column: format = "{ad_id}_{buyerId}"
ALTER TABLE public.transfer_chats
  ADD COLUMN IF NOT EXISTS thread_id TEXT;

-- 2. Add buyer_id column (nullable UUID) for RLS filtering
ALTER TABLE public.transfer_chats
  ADD COLUMN IF NOT EXISTS buyer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL;

-- 3. Indexes for fast lookups
CREATE INDEX IF NOT EXISTS idx_transfer_chats_thread_id ON public.transfer_chats(thread_id);
CREATE INDEX IF NOT EXISTS idx_transfer_chats_buyer_id ON public.transfer_chats(buyer_id);

-- 4. Drop old 3-party RLS policy
DROP POLICY IF EXISTS "3-Party chat access control" ON public.transfer_chats;
DROP POLICY IF EXISTS "Private chat access control" ON public.transfer_chats;
DROP POLICY IF EXISTS "Private chat: participants only" ON public.transfer_chats;
DROP POLICY IF EXISTS "Allow insert for auth users on transfer_chats" ON public.transfer_chats;
DROP POLICY IF EXISTS "Allow select for chat participants" ON public.transfer_chats;
DROP POLICY IF EXISTS "Allow all for authenticated" ON public.transfer_chats;

-- 5. New private RLS: Only the buyer and the seller of the listing can access a thread
CREATE POLICY "Private 1-1 chat: buyer and seller only" ON public.transfer_chats
  FOR ALL USING (
    -- Sender can always see their own messages
    auth.uid() = sender_id
    -- Buyer in this thread can see all messages in it
    OR auth.uid() = buyer_id
    -- Seller of the listing can see all messages for their listings
    OR EXISTS (
      SELECT 1 FROM public.resale_listings rl
      WHERE rl.seller_id = auth.uid()
        AND (
          rl.id::text = transfer_chats.ad_id
          OR rl.id = transfer_chats.listing_id
        )
    )
  );

-- 6. Separate INSERT policy (ensures anyone authenticated can start a conversation)
CREATE POLICY "Authenticated users can send messages" ON public.transfer_chats
  FOR INSERT WITH CHECK (
    auth.uid() = sender_id
    AND (
      buyer_id = auth.uid()
      OR EXISTS (
        SELECT 1 FROM public.resale_listings rl
        WHERE rl.seller_id = auth.uid()
          AND (
            rl.id::text = transfer_chats.ad_id
            OR rl.id = transfer_chats.listing_id
          )
      )
    )
  );
