import 'package:flutter/material.dart';

import '../controllers/vault_controller.dart';
import '../core/renewal_notifications.dart';
import '../data/models.dart';
import '../data/planning.dart';
import '../widgets/app_widgets.dart';
import 'card_detail_screen.dart';
import 'subscription_form_screen.dart';

import 'package:shieldvault/app.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  late final VaultController _controller;
  late Future<(List<VaultCard>, List<Subscription>)> _data;
  int _tab = 0;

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

  Future<void> _setReminder(int days, bool selected) async {
    final values = _controller.settings.reminderDays.toList();
    if (selected) {
      values.add(days);
    } else {
      values.remove(days);
    }
    await _controller.saveSettings(
      _controller.settings.copyWith(reminderDays: values),
    );
    await _refresh();
  }

  Future<void> _enableNotifications(bool enabled) async {
    if (enabled) {
      final granted = await RenewalNotificationService.instance
          .requestPermission();
      if (!granted) {
        if (mounted) {
          showAppMessage(
            context,
            'Notification permission was not granted.',
            error: true,
          );
        }
        return;
      }
    }
    await _controller.saveSettings(
      _controller.settings.copyWith(notificationsEnabled: enabled),
    );
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Renewals & risks')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Official renewals')),
                ButtonSegment(value: 1, label: Text('Subscription risks')),
              ],
              selected: {_tab},
              onSelectionChanged: (value) =>
                  setState(() => _tab = value.single),
            ),
          ),
          Expanded(
            child: FutureBuilder(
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
                    title: 'Could not load alerts',
                    message: 'Lock and reopen the vault.',
                  );
                }
                final (cards, subscriptions) = snapshot.data!;
                final official =
                    cards
                        .where(
                          (card) =>
                              card.kind == CardKind.official &&
                              card.expiryDate != null,
                        )
                        .toList()
                      ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));
                if (_tab == 0) {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                    children: [
                      GlassCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.notifications_active_outlined,
                                  color: AppTheme.violet,
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'Local renewal reminders',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value:
                                      _controller.settings.notificationsEnabled,
                                  onChanged: _enableNotifications,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Choose alert stages. Notifications work offline and hide sensitive details on the lock screen.',
                              style: TextStyle(
                                color: AppTheme.muted,
                                fontSize: 11,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 7,
                              children: [60, 30, 14, 7, 3, 1].map((days) {
                                final selected = _controller
                                    .settings
                                    .reminderDays
                                    .contains(days);
                                return FilterChip(
                                  label: Text(
                                    days == 1 ? '24 hours' : '$days days',
                                  ),
                                  selected: selected,
                                  onSelected: (value) =>
                                      _setReminder(days, value),
                                  selectedColor: AppTheme.violet.withValues(
                                    alpha: 0.25,
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Android may delay inexact alarms because of battery optimization. Keep notifications and background activity allowed for reliable delivery.',
                              style: TextStyle(
                                color: AppTheme.hint,
                                fontSize: 9,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      if (official.isEmpty)
                        EmptyState(
                          icon: Icons.event_available_outlined,
                          title: 'No renewal schedules',
                          message: 'Add an expiry date to an official card to activate alerts.',
                        )
                      else
                        ...official.map(
                          (card) => _RenewalCard(
                            card: card,
                            onTap: () => Navigator.of(context)
                                .push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        CardDetailScreen(cardId: card.id),
                                  ),
                                )
                                .then((_) => _refresh()),
                          ),
                        ),
                    ],
                  );
                }
                final risks = subscriptions.where((subscription) {
                  if (subscription.status != SubscriptionStatus.active) {
                    return false;
                  }
                  final card = cards.firstWhere(
                    (item) => item.id == subscription.cardId,
                    orElse: () => VaultCard(
                      id: '',
                      name: '',
                      kind: CardKind.payment,
                      number: '',
                      createdAt: DateTime(0),
                    ),
                  );
                  return subscription.cardId == null ||
                      card.id.isEmpty ||
                      Planning.cardNeedsAttention(card);
                }).toList();
                return ListView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                  children: [
                    if (risks.isEmpty)
                      const EmptyState(
                        icon: Icons.verified_outlined,
                        title: 'No at-risk subscriptions',
                        message: 'Linked active services with safe cards appear here when a card expires, is blocked, replaced or unlinked.',
                      )
                    else ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.warning.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.warning.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Text(
                          '${risks.length} active subscription${risks.length == 1 ? '' : 's'} need attention. Update the billing card before the next charge.',
                          style: TextStyle(
                            color: AppTheme.warning,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ...risks.map((subscription) {
                        final card = cards.firstWhere(
                          (item) => item.id == subscription.cardId,
                          orElse: () => VaultCard(
                            id: '',
                            name: '',
                            kind: CardKind.payment,
                            number: '',
                            createdAt: DateTime(0),
                          ),
                        );
                        return Card(
                          child: ListTile(
                            leading: Icon(
                              Icons.warning_amber_rounded,
                              color: AppTheme.warning,
                            ),
                            title: Text(
                              subscription.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              card.id.isEmpty
                                  ? 'No billing card linked'
                                  : '${card.name} • ${Planning.expiryLabel(card)}',
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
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
                        );
                      }),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RenewalCard extends StatelessWidget {
  const _RenewalCard({required this.card, required this.onTap});

  final VaultCard card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final days = Planning.daysUntil(card.expiryDate!);
    final color = days < 0 || days <= 7
        ? AppTheme.danger
        : days <= 30
        ? AppTheme.warning
        : AppTheme.cyan;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${days < 0 ? 0 : days}',
                        style: TextStyle(
                          color: color,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        days < 0 ? 'OVERDUE' : 'DAYS',
                        style: TextStyle(
                          color: color,
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${formatDate(card.expiryDate!)} • ${card.status.name}',
                        style: TextStyle(color: AppTheme.muted, fontSize: 11),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${card.checklist.length} readiness items',
                        style: TextStyle(color: AppTheme.cyan, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
