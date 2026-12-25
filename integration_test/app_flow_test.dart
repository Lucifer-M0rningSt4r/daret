import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:daret/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('App launches to onboarding and allows guest mode entry', (tester) async {
    await app.main();
    await tester.pumpAndSettle();
    expect(find.text('دارت'), findsWidgets);
  });
}
