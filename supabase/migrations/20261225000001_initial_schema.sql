-- Daret (دارت) Initial PostgreSQL Schema
-- Uses integer minor currency units (centimes: 1 MAD = 100 minor units) to avoid floating-point errors.

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- Enums
CREATE TYPE daret_status AS ENUM ('draft', 'active', 'paused', 'completed', 'cancelled', 'archived');
CREATE TYPE payment_frequency AS ENUM ('weekly', 'biweekly', 'monthly', 'custom');
CREATE TYPE member_role AS ENUM ('organizer', 'participant');
CREATE TYPE participant_type AS ENUM ('registered', 'manual');
CREATE TYPE contribution_status AS ENUM ('upcoming', 'pending', 'partially_paid', 'paid', 'overdue');
CREATE TYPE payout_status AS ENUM ('scheduled', 'ready', 'completed', 'partial_warning', 'cancelled');
CREATE TYPE invitation_status AS ENUM ('pending', 'accepted', 'expired', 'revoked');
CREATE TYPE subscription_tier AS ENUM ('free', 'premium_monthly', 'premium_yearly');
CREATE TYPE subscription_status AS ENUM ('active', 'grace_period', 'expired', 'cancelled');

-- Updated_at trigger function
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 1. User Profiles
CREATE TABLE profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name TEXT NOT NULL CHECK (char_length(trim(full_name)) >= 1),
  avatar_url TEXT,
  preferred_locale TEXT NOT NULL DEFAULT 'ar' CHECK (preferred_locale IN ('ar', 'fr', 'en')),
  biometric_enabled BOOLEAN NOT NULL DEFAULT FALSE,
  is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON profiles
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 2. Daret Groups
CREATE TABLE daret_groups (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organizer_id UUID NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
  name TEXT NOT NULL CHECK (char_length(trim(name)) BETWEEN 2 AND 100),
  description TEXT,
  icon_code TEXT NOT NULL DEFAULT 'savings',
  color_hex TEXT NOT NULL DEFAULT '#176B4D' CHECK (color_hex ~ '^#[0-9A-Fa-f]{6}$'),
  currency_code TEXT NOT NULL DEFAULT 'MAD' CHECK (char_length(currency_code) = 3),
  start_date DATE NOT NULL,
  participant_count INTEGER NOT NULL CHECK (participant_count BETWEEN 2 AND 100),
  contribution_amount_minor BIGINT NOT NULL CHECK (contribution_amount_minor > 0),
  frequency payment_frequency NOT NULL DEFAULT 'monthly',
  custom_interval_days INTEGER CHECK (
    (frequency = 'custom' AND custom_interval_days IS NOT NULL AND custom_interval_days > 0)
    OR (frequency <> 'custom')
  ),
  payment_deadline_day INTEGER NOT NULL DEFAULT 5 CHECK (payment_deadline_day BETWEEN 1 AND 31),
  grace_period_days INTEGER NOT NULL DEFAULT 3 CHECK (grace_period_days BETWEEN 0 AND 30),
  status daret_status NOT NULL DEFAULT 'draft',
  settings_locked_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_daret_groups_organizer ON daret_groups(organizer_id);
CREATE INDEX idx_daret_groups_status ON daret_groups(status);

CREATE TRIGGER trg_daret_groups_updated_at
  BEFORE UPDATE ON daret_groups
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 3. Participants (both registered users & manually managed non-app participants)
CREATE TABLE participants (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id UUID NOT NULL REFERENCES daret_groups(id) ON DELETE CASCADE,
  user_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  display_name TEXT NOT NULL CHECK (char_length(trim(display_name)) >= 1),
  phone_number TEXT, -- Restricted: only visible to organizer or self via RPC/RLS
  participant_type participant_type NOT NULL DEFAULT 'manual',
  payout_position INTEGER NOT NULL CHECK (payout_position >= 1),
  avatar_url TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (group_id, payout_position)
);

CREATE INDEX idx_participants_group ON participants(group_id);
CREATE INDEX idx_participants_user ON participants(user_id) WHERE user_id IS NOT NULL;

CREATE TRIGGER trg_participants_updated_at
  BEFORE UPDATE ON participants
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 4. Group Memberships (RBAC mapping for registered users)
CREATE TABLE group_memberships (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id UUID NOT NULL REFERENCES daret_groups(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  participant_id UUID REFERENCES participants(id) ON DELETE SET NULL,
  role member_role NOT NULL DEFAULT 'participant',
  joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (group_id, user_id)
);

CREATE INDEX idx_group_memberships_user ON group_memberships(user_id);
CREATE INDEX idx_group_memberships_group ON group_memberships(group_id);

CREATE TRIGGER trg_group_memberships_updated_at
  BEFORE UPDATE ON group_memberships
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 5. Invitations (hashed tokens + expiration)
CREATE TABLE invitations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id UUID NOT NULL REFERENCES daret_groups(id) ON DELETE CASCADE,
  created_by UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE,
  invite_code TEXT NOT NULL UNIQUE CHECK (char_length(invite_code) BETWEEN 6 AND 16),
  target_participant_id UUID REFERENCES participants(id) ON DELETE SET NULL,
  status invitation_status NOT NULL DEFAULT 'pending',
  expires_at TIMESTAMPTZ NOT NULL,
  accepted_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  accepted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_invitations_group ON invitations(group_id);
CREATE INDEX idx_invitations_code ON invitations(invite_code) WHERE status = 'pending';

CREATE TRIGGER trg_invitations_updated_at
  BEFORE UPDATE ON invitations
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 6. Contribution Cycles
CREATE TABLE contribution_cycles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id UUID NOT NULL REFERENCES daret_groups(id) ON DELETE CASCADE,
  cycle_number INTEGER NOT NULL CHECK (cycle_number >= 1),
  start_date DATE NOT NULL,
  due_date DATE NOT NULL,
  payout_date DATE NOT NULL,
  recipient_participant_id UUID NOT NULL REFERENCES participants(id) ON DELETE RESTRICT,
  expected_total_minor BIGINT NOT NULL CHECK (expected_total_minor > 0),
  status TEXT NOT NULL DEFAULT 'upcoming' CHECK (status IN ('upcoming', 'active', 'completed', 'cancelled')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (group_id, cycle_number)
);

CREATE INDEX idx_cycles_group ON contribution_cycles(group_id);
CREATE INDEX idx_cycles_due_date ON contribution_cycles(due_date);

CREATE TRIGGER trg_cycles_updated_at
  BEFORE UPDATE ON contribution_cycles
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 7. Expected Contributions (one per participant per cycle)
CREATE TABLE expected_contributions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id UUID NOT NULL REFERENCES daret_groups(id) ON DELETE CASCADE,
  cycle_id UUID NOT NULL REFERENCES contribution_cycles(id) ON DELETE CASCADE,
  participant_id UUID NOT NULL REFERENCES participants(id) ON DELETE CASCADE,
  expected_amount_minor BIGINT NOT NULL CHECK (expected_amount_minor > 0),
  paid_amount_minor BIGINT NOT NULL DEFAULT 0 CHECK (paid_amount_minor >= 0),
  status contribution_status NOT NULL DEFAULT 'upcoming',
  due_date DATE NOT NULL,
  reported_by_participant_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (cycle_id, participant_id)
);

CREATE INDEX idx_expected_contrib_group ON expected_contributions(group_id);
CREATE INDEX idx_expected_contrib_participant ON expected_contributions(participant_id);
CREATE INDEX idx_expected_contrib_status ON expected_contributions(status);

CREATE TRIGGER trg_expected_contrib_updated_at
  BEFORE UPDATE ON expected_contributions
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 8. Payment Records (supports partial payments, idempotency, confirmation & voiding)
CREATE TABLE payment_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id UUID NOT NULL REFERENCES daret_groups(id) ON DELETE CASCADE,
  expected_contribution_id UUID NOT NULL REFERENCES expected_contributions(id) ON DELETE CASCADE,
  participant_id UUID NOT NULL REFERENCES participants(id) ON DELETE CASCADE,
  recorded_by_user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
  amount_minor BIGINT NOT NULL CHECK (amount_minor > 0),
  payment_date DATE NOT NULL,
  payment_method TEXT CHECK (payment_method IN ('cash', 'bank_transfer', 'mobile_wallet', 'check', 'other')),
  reference TEXT,
  notes TEXT,
  receipt_storage_path TEXT,
  idempotency_key UUID NOT NULL UNIQUE,
  is_confirmed BOOLEAN NOT NULL DEFAULT FALSE,
  confirmed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  confirmed_at TIMESTAMPTZ,
  is_voided BOOLEAN NOT NULL DEFAULT FALSE,
  void_reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_payment_records_contrib ON payment_records(expected_contribution_id);
CREATE INDEX idx_payment_records_group ON payment_records(group_id);

CREATE TRIGGER trg_payment_records_updated_at
  BEFORE UPDATE ON payment_records
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Financial consistency trigger: recompute expected_contributions.paid_amount_minor & status
CREATE OR REPLACE FUNCTION recompute_expected_contribution()
RETURNS TRIGGER AS $$
DECLARE
  v_contrib_id UUID;
  v_total_paid BIGINT;
  v_expected BIGINT;
  v_due_date DATE;
  v_has_pending BOOLEAN;
  v_new_status contribution_status;
BEGIN
  v_contrib_id := COALESCE(NEW.expected_contribution_id, OLD.expected_contribution_id);

  SELECT expected_amount_minor, due_date
    INTO v_expected, v_due_date
    FROM expected_contributions
   WHERE id = v_contrib_id;

  SELECT COALESCE(SUM(amount_minor), 0)
    INTO v_total_paid
    FROM payment_records
   WHERE expected_contribution_id = v_contrib_id
     AND is_confirmed = TRUE
     AND is_voided = FALSE;

  SELECT EXISTS(
    SELECT 1 FROM payment_records
     WHERE expected_contribution_id = v_contrib_id
       AND is_confirmed = FALSE
       AND is_voided = FALSE
  ) INTO v_has_pending;

  IF v_total_paid >= v_expected THEN
    v_new_status := 'paid';
  ELSIF v_total_paid > 0 THEN
    v_new_status := 'partially_paid';
  ELSIF v_has_pending THEN
    v_new_status := 'pending';
  ELSIF v_due_date < CURRENT_DATE THEN
    v_new_status := 'overdue';
  ELSE
    v_new_status := 'upcoming';
  END IF;

  UPDATE expected_contributions
     SET paid_amount_minor = v_total_paid,
         status = v_new_status,
         updated_at = NOW()
   WHERE id = v_contrib_id;

  RETURN NULL;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER trg_recompute_expected_contribution
  AFTER INSERT OR UPDATE OR DELETE ON payment_records
  FOR EACH ROW EXECUTE FUNCTION recompute_expected_contribution();

-- 9. Payout Records (manual confirmation only - never auto-completed by date)
CREATE TABLE payout_records (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id UUID NOT NULL REFERENCES daret_groups(id) ON DELETE CASCADE,
  cycle_id UUID NOT NULL UNIQUE REFERENCES contribution_cycles(id) ON DELETE CASCADE,
  recipient_participant_id UUID NOT NULL REFERENCES participants(id) ON DELETE RESTRICT,
  scheduled_date DATE NOT NULL,
  expected_amount_minor BIGINT NOT NULL CHECK (expected_amount_minor > 0),
  actual_collected_minor BIGINT NOT NULL DEFAULT 0 CHECK (actual_collected_minor >= 0),
  paid_amount_minor BIGINT NOT NULL DEFAULT 0 CHECK (paid_amount_minor >= 0),
  status payout_status NOT NULL DEFAULT 'scheduled',
  confirmed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
  confirmed_at TIMESTAMPTZ,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_payout_records_group ON payout_records(group_id);

CREATE TRIGGER trg_payout_records_updated_at
  BEFORE UPDATE ON payout_records
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 10. Notifications
CREATE TABLE notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  group_id UUID REFERENCES daret_groups(id) ON DELETE CASCADE,
  type TEXT NOT NULL,
  title_key TEXT NOT NULL,
  body_key TEXT NOT NULL,
  payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  read_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_notifications_user ON notifications(user_id, is_read, created_at DESC);

-- 11. Notification Preferences
CREATE TABLE notification_preferences (
  user_id UUID PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
  upcoming_reminder_days INTEGER NOT NULL DEFAULT 3 CHECK (upcoming_reminder_days BETWEEN 0 AND 14),
  deadline_reminder_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  overdue_reminder_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  quiet_hours_start TIME,
  quiet_hours_end TIME,
  push_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 12. Subscription Entitlements
CREATE TABLE subscription_entitlements (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES profiles(id) ON DELETE CASCADE,
  tier subscription_tier NOT NULL DEFAULT 'free',
  status subscription_status NOT NULL DEFAULT 'active',
  store_product_id TEXT,
  purchase_token_hash TEXT,
  expires_at TIMESTAMPTZ,
  auto_renew BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_subscription_entitlements_updated_at
  BEFORE UPDATE ON subscription_entitlements
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- 13. Audit Logs (immutable financial & settings trail)
CREATE TABLE audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  group_id UUID REFERENCES daret_groups(id) ON DELETE CASCADE,
  actor_user_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
  entity_type TEXT NOT NULL,
  entity_id UUID NOT NULL,
  action TEXT NOT NULL,
  old_data JSONB,
  new_data JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_audit_logs_group ON audit_logs(group_id, created_at DESC);

-- 14. Device Tokens (FCM)
CREATE TABLE device_tokens (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
  token TEXT NOT NULL UNIQUE,
  platform TEXT NOT NULL DEFAULT 'android' CHECK (platform IN ('android', 'ios')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TRIGGER trg_device_tokens_updated_at
  BEFORE UPDATE ON device_tokens
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();
