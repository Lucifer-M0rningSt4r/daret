import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app/router/app_router.dart';
import 'app/theme/daret_theme.dart';
import 'core/constants/app_config.dart';
import 'core/network/sync_service.dart';
import 'core/providers/app_providers.dart';
import 'core/services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
  }

  try {
    await MobileAds.instance.initialize();
  } catch (_) {
    // Safe fallback if Play Services unavailable
  }

  await LocalNotificationService.instance.initialize();

  runApp(const ProviderScope(child: DaretApp()));
}

class DaretApp extends ConsumerStatefulWidget {
  const DaretApp({super.key});

  @override
  ConsumerState<DaretApp> createState() => _DaretAppState();
}

class _DaretAppState extends ConsumerState<DaretApp> {
  @override
  void initState() {
    super.initState();
    ref.read(syncServiceProvider).startListening();
  }

  @override
  Widget build(BuildContext context) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Daret • دارت',
      locale: locale,
      supportedLocales: const [
        Locale('ar'),
        Locale('fr'),
        Locale('en'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: DaretTheme.light(locale.languageCode),
      darkTheme: DaretTheme.dark(locale.languageCode),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
