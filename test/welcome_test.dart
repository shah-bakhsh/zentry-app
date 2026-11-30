import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zentry_mobile/main.dart';
void main() {
  for (final register in [false, true]) {
    testWidgets('Welcome opens the requested account form: register=$register', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Welcome()));
      final action = find.text(register ? 'Create your account' : 'I already have an account');
      if (action.evaluate().isEmpty) {
        await tester.scrollUntilVisible(action, 160);
      }
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.widgetWithText(FilledButton, register ? 'Create an account' : 'Sign in'), findsOneWidget);
    });
  }
}
