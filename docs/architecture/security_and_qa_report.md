# Daret (دارت) — Security & QA Verification Report

## 1. Security Controls Implemented
- **Backend Authorization (Supabase RLS):** All 14 PostgreSQL tables enforce `auth.uid()` Row Level Security. Non-members receive 0 rows. Organizers vs. participants have distinct write permissions.
- **Phone Number Privacy:** `group_participants_safe` view masks `phone_number` from other participants unless the viewer is the organizer or the participant themselves.
- **Integer Minor Units:** All monetary values use `BIGINT` / `int` minor units (centimes: 1 MAD = 100) to eliminate floating-point rounding bugs.
- **Idempotency & Double-Counting Prevention:** `payment_records.idempotency_key` (`UUID UNIQUE`) prevents duplicate submissions both locally in Drift and remotely in PostgreSQL.
- **Audit Trail:** `audit_logs` records changes to locked financial settings.
- **No Hardcoded Secrets:** All keys are loaded via `--dart-define-from-file=.env`.
- **Minimal Android Permissions:** Only `INTERNET`, `USE_BIOMETRIC`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`.

## 2. Environment & Build Verification Status
- **Local Machine Check:** Flutter SDK, Dart SDK, Java JDK, and Android SDK are **not installed** on this Windows host (which has ~15.89 GB free disk space).
- Therefore, `flutter gen-l10n`, `dart run build_runner build`, `flutter analyze`, `flutter test`, `flutter build apk`, and `flutter build appbundle` **were not executed locally**.
- **CI/CD Ready:** `.github/workflows/ci.yml` is configured to run code generation, static analysis, unit/widget tests, and generate both the Debug APK and Release AAB on GitHub Actions (`ubuntu-latest`).

## 3. Items Requiring External Credentials or Legal Review
1. **Supabase Project:** Create project, run the 3 SQL migrations, and supply `SUPABASE_URL` & `SUPABASE_ANON_KEY`.
2. **Firebase / FCM:** Add `android/app/google-services.json` for push notifications.
3. **Google Sign-In:** Configure OAuth Client ID in Google Cloud & Supabase Auth.
4. **Google Play Billing & AdMob:** Configure `daret_premium_monthly` / `daret_premium_yearly` and replace test AdMob IDs only after approval (`ENABLE_LIVE_MONETIZATION=true`).
5. **Moroccan Legal Review:** Review `docs/legal/privacy_policy.md` (Law 09-08 / CNDP) and `docs/legal/terms_of_use.md` (Bank Al-Maghrib non-intermediation) with local counsel.
