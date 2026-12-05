import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shieldvault/app.dart';
import 'package:shieldvault/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('vault, card, plan, lock and unlock workflow', (tester) async {
    await app.main();
    await tester.pumpAndSettle();

    expect(find.text('Create encrypted vault'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), '246810');
    await tester.enterText(find.byType(TextFormField).at(1), '246810');
    FocusManager.instance.primaryFocus?.unfocus();
    await _tapButton(tester, 'Create encrypted vault');
    await _waitFor(tester, find.text('Open vault'));
    expect(find.text('ShieldVault'), findsOneWidget);

    final openVault = find.widgetWithText(TextButton, 'Open vault');
    await tester.ensureVisible(openVault);
    await tester.tap(openVault);
    await _waitFor(tester, find.text('No official cards yet'));
    await tester.tap(find.text('Payment'));
    await _waitFor(tester, find.text('No payment cards yet'));
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(_field('Card label (e.g. HBL Visa)'), 'Test Visa');
    await tester.enterText(
      _field('Card number / PK mobile number'),
      '4111111111111111',
    );
    await tester.tap(find.byType(DropdownButtonFormField<int>).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>).at(1));
    await tester.pumpAndSettle();
    final expiryYear = '${DateTime.now().year + 3}';
    await tester.ensureVisible(find.text(expiryYear).last);
    await tester.tap(find.text(expiryYear).last);
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await _tapButton(tester, 'Save to encrypted vault');
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Encrypted vault'));
    await _waitFor(tester, find.text('Test Visa'));

    expect(find.text('4111111111111111'), findsNothing);
    await tester.tap(find.text('Test Visa'));
    await _waitFor(tester, find.text('Encrypted number'));

    final addSubscription = find.widgetWithText(TextButton, 'Add');
    await tester.ensureVisible(addSubscription);
    await tester.tap(addSubscription);
    await tester.pumpAndSettle();
    await tester.enterText(_field('Service name'), 'Netflix');
    await tester.enterText(_field('Amount (PKR)'), '10');
    FocusManager.instance.primaryFocus?.unfocus();
    await _tapButton(tester, 'Save encrypted plan');
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Card details'));
    await _waitFor(tester, find.widgetWithText(ListTile, 'Netflix'));
    expect(find.widgetWithText(ListTile, 'Netflix'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit card'));
    await tester.pumpAndSettle();
    await tester.enterText(
      _field('Card label (e.g. HBL Visa)'),
      'Test Visa updated',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await _tapButton(tester, 'Save to encrypted vault');
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Card details'));
    await _waitFor(tester, find.text('Test Visa updated'));
    expect(find.text('Netflix'), findsOneWidget);

    await tester.pageBack();
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Encrypted vault'));
    await _waitFor(tester, find.text('Test Visa updated'));
    await tester.pageBack();
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Open vault'));
    expect(find.text('ShieldVault'), findsOneWidget);
    await tester.tap(_navigation('Plans'));
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Netflix'));
    expect(find.text('Netflix'), findsOneWidget);
    expect(find.text('PKR 10.00'), findsWidgets);

    await tester.tap(_navigation('More'));
    await tester.pumpAndSettle();
    await _waitFor(tester, find.text('Security & settings'));
    final lockButton = find.text('Lock vault now');
    await tester.scrollUntilVisible(
      lockButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await _waitFor(tester, lockButton);
    await tester.tap(lockButton);
    await tester.pumpAndSettle();
    expect(find.text('Unlock ShieldVault'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), '246810');
    FocusManager.instance.primaryFocus?.unfocus();
    await _tapButton(tester, 'Unlock ShieldVault');
    await _waitFor(tester, find.text('Open vault'));
    expect(find.text('ShieldVault'), findsOneWidget);
    await tester.tap(_navigation('Plans'));
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Netflix'));
    expect(find.text('Netflix'), findsOneWidget);

    await tester.tap(_navigation('Vault'));
    await tester.pump(const Duration(milliseconds: 400));
    final openVaultAgain = find.widgetWithText(TextButton, 'Open vault');
    await _waitFor(tester, openVaultAgain);
    await tester.tap(openVaultAgain);
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Encrypted vault'));
    await tester.tap(find.text('Payment'));
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Test Visa updated'));
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('PK mobile: 0300 1234567'), findsOneWidget);
    await tester.enterText(_field('Card label (e.g. HBL Visa)'), 'PK Wallet');
    final mobileNumber = _field('Card number / PK mobile number');
    await tester.enterText(mobileNumber, '0300123456');
    await tester.pump();
    expect(
      find.text('Use a valid card number or PK mobile (03XXXXXXXXX).'),
      findsOneWidget,
    );
    await tester.enterText(mobileNumber, '03001234567');
    await tester.pump();
    expect(
      find.text('Use a valid card number or PK mobile (03XXXXXXXXX).'),
      findsNothing,
    );
    await tester.tap(find.byType(DropdownButtonFormField<int>).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('12').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>).at(1));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(expiryYear).last);
    await tester.tap(find.text(expiryYear).last);
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await _tapButton(tester, 'Save to encrypted vault');
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, find.text('Encrypted vault'));
    await _waitFor(tester, find.text('PK Wallet'));
    expect(find.text('03001234567'), findsNothing);
  });
}

Future<void> _tapButton(WidgetTester tester, String label) async {
  final button = find.widgetWithText(ElevatedButton, label);
  await _waitFor(tester, button);
  await tester.ensureVisible(button);
  await tester.pump(const Duration(milliseconds: 500));
  await tester.tap(button);
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 150; attempt++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  final controller = VaultScope.read(tester.element(find.byType(MaterialApp)));
  final visibleTexts = tester
      .widgetList<Text>(find.byType(Text))
      .map((text) => text.data)
      .whereType<String>()
      .take(20);
  String? queryError;
  await tester.runAsync(() async {
    try {
      if (controller.authenticated) {
        await controller.repository.getCards();
        await controller.repository.getDocuments();
        await controller.repository.getSubscriptions();
      }
    } catch (error) {
      queryError = error.toString();
    }
  });
  fail(
    'Timed out waiting for $finder. '
    'busy=${controller.busy}, bootstrapped=${controller.bootstrapped}, '
    'initialized=${controller.initialized}, authenticated=${controller.authenticated}, '
    'error=${controller.errorMessage}, queryError=$queryError, texts=$visibleTexts',
  );
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Finder _navigation(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));
