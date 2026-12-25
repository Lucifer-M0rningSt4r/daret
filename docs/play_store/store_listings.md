# Google Play Store Submission Package — Daret (دارت)

## 1. Store Listings

### Arabic (ar-MA — Default)
- **Title:** دارت (Daret) – تنظيم الدارت
- **Short Description:** دارتك منظمة، فلوسك محسوبة. تتبع مساهمات وأدوار الدارت بسهولة وأمان.
- **Full Description:**
  تطبيق دارت (Daret) هو أداتك الرقمية الموثوقة لتنظيم وإدارة مجموعات الدارت التقليدية في المغرب.
  - إنشاء دارت جديدة في 5 خطوات بسيطة
  - جدولة تلقائية للدورات وأدوار القبض (يدوي، قرعة عشوائية، أو سحب وإفلات)
  - تتبع الدفعات الكاملة والجزئية مع سجل تدقيق شفاف
  - تذكيرات ذكية وإرسال رسائل واتساب جاهزة
  - يعمل بدون إنترنت مع مزامنة آمنة عند توفر الاتصال
  - ملاحظة: تطبيق دارت أداة تنظيم وتسجيل فقط، ولا يجمع أو يحول أي أموال.

### French (fr-FR)
- **Title:** Daret (دارت) – Gestion de Tontine
- **Short Description:** Votre Daret organisée, vos comptes maîtrisés. Suivez cotisations et tours facilement.
- **Full Description:**
  Daret simplifie l'organisation de vos groupes d'épargne rotative au Maroc : création guidée, suivi des cotisations partielles ou complètes, calendrier financier, rappels WhatsApp et mode hors ligne. Daret est uniquement un outil de suivi et ne collecte ni ne détient aucun fonds.

### English (en-US)
- **Title:** Daret – Savings Group Manager
- **Short Description:** Your Daret organized, every dirham accounted for. Track contributions and payouts.
- **Full Description:**
  Daret is a modern digital ledger for traditional Moroccan rotating savings groups. Organize participants, schedule payouts fairly, record external payments, send WhatsApp reminders, and sync securely across devices—even offline.

## 2. Data Safety Declaration Draft
- **Data collected:** Name, Email address, User IDs, App interactions, Financial ledger entries (record-keeping only).
- **Encrypted in transit:** Yes (HTTPS / TLS via Supabase).
- **Data deletion available:** Yes, in-app (**Profile → Delete Account**) and via support email.
- **Shared with third parties:** AdMob (Advertising ID for Free tier only; disabled for Premium).

## 3. Content Rating Guidance
- Target Audience: 18+ / General Finance & Productivity.
- No gambling, no real-money transactions, no user-generated public feeds.

## 4. Subscription Configuration (Google Play Console)
- `daret_premium_monthly`: 19.00 MAD / month
- `daret_premium_yearly`: 149.00 MAD / year
- Target Android API Level: **35** (Android 15), `minSdk`: **23** (Android 6.0).
- Note: For new personal Google Play developer accounts, Google Play requires **12–20 testers opted-in for 14 days** in Closed Testing before Production release.
