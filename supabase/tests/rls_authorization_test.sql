-- RLS & Financial Consistency Verification Tests
-- Run with: psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_authorization_test.sql

BEGIN;

-- Create two test users
INSERT INTO auth.users (id, email) VALUES
  ('11111111-1111-1111-1111-111111111111', 'organizer@daret.test'),
  ('22222222-2222-2222-2222-222222222222', 'outsider@daret.test')
ON CONFLICT DO NOTHING;

INSERT INTO profiles (id, full_name, preferred_locale) VALUES
  ('11111111-1111-1111-1111-111111111111', 'Organizer Test', 'ar'),
  ('22222222-2222-2222-2222-222222222222', 'Outsider Test', 'fr')
ON CONFLICT DO NOTHING;

-- Simulate Organizer session
SET LOCAL ROLE authenticated;
SET LOCAL "request.jwt.claims" = '{"sub": "11111111-1111-1111-1111-111111111111", "role": "authenticated"}';

INSERT INTO daret_groups (id, organizer_id, name, start_date, participant_count, contribution_amount_minor, status)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'Daret Famille', '2026-01-01', 3, 100000, 'active');

INSERT INTO group_memberships (group_id, user_id, role)
VALUES ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '11111111-1111-1111-1111-111111111111', 'organizer');

-- Simulate Outsider session: must see 0 groups
SET LOCAL "request.jwt.claims" = '{"sub": "22222222-2222-2222-2222-222222222222", "role": "authenticated"}';

DO $$
DECLARE v_count INTEGER;
BEGIN
  SELECT count(*) INTO v_count FROM daret_groups WHERE id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'RLS FAILURE: Outsider saw % groups, expected 0', v_count;
  END IF;
END $$;

ROLLBACK;
