-- Daret (دارت) Row Level Security (RLS) & Server-Side Authorization Policies

-- Enable RLS on all tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE daret_groups ENABLE ROW LEVEL SECURITY;
ALTER TABLE participants ENABLE ROW LEVEL SECURITY;
ALTER TABLE group_memberships ENABLE ROW LEVEL SECURITY;
ALTER TABLE invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE contribution_cycles ENABLE ROW LEVEL SECURITY;
ALTER TABLE expected_contributions ENABLE ROW LEVEL SECURITY;
ALTER TABLE payment_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE payout_records ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscription_entitlements ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_tokens ENABLE ROW LEVEL SECURITY;

-- Security-definer helper functions
CREATE OR REPLACE FUNCTION is_group_member(p_group_id UUID)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM group_memberships
     WHERE group_id = p_group_id
       AND user_id = auth.uid()
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

CREATE OR REPLACE FUNCTION is_group_organizer(p_group_id UUID)
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM group_memberships
     WHERE group_id = p_group_id
       AND user_id = auth.uid()
       AND role = 'organizer'
  );
$$ LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public;

-- 1. Profiles
CREATE POLICY "Users can view own profile"
  ON profiles FOR SELECT
  USING (id = auth.uid());

CREATE POLICY "Users can insert own profile"
  ON profiles FOR INSERT
  WITH CHECK (id = auth.uid());

CREATE POLICY "Users can update own profile"
  ON profiles FOR UPDATE
  USING (id = auth.uid())
  WITH CHECK (id = auth.uid());

-- 2. Daret Groups
CREATE POLICY "Members can view authorized groups"
  ON daret_groups FOR SELECT
  USING (is_group_member(id) OR organizer_id = auth.uid());

CREATE POLICY "Organizers can create groups"
  ON daret_groups FOR INSERT
  WITH CHECK (organizer_id = auth.uid());

CREATE POLICY "Organizers can update their groups"
  ON daret_groups FOR UPDATE
  USING (is_group_organizer(id))
  WITH CHECK (is_group_organizer(id));

CREATE POLICY "Organizers can delete draft groups only"
  ON daret_groups FOR DELETE
  USING (is_group_organizer(id) AND status = 'draft');

-- Prevent silent modification of financial settings once active
CREATE OR REPLACE FUNCTION guard_locked_group_settings()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.status <> 'draft' AND OLD.settings_locked_at IS NOT NULL THEN
    IF NEW.contribution_amount_minor <> OLD.contribution_amount_minor
       OR NEW.participant_count <> OLD.participant_count
       OR NEW.frequency <> OLD.frequency
       OR NEW.currency_code <> OLD.currency_code THEN
      INSERT INTO audit_logs (group_id, actor_user_id, entity_type, entity_id, action, old_data, new_data)
      VALUES (
        NEW.id,
        auth.uid(),
        'daret_group',
        NEW.id,
        'financial_settings_modified',
        to_jsonb(OLD),
        to_jsonb(NEW)
      );
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER trg_guard_locked_group_settings
  BEFORE UPDATE ON daret_groups
  FOR EACH ROW EXECUTE FUNCTION guard_locked_group_settings();

-- 3. Participants
CREATE POLICY "Members can view group participants"
  ON participants FOR SELECT
  USING (is_group_member(group_id));

CREATE POLICY "Organizers can manage participants"
  ON participants FOR ALL
  USING (is_group_organizer(group_id))
  WITH CHECK (is_group_organizer(group_id));

-- Privacy-safe view hiding phone numbers from non-organizers (except own record)
CREATE OR REPLACE VIEW group_participants_safe AS
SELECT
  id,
  group_id,
  user_id,
  display_name,
  CASE
    WHEN is_group_organizer(group_id) OR user_id = auth.uid() THEN phone_number
    ELSE NULL
  END AS phone_number,
  participant_type,
  payout_position,
  avatar_url,
  is_active,
  created_at,
  updated_at
FROM participants
WHERE is_group_member(group_id);

-- 4. Group Memberships
CREATE POLICY "Members can view memberships in their groups"
  ON group_memberships FOR SELECT
  USING (is_group_member(group_id));

CREATE POLICY "Organizers can insert memberships"
  ON group_memberships FOR INSERT
  WITH CHECK (is_group_organizer(group_id) OR (user_id = auth.uid() AND role = 'organizer'));

CREATE POLICY "Organizers can delete memberships"
  ON group_memberships FOR DELETE
  USING (is_group_organizer(group_id));

-- 5. Invitations
CREATE POLICY "Organizers can manage invitations"
  ON invitations FOR ALL
  USING (is_group_organizer(group_id))
  WITH CHECK (is_group_organizer(group_id));

-- Secure RPC to accept an invitation by code/token without exposing all invitations
CREATE OR REPLACE FUNCTION accept_group_invitation(p_invite_code TEXT)
RETURNS JSONB AS $$
DECLARE
  v_inv invitations%ROWTYPE;
  v_participant_id UUID;
BEGIN
  SELECT * INTO v_inv
    FROM invitations
   WHERE invite_code = upper(trim(p_invite_code))
     AND status = 'pending'
     AND expires_at > NOW()
   FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invalid or expired invitation code';
  END IF;

  IF is_group_member(v_inv.group_id) THEN
    RETURN jsonb_build_object('group_id', v_inv.group_id, 'already_member', true);
  END IF;

  IF v_inv.target_participant_id IS NOT NULL THEN
    UPDATE participants
       SET user_id = auth.uid(),
           participant_type = 'registered'
     WHERE id = v_inv.target_participant_id
       AND user_id IS NULL;
    v_participant_id := v_inv.target_participant_id;
  END IF;

  INSERT INTO group_memberships (group_id, user_id, participant_id, role)
  VALUES (v_inv.group_id, auth.uid(), v_participant_id, 'participant')
  ON CONFLICT (group_id, user_id) DO NOTHING;

  UPDATE invitations
     SET status = 'accepted',
         accepted_by = auth.uid(),
         accepted_at = NOW()
   WHERE id = v_inv.id;

  RETURN jsonb_build_object('group_id', v_inv.group_id, 'already_member', false);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 6. Contribution Cycles
CREATE POLICY "Members can view cycles"
  ON contribution_cycles FOR SELECT
  USING (is_group_member(group_id));

CREATE POLICY "Organizers can manage cycles"
  ON contribution_cycles FOR ALL
  USING (is_group_organizer(group_id))
  WITH CHECK (is_group_organizer(group_id));

-- 7. Expected Contributions
CREATE POLICY "Members can view expected contributions"
  ON expected_contributions FOR SELECT
  USING (is_group_member(group_id));

CREATE POLICY "Organizers can manage expected contributions"
  ON expected_contributions FOR ALL
  USING (is_group_organizer(group_id))
  WITH CHECK (is_group_organizer(group_id));

-- 8. Payment Records
CREATE POLICY "Members can view payment records"
  ON payment_records FOR SELECT
  USING (is_group_member(group_id));

CREATE POLICY "Organizers can insert confirmed payments"
  ON payment_records FOR INSERT
  WITH CHECK (is_group_organizer(group_id));

CREATE POLICY "Participants can report own unconfirmed payments"
  ON payment_records FOR INSERT
  WITH CHECK (
    is_group_member(group_id)
    AND recorded_by_user_id = auth.uid()
    AND is_confirmed = FALSE
    AND EXISTS (
      SELECT 1 FROM participants p
       WHERE p.id = participant_id
         AND p.user_id = auth.uid()
    )
  );

CREATE POLICY "Organizers can update payment records"
  ON payment_records FOR UPDATE
  USING (is_group_organizer(group_id))
  WITH CHECK (is_group_organizer(group_id));

-- 9. Payout Records
CREATE POLICY "Members can view payout records"
  ON payout_records FOR SELECT
  USING (is_group_member(group_id));

CREATE POLICY "Organizers can manage payout records"
  ON payout_records FOR ALL
  USING (is_group_organizer(group_id))
  WITH CHECK (is_group_organizer(group_id));

-- 10. Notifications
CREATE POLICY "Users manage own notifications"
  ON notifications FOR ALL
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- 11. Notification Preferences
CREATE POLICY "Users manage own notification preferences"
  ON notification_preferences FOR ALL
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- 12. Subscription Entitlements
CREATE POLICY "Users view own subscription"
  ON subscription_entitlements FOR SELECT
  USING (user_id = auth.uid());

-- 13. Audit Logs
CREATE POLICY "Members can view group audit logs"
  ON audit_logs FOR SELECT
  USING (is_group_member(group_id));

-- 14. Device Tokens
CREATE POLICY "Users manage own device tokens"
  ON device_tokens FOR ALL
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- Account Deletion RPC (anonymizes PII while preserving group financial ledger integrity)
CREATE OR REPLACE FUNCTION delete_my_account()
RETURNS VOID AS $$
DECLARE
  v_uid UUID := auth.uid();
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  -- Delete personal device tokens, notifications, preferences
  DELETE FROM device_tokens WHERE user_id = v_uid;
  DELETE FROM notifications WHERE user_id = v_uid;
  DELETE FROM notification_preferences WHERE user_id = v_uid;

  -- Delete draft groups solely owned by user
  DELETE FROM daret_groups WHERE organizer_id = v_uid AND status = 'draft';

  -- Anonymize profile & participant links
  UPDATE participants
     SET phone_number = NULL,
         avatar_url = NULL,
         user_id = NULL,
         participant_type = 'manual',
         display_name = 'Deleted User'
   WHERE user_id = v_uid;

  UPDATE profiles
     SET full_name = 'Deleted User',
         avatar_url = NULL,
         is_deleted = TRUE,
         deleted_at = NOW()
   WHERE id = v_uid;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;
