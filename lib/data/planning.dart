import 'models.dart';

class UpcomingCharge {
  const UpcomingCharge({required this.subscription, required this.dueDate});

  final Subscription subscription;
  final DateTime dueDate;
}

class Planning {
  static bool cardNeedsAttention(VaultCard card) {
    if (card.status != CardStatus.active) return true;
    final expiry = card.expiryDate;
    return expiry != null && daysUntil(expiry) <= 60;
  }

  static String expiryLabel(VaultCard card) {
    final expiry = card.expiryDate;
    if (expiry == null) return 'No expiry';
    final days = daysUntil(expiry);
    if (days < 0) return 'Expired ${-days}d ago';
    if (days == 0) return 'Expires today';
    if (days == 1) return 'Expires tomorrow';
    return 'Expires in ${days}d';
  }

  static int daysUntil(DateTime date, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final target = DateTime(date.year, date.month, date.day);
    final current = DateTime(today.year, today.month, today.day);
    return target.difference(current).inDays;
  }

  static double monthlyAmount(Subscription subscription) {
    final amount = subscription.amount;
    switch (subscription.cycle) {
      case BillingCycle.weekly:
        return amount * 52 / 12;
      case BillingCycle.monthly:
        return amount;
      case BillingCycle.quarterly:
        return amount / 3;
      case BillingCycle.yearly:
        return amount / 12;
    }
  }

  static double monthlyTotal(Iterable<Subscription> subscriptions) =>
      subscriptions
          .where((item) => item.status == SubscriptionStatus.active)
          .fold(0, (sum, item) => sum + monthlyAmount(item));

  static double yearlyForecast(Iterable<Subscription> subscriptions) =>
      monthlyTotal(subscriptions) * 12;

  static double upcomingTotal(
    Iterable<Subscription> subscriptions, {
    int days = 30,
    DateTime? now,
  }) => upcomingCharges(
    subscriptions,
    days: days,
    now: now,
  ).fold(0.0, (sum, charge) => sum + charge.subscription.amount);

  static List<UpcomingCharge> upcomingCharges(
    Iterable<Subscription> subscriptions, {
    int days = 30,
    DateTime? now,
  }) {
    final start = now ?? DateTime.now();
    final end = start.add(Duration(days: days));
    final charges = <UpcomingCharge>[];
    for (final subscription in subscriptions) {
      if (subscription.status != SubscriptionStatus.active) continue;
      var due = subscription.nextBillingDate;
      if (due.isBefore(start)) {
        final interval = _cycleDuration(subscription.cycle);
        final intervalMilliseconds = interval.inMilliseconds;
        final skipped =
            start.difference(due).inMilliseconds ~/ intervalMilliseconds;
        due = due.add(
          Duration(milliseconds: intervalMilliseconds * (skipped + 1)),
        );
      }
      while (!due.isAfter(end)) {
        charges.add(UpcomingCharge(subscription: subscription, dueDate: due));
        due = due.add(_cycleDuration(subscription.cycle));
      }
    }
    charges.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return charges;
  }

  static Map<String, double> categoryTotals(
    Iterable<Subscription> subscriptions,
  ) {
    final totals = <String, double>{};
    for (final subscription in subscriptions) {
      if (subscription.status != SubscriptionStatus.active) continue;
      totals.update(
        subscription.category,
        (value) => value + monthlyAmount(subscription),
        ifAbsent: () => monthlyAmount(subscription),
      );
    }
    return totals;
  }

  static Map<String, double> cardTotals(
    Iterable<Subscription> subscriptions,
    Iterable<VaultCard> cards,
  ) {
    final names = {for (final card in cards) card.id: card.name};
    final totals = <String, double>{};
    for (final subscription in subscriptions) {
      if (subscription.status != SubscriptionStatus.active) continue;
      final key = names[subscription.cardId] ?? 'Unlinked';
      totals.update(
        key,
        (value) => value + monthlyAmount(subscription),
        ifAbsent: () => monthlyAmount(subscription),
      );
    }
    return totals;
  }

  static bool isLuhnValid(String input) {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 13 || digits.length > 19) return false;
    var sum = 0;
    var doubleDigit = false;
    for (var i = digits.length - 1; i >= 0; i--) {
      var digit = digits.codeUnitAt(i) - 48;
      if (doubleDigit) {
        digit *= 2;
        if (digit > 9) digit -= 9;
      }
      sum += digit;
      doubleDigit = !doubleDigit;
    }
    return sum % 10 == 0;
  }

  static bool isPaymentNumberValid(String input) =>
      isLuhnValid(input) || isPakistanMobileNumberValid(input);

  static bool isPakistanMobileNumberValid(String input) {
    final value = input.replaceAll(RegExp(r'[\s()-]'), '');
    if (value.startsWith('+92')) {
      return RegExp(r'^3\d{9}$').hasMatch(value.substring(3));
    }
    if (value.startsWith('0092')) {
      return RegExp(r'^3\d{9}$').hasMatch(value.substring(4));
    }
    return RegExp(r'^03\d{9}$').hasMatch(value);
  }

  static Duration _cycleDuration(BillingCycle cycle) {
    switch (cycle) {
      case BillingCycle.weekly:
        return const Duration(days: 7);
      case BillingCycle.monthly:
        return const Duration(days: 30);
      case BillingCycle.quarterly:
        return const Duration(days: 91);
      case BillingCycle.yearly:
        return const Duration(days: 365);
    }
  }
}
