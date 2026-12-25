# Deployment, Maintenance & Database Backup Guide

## 1. Environment Configuration
1. Copy `.env.example` to `.env` and fill in:
   - `SUPABASE_URL`
   - `SUPABASE_ANON_KEY`
   - `GOOGLE_WEB_CLIENT_ID`
2. Keep `ENABLE_LIVE_MONETIZATION=false` until Google Play Console & AdMob are approved.

## 2. Supabase Migrations & RLS
Apply migrations in order using Supabase CLI or SQL Editor:
1. `supabase/migrations/20261225000001_initial_schema.sql`
2. `supabase/migrations/20261225000002_rls_policies.sql`
3. `supabase/migrations/20261225000003_storage_receipts.sql`

Verify RLS policies using:
```bash
psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_authorization_test.sql
```

## 3. Android Release Signing
Generate an upload keystore (never commit to Git):
```bash
keytool -genkey -v -keystore daret-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias daret
```
Create `android/key.properties`:
```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=daret
storeFile=../../daret-upload.jks
```
Build AAB & Test APK:
```bash
flutter build apk --debug --dart-define-from-file=.env
flutter build appbundle --release --dart-define-from-file=.env
```

## 4. Database Backup & Recovery
- Enable **Supabase Daily Automated Backups** (and Point-in-Time Recovery on Pro tier).
- Periodic logical export:
```bash
pg_dump "$DATABASE_URL" --format=custom --file=daret_backup_$(date +%F).dump
```
- Restore procedure:
```bash
pg_restore --clean --if-exists --dbname="$DATABASE_URL" daret_backup_YYYY-MM-DD.dump
```
