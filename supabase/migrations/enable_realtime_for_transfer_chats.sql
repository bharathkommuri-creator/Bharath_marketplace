-- ====================================================================
-- Enable Supabase Realtime for transfer_chats table
--
-- This enables PostgreSQL logical replication so that Supabase can broadcast
-- new chat messages in real time to connected mobile & web clients.
--
-- Run this in Supabase Dashboard → SQL Editor → New Query → Run
-- ====================================================================

-- 1. Ensure table is added to supabase_realtime publication
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_publication_tables 
        WHERE pubname = 'supabase_realtime' 
          AND schemaname = 'public' 
          AND tablename = 'transfer_chats'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.transfer_chats;
    END IF;
END $$;

-- 2. Set replica identity to FULL so that all row columns (thread_id, sender_name, message, etc.)
-- are included in real-time payloads.
ALTER TABLE public.transfer_chats REPLICA IDENTITY FULL;

-- 3. Verify publication status
SELECT * FROM pg_publication_tables WHERE pubname = 'supabase_realtime';
