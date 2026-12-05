import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shieldvault/screens/help_chat_screen.dart';
import 'package:shieldvault/widgets/app_widgets.dart';

Widget _app() =>
    MaterialApp(theme: AppTheme.build(), home: const HelpChatScreen());

void main() {
  tearDown(() => AppTheme.setLight(false));

  testWidgets('chat answers a typed question and follow-up chips work', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    expect(find.text('Help & guide'), findsOneWidget);
    expect(find.text('OFFLINE'), findsOneWidget);
    expect(find.textContaining('Assalam-o-Alaikum'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'backup kaise banayein?');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('.svault'), findsOneWidget);

    final chip = find.widgetWithText(ActionChip, 'Restore kaise karein?');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.textContaining('Import'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('chat renders in light theme without errors', (tester) async {
    AppTheme.setLight(true);
    await tester.pumpWidget(_app());
    expect(find.textContaining('Assalam-o-Alaikum'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
  });
}
