import 'package:flutter/material.dart';

import '../controllers/vault_controller.dart';
import '../data/models.dart';
import '../data/planning.dart';
import '../widgets/app_widgets.dart';
import 'subscription_form_screen.dart';

import 'package:shieldvault/app.dart';

class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  late final VaultController _controller;
  late Future<(List<VaultCard>, List<Subscription>)> _data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      _controller = VaultScope.of(context);
      _data = _load();
      _ready = true;
    }
  }

  bool _ready = false;

  Future<(List<VaultCard>, List<Subscription>)> _load() async {
    final repository = _controller.repository;
    return (await repository.getCards(), await repository.getSubscriptions());
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _data = next;
    });
    await next;
  }

  void _add() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SubscriptionFormScreen()))
        .then((_) => _refresh());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Card plans & budget')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: AppTheme.violet,
        icon: const Icon(Icons.add_link_rounded),
        label: const Text('Link plan'),
      ),
      body: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: CircularProgressIndicator(color: AppTheme.violet),
            );
          }
          if (snapshot.hasError) {
            return const EmptyState(
              icon: Icons.error_outline,
              title: 'Could not load plans',
              message: 'Lock and reopen the vault.',
            );
          }
          final (cards, subscriptions) = snapshot.data!;
          final active = subscriptions
              .where((item) => item.status == SubscriptionStatus.active)
              .toList();
          final monthly = Planning.monthlyTotal(active);
          final upcomingCharges = Planning.upcomingCharges(active);
          final upcoming = upcomingCharges.fold<double>(
            0,
            (sum, charge) => sum + charge.subscription.amount,
          );
          final categories = Planning.categoryTotals(active);
          final cardTotals = Planning.cardTotals(active, cards);
          final largest = categories.values.isEmpty
              ? 0.0
              : categories.values.reduce((a, b) => a > b ? a : b);
          final riskCount = active.where((item) {
            final card = cards.firstWhere(
              (value) => value.id == item.cardId,
              orElse: () => VaultCard(
                id: '',
                name: '',
                kind: CardKind.payment,
                number: '',
                createdAt: DateTime(0),
              ),
            );
            return item.cardId == null ||
                card.id.isEmpty ||
                Planning.cardNeedsAttention(card);
          }).length;
          return RefreshIndicator(
            onRefresh: _refresh,
            color: AppTheme.violet,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 100),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MONTHLY RUN-RATE',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                        ),
                      ),
                      SizedBox(height: 10),
                      Text(
                        formatMoney(monthly, _controller.settings.currency),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 31,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 7),
                      Text(
                        '${formatMoney(upcoming, _controller.settings.currency)} due in the next 30 days',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: _summary(
                              'Yearly forecast',
                              formatMoney(
                                Planning.yearlyForecast(active),
                                _controller.settings.currency,
                              ),
                            ),
                          ),
                          SizedBox(width: 16),
                          Expanded(
                            child: _summary(
                              'Active services',
                              '${active.length}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_controller.settings.monthlyBudget > 0) ...[
                  SizedBox(height: 16),
                  GlassCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Monthly budget',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Spacer(),
                            Text(
                              '${(monthly / _controller.settings.monthlyBudget * 100).round()}%',
                              style: TextStyle(
                                color:
                                    monthly > _controller.settings.monthlyBudget
                                    ? AppTheme.danger
                                    : AppTheme.cyan,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: (monthly / _controller.settings.monthlyBudget)
                              .clamp(0, 1)
                              .toDouble(),
                          color: monthly > _controller.settings.monthlyBudget
                              ? AppTheme.danger
                              : AppTheme.cyan,
                          backgroundColor: AppTheme.surfaceRaised,
                        ),
                        SizedBox(height: 8),
                        Text(
                          '${formatMoney(_controller.settings.monthlyBudget - monthly, _controller.settings.currency)} remaining',
                          style: TextStyle(color: AppTheme.muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
                if (riskCount > 0) ...[
                  SizedBox(height: 14),
                  Container(
                    padding: EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: AppTheme.warning.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: AppTheme.warning,
                          size: 20,
                        ),
                        SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            '$riskCount active plans use a card that is expiring, blocked, replaced or unlinked.',
                            style: TextStyle(
                              color: AppTheme.warning,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: 20),
                SectionTitle('Upcoming deductions'),
                if (upcoming == 0)
                  Text(
                    'No scheduled charges in the next 30 days.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  )
                else
                  GlassCard(
                    child: Column(
                      children: upcomingCharges.map((charge) {
                        final item = charge.subscription;
                        return Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.name,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                formatDate(charge.dueDate),
                                style: TextStyle(
                                  color: AppTheme.muted,
                                  fontSize: 10,
                                ),
                              ),
                              SizedBox(width: 8),
                              Text(
                                formatMoney(
                                  item.amount,
                                  _controller.settings.currency,
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                SizedBox(height: 20),
                SectionTitle('By card'),
                if (cardTotals.isEmpty)
                  Text(
                    'Link subscriptions to see per-card monthly totals.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  )
                else
                  GlassCard(
                    child: Column(
                      children: cardTotals.entries
                          .map(
                            (entry) => Padding(
                              padding: EdgeInsets.symmetric(vertical: 7),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.credit_card_rounded,
                                    color: AppTheme.muted,
                                    size: 18,
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      entry.key,
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  Text(
                                    formatMoney(
                                      entry.value,
                                      _controller.settings.currency,
                                    ),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                SizedBox(height: 20),
                SectionTitle('Category breakdown'),
                if (categories.isEmpty)
                  Text(
                    'No active category spending yet.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  )
                else
                  GlassCard(
                    child: Column(
                      children:
                          (categories.entries.toList()
                                ..sort((a, b) => b.value.compareTo(a.value)))
                              .map((entry) {
                                final highSpend =
                                    entry.value >= largest * 0.6 && monthly > 0;
                                return Padding(
                                  padding: EdgeInsets.symmetric(vertical: 7),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              entry.key,
                                              style: TextStyle(fontSize: 12),
                                            ),
                                          ),
                                          if (highSpend)
                                            Padding(
                                              padding: EdgeInsets.only(
                                                right: 6,
                                              ),
                                              child: StatusPill(
                                                'HIGH SPEND',
                                                color: AppTheme.warning,
                                              ),
                                            ),
                                          Text(
                                            formatMoney(
                                              entry.value,
                                              _controller.settings.currency,
                                            ),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 7),
                                      LinearProgressIndicator(
                                        value: monthly == 0
                                            ? 0
                                            : entry.value / monthly,
                                        color: highSpend
                                            ? AppTheme.warning
                                            : AppTheme.violet,
                                        backgroundColor: AppTheme.surfaceRaised,
                                      ),
                                    ],
                                  ),
                                );
                              })
                              .toList(),
                    ),
                  ),
                const SizedBox(height: 20),
                const SectionTitle('All subscriptions'),
                if (subscriptions.isEmpty)
                  EmptyState(
                    icon: Icons.autorenew_rounded,
                    title: 'No linked plans',
                    message: 'Connect a service to a payment card to forecast charges and flag expiry risk.',
                    action: OutlinedButton(
                      onPressed: _add,
                      child: const Text('Link first plan'),
                    ),
                  )
                else
                  ...subscriptions.map((subscription) {
                    final card = cards.firstWhere(
                      (value) => value.id == subscription.cardId,
                      orElse: () => VaultCard(
                        id: '',
                        name: 'Unlinked',
                        kind: CardKind.payment,
                        number: '',
                        createdAt: DateTime(0),
                      ),
                    );
                    final risky =
                        subscription.status == SubscriptionStatus.active &&
                        (subscription.cardId == null ||
                            card.id.isEmpty ||
                            Planning.cardNeedsAttention(card));
                    final unused =
                        subscription.status != SubscriptionStatus.active ||
                        subscription.nextBillingDate.isAfter(
                          DateTime.now().add(const Duration(days: 60)),
                        );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Material(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          leading: Icon(
                            Icons.autorenew_rounded,
                            color: risky ? AppTheme.warning : AppTheme.violet,
                          ),
                          title: Text(
                            subscription.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${card.id.isEmpty ? 'Unlinked' : card.name} • ${formatDate(subscription.nextBillingDate)}',
                          ),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatMoney(
                                  subscription.amount,
                                  _controller.settings.currency,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                unused
                                    ? 'REVIEW'
                                    : subscription.cycle.name.toUpperCase(),
                                style: TextStyle(
                                  color: unused
                                      ? AppTheme.warning
                                      : AppTheme.muted,
                                  fontSize: 8,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          onTap: () => Navigator.of(context)
                              .push(
                                MaterialPageRoute(
                                  builder: (_) => SubscriptionFormScreen(
                                    subscription: subscription,
                                  ),
                                ),
                              )
                              .then((_) => _refresh()),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _summary(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 4),
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 10)),
    ],
  );
}
