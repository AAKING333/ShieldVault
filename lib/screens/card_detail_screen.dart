import 'package:flutter/material.dart';
import 'package:shieldvault/app.dart';

import '../controllers/vault_controller.dart';
import '../data/models.dart';
import '../data/planning.dart';
import '../widgets/app_widgets.dart';
import '../widgets/sensitive_value.dart';
import 'card_form_screen.dart';
import 'subscription_form_screen.dart';

class CardDetailScreen extends StatefulWidget {
  const CardDetailScreen({super.key, required this.cardId});

  final String cardId;

  @override
  State<CardDetailScreen> createState() => _CardDetailScreenState();
}

class _CardDetailScreenState extends State<CardDetailScreen> {
  late final VaultController _controller;
  late Future<(VaultCard?, List<Subscription>)> _data;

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

  Future<(VaultCard?, List<Subscription>)> _load() async {
    final repository = _controller.repository;
    final card = await repository.getCard(widget.cardId);
    final subscriptions = await repository.getSubscriptions();
    return (
      card,
      subscriptions.where((item) => item.cardId == widget.cardId).toList(),
    );
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _data = next;
    });
    await next;
  }

  Future<void> _delete(VaultCard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete encrypted card?'),
        content: Text(
          '${card.name} and its number will be removed. Linked subscriptions will become unlinked but will not be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _controller.deleteCard(card.id);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final controller = VaultScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Card details'),
        actions: [
          FutureBuilder(
            future: _data,
            builder: (context, snapshot) {
              final card = snapshot.data?.$1;
              if (card == null) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Edit card',
                onPressed: () => Navigator.of(context)
                    .push(
                      MaterialPageRoute(
                        builder: (_) =>
                            CardFormScreen(kind: card.kind, card: card),
                      ),
                    )
                    .then((_) => _refresh()),
                icon: const Icon(Icons.edit_outlined),
              );
            },
          ),
        ],
      ),
      body: FutureBuilder(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Center(
              child: CircularProgressIndicator(color: AppTheme.violet),
            );
          }
          final card = snapshot.data?.$1;
          if (card == null) {
            return const EmptyState(
              icon: Icons.credit_card_off_outlined,
              title: 'Card removed',
              message: 'This encrypted record no longer exists.',
            );
          }
          final subscriptions = snapshot.data!.$2;
          final days = card.expiryDate == null
              ? null
              : Planning.daysUntil(card.expiryDate!);
          final risk = Planning.cardNeedsAttention(card);
          return ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(card.colorValue),
                      Color(card.colorValue).withValues(alpha: 0.62),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(23),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          card.kind == CardKind.official
                              ? Icons.badge_outlined
                              : Icons.credit_card_rounded,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            card.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        StatusPill(
                          card.status.name.toUpperCase(),
                          color: card.status == CardStatus.active
                              ? AppTheme.cyan
                              : AppTheme.danger,
                        ),
                      ],
                    ),
                    const SizedBox(height: 25),
                    Text(
                      card.maskedNumber,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (card.holderName != null)
                          Text(
                            card.holderName!.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        if (card.expiryDate != null)
                          Text(
                            'VALID ${card.expiryMonth!.toString().padLeft(2, '0')}/${card.expiryYear!.toString().substring(2)}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (risk) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.warning.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.warning.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppTheme.warning,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          card.status != CardStatus.active
                              ? 'Linked subscriptions are flagged because this card is ${card.status.name}.'
                              : days != null && days < 0
                              ? 'This card has expired. Linked subscriptions are flagged.'
                              : 'This card is ${Planning.expiryLabel(card).toLowerCase()}. Linked subscriptions are flagged.',
                          style: TextStyle(
                            color: AppTheme.warning,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SensitiveValue(
                label: 'Encrypted number',
                value: card.number,
                masked: card.maskedNumber,
              ),
              SizedBox(height: 12),
              GlassCard(
                child: Column(
                  children: [
                    _detailRow('Issuer', card.issuer ?? 'Not specified'),
                    _detailRow('Holder', card.holderName ?? 'Not specified'),
                    _detailRow(
                      'Expiry',
                      card.expiryDate == null
                          ? 'No expiry'
                          : formatDate(card.expiryDate!),
                    ),
                    _detailRow('Status', card.status.name.toUpperCase()),
                    if (card.notes != null && card.notes!.isNotEmpty)
                      _detailRow('Private notes', card.notes!),
                  ],
                ),
              ),
              SizedBox(height: 20),
              SectionTitle(
                card.kind == CardKind.official
                    ? 'Renewal readiness'
                    : 'Linked subscriptions',
                trailing: card.kind == CardKind.payment
                    ? TextButton(
                        onPressed: _addSubscription,
                        child: Text('Add'),
                      )
                    : null,
              ),
              if (card.kind == CardKind.official)
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.checklist_rounded, color: AppTheme.cyan),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Reminders: ${controller.settings.reminderDays.join(', ')} days before expiry',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 14),
                      for (final item in card.checklist)
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.radio_button_unchecked_rounded,
                                color: AppTheme.muted,
                                size: 19,
                              ),
                              SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  item,
                                  style: TextStyle(fontSize: 12, height: 1.35),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (card.checklist.isEmpty)
                        Text(
                          'Add this card with checklist guidance enabled.',
                          style: TextStyle(color: AppTheme.muted),
                        ),
                    ],
                  ),
                )
              else if (subscriptions.isEmpty)
                const EmptyState(
                  icon: Icons.link_off_rounded,
                  title: 'No linked subscriptions',
                  message:
                      'Link a service to see its charges and expiry risk here.',
                )
              else
                ...subscriptions.map(
                  (subscription) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.autorenew_rounded,
                      color: AppTheme.violet,
                    ),
                    title: Text(subscription.name),
                    subtitle: Text(
                      '${formatMoney(subscription.amount, controller.settings.currency)} • ${subscription.cycle.name}',
                    ),
                    trailing: subscription.status == SubscriptionStatus.active
                        ? StatusPill('ACTIVE', color: AppTheme.cyan)
                        : null,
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
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () => _delete(card),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: AppTheme.danger,
                ),
                label: Text(
                  'Delete card',
                  style: TextStyle(color: AppTheme.danger),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _addSubscription() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) =>
                SubscriptionFormScreen(initialCardId: widget.cardId),
          ),
        )
        .then((_) => _refresh());
  }

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            style: TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    ),
  );
}
