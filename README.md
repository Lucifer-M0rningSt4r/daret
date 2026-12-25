# Daret (دارت) — Savings Group Management App

> **دارتك منظمة، فلوسك محسوبة**

Daret is a Flutter Android application for organizing and tracking traditional Moroccan rotating savings groups (Daret). All payments occur outside the app; Daret serves strictly as a transparent digital ledger and reminder tool.

## Quick Start

1. Ensure **Flutter 3.22+**, **Dart 3.4+**, **Java 17**, and **Android SDK (API 35)** are installed.
2. Copy `.env.example` to `.env` and configure your Supabase keys.
3. Run:
   ```bash
   flutter pub get
   flutter gen-l10n
   dart run build_runner build --delete-conflicting-outputs
   flutter test
   flutter run --dart-define-from-file=.env
   ```

See `docs/architecture/deployment_and_backup.md` for full release signing, Supabase migration, and backup instructions.
