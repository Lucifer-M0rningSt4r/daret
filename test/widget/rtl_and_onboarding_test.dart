import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_gen/gen_l10n/app_localizations.dart';
import 'package:daret/app/theme/daret_theme.dart';
import 'package:daret/features/onboarding/presentation/onboarding_screen.dart';

void main() {
  testWidgets('Onboarding renders in Arabic RTL by default', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('fr'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: DaretTheme.light('ar'),
          home: const OnboardingScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('دارت'), findsOneWidget);
    final dir = Directionality.of(tester.element(find.byType(OnboardingScreen)));
    expect(dir, TextDirection.rtl);
  });
}
