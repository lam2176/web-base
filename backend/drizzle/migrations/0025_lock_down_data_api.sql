-- Migration: Lock down Supabase's public Data API (PostgREST)
-- The app only reaches the database through the NestJS backend, which connects as the
-- table owner `postgres` (BYPASSRLS), so nothing legitimate uses the anon/authenticated roles.
-- Supabase Security Advisor flagged every public table as readable/writable by anyone holding
-- the (non-secret) anon key because RLS was off and those roles had full grants.
--  1. Enable RLS on every public table with no policies: API roles see no rows.
--  2. Revoke table/sequence privileges from anon/authenticated, including for tables created
--     later by `postgres` (default privileges), so new migrations don't reopen the hole.
-- Guarded so it also runs on plain Postgres without Supabase's roles. Idempotent.

DO $$
DECLARE
  t record;
BEGIN
  FOR t IN SELECT tablename FROM pg_tables WHERE schemaname = 'public' LOOP
    EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY', t.tablename);
  END LOOP;
END $$;--> statement-breakpoint
DO $$
DECLARE
  api_role text;
BEGIN
  FOREACH api_role IN ARRAY ARRAY['anon', 'authenticated'] LOOP
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = api_role) THEN
      EXECUTE format('REVOKE ALL ON ALL TABLES IN SCHEMA public FROM %I', api_role);
      EXECUTE format('REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM %I', api_role);
      EXECUTE format('ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON TABLES FROM %I', api_role);
      EXECUTE format('ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public REVOKE ALL ON SEQUENCES FROM %I', api_role);
    END IF;
  END LOOP;
END $$;
