/// Runtime configuration loaded from `--dart-define` / `.env`.
/// No secrets or live API keys are hardcoded here.
abstract final class AppConfig {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );

  static const String appLinkScheme = String.fromEnvironment(
    'APP_LINK_SCHEME',
    defaultValue: 'daret',
  );

  static const String appLinkHost = String.fromEnvironment(
    'APP_LINK_HOST',
    defaultValue: 'daret.ma',
  );

  /// Live monetization MUST stay false until Google Play & AdMob approval.
  static const bool enableLiveMonetization = bool.fromEnvironment(
    'ENABLE_LIVE_MONETIZATION',
    defaultValue: false,
  );

  /// Official Google Android Test Banner Ad Unit ID.
  static const String testBannerAdUnitId = 'ca-app-pub-3940256099942544/6300978111';

  /// Official Google Android Test Interstitial Ad Unit ID.
  static const String testInterstitialAdUnitId = 'ca-app-pub-3940256099942544/1033173712';

  static String get bannerAdUnitId => enableLiveMonetization
      ? const String.fromEnvironment('ADMOB_BANNER_UNIT_ID', defaultValue: testBannerAdUnitId)
      : testBannerAdUnitId;

  static String get interstitialAdUnitId => enableLiveMonetization
      ? const String.fromEnvironment('ADMOB_INTERSTITIAL_UNIT_ID', defaultValue: testInterstitialAdUnitId)
      : testInterstitialAdUnitId;

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  // Freemium Limits
  static const int freeMaxActiveGroups = 1;
  static const int freeMaxParticipantsPerGroup = 12;

  // Subscription Product IDs (Google Play Billing)
  static const String premiumMonthlyProductId = 'daret_premium_monthly';
  static const String premiumYearlyProductId = 'daret_premium_yearly';
}
