import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shieldvault/data/models.dart';
import 'package:shieldvault/data/planning.dart';
import 'package:shieldvault/screens/card_form_screen.dart';

void main() {
  test('payment card numbers are validated with Luhn and masked', () {
    expect(Planning.isLuhnValid('4111 1111 1111 1111'), isTrue);
    expect(Planning.isLuhnValid('4111 1111 1111 1112'), isFalse);
    expect(Planning.isLuhnValid('123'), isFalse);
    final card = VaultCard.newCard(
      name: 'Test card',
      kind: CardKind.payment,
      number: '4111111111111111',
    );
    expect(card.last4, '1111');
    expect(card.maskedNumber, isNot(contains('4111')));
  });

  test('payment fields accept Pakistani mobile-number formats', () {
    expect(Planning.isPaymentNumberValid('0300 1234567'), isTrue);
    expect(Planning.isPaymentNumberValid('+92 300 1234567'), isTrue);
    expect(Planning.isPaymentNumberValid('0092 300 1234567'), isTrue);
    expect(Planning.isPaymentNumberValid('0300-123-4567'), isTrue);
    expect(Planning.isPaymentNumberValid('0300 123456'), isFalse);
    expect(Planning.isPaymentNumberValid('0400 1234567'), isFalse);
    expect(Planning.isPaymentNumberValid('+92 300 123456'), isFalse);
    expect(Planning.isPaymentNumberValid('4111 1111 1111 1112'), isFalse);
  });

  testWidgets('card form explains formats and validates mobile numbers', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: CardFormScreen(kind: CardKind.payment)),
    );
    expect(find.textContaining('PK mobile: 0300 1234567'), findsOneWidget);

    final numberField = find.byType(TextFormField).at(3);
    const error = 'Use a valid card number or PK mobile (03XXXXXXXXX).';
    await tester.enterText(numberField, '0300123456');
    await tester.pump();
    expect(find.text(error), findsOneWidget);

    await tester.enterText(numberField, '03001234567');
    await tester.pump();
    expect(find.text(error), findsNothing);

    await tester.enterText(numberField, '4111111111111111');
    await tester.pump();
    expect(find.text(error), findsNothing);
  });

  test('monthly equivalents normalize every billing cycle', () {
    Subscription subscription({
      required double amount,
      BillingCycle cycle = BillingCycle.monthly,
    }) => Subscription.newSubscription(
      name: 'Service',
      category: 'Software',
      amount: amount,
      cycle: cycle,
      nextBillingDate: DateTime(2030),
    );

    expect(
      Planning.monthlyAmount(
        subscription(amount: 120, cycle: BillingCycle.yearly),
      ),
      10,
    );
    expect(
      Planning.monthlyAmount(
        subscription(amount: 30, cycle: BillingCycle.quarterly),
      ),
      10,
    );
    expect(
      Planning.monthlyAmount(
        subscription(amount: 12, cycle: BillingCycle.weekly),
      ),
      closeTo(52, 0.001),
    );
    expect(
      Planning.monthlyTotal([
        subscription(amount: 10),
        subscription(amount: 12, cycle: BillingCycle.weekly),
      ]),
      closeTo(62, 0.001),
    );
  });

  test('upcoming deductions include overdue cycles in the next window', () {
    final now = DateTime(2030, 1, 15);
    final subscription = Subscription.newSubscription(
      name: 'Weekly service',
      category: 'Software',
      amount: 3,
      cycle: BillingCycle.weekly,
      nextBillingDate: DateTime(2030, 1, 1),
    );
    expect(Planning.upcomingTotal([subscription], now: now, days: 30), 12);
    final charges = Planning.upcomingCharges(
      [subscription],
      now: now,
      days: 30,
    );
    expect(charges, hasLength(4));
    expect(charges.first.dueDate, DateTime(2030, 1, 22));
    expect(charges.every((charge) => !charge.dueDate.isBefore(now)), isTrue);
  });

  test('expiring, blocked and replaced cards need attention', () {
    final now = DateTime.now();
    final expiring = VaultCard.newCard(
      name: 'Passport',
      kind: CardKind.official,
      number: 'P123',
      expiryMonth: now.month,
      expiryYear: now.year,
    );
    expect(Planning.cardNeedsAttention(expiring), isTrue);
    expect(
      Planning.cardNeedsAttention(
        expiring.copyWith(status: CardStatus.replaced),
      ),
      isTrue,
    );
    expect(
      Planning.cardNeedsAttention(
        expiring.copyWith(expiryMonth: 12, expiryYear: now.year + 5),
      ),
      isFalse,
    );
  });
}
