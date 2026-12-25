-- Private Storage Bucket for Payment Receipts
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'receipts',
  'receipts',
  FALSE,
  5242880, -- 5 MB max
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'application/pdf']
)
ON CONFLICT (id) DO NOTHING;

-- Folder structure: receipts/{group_id}/{payment_id}/{filename}
CREATE POLICY "Group members can view receipts"
  ON storage.objects FOR SELECT
  USING (
    bucket_id = 'receipts'
    AND is_group_member((storage.foldername(name))[1]::uuid)
  );

CREATE POLICY "Group members can upload receipts"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'receipts'
    AND is_group_member((storage.foldername(name))[1]::uuid)
  );

CREATE POLICY "Organizers can delete receipts"
  ON storage.objects FOR DELETE
  USING (
    bucket_id = 'receipts'
    AND is_group_organizer((storage.foldername(name))[1]::uuid)
  );
