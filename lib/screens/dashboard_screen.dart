import 'package:flutter/material.dart';
import 'package:shieldvault/app.dart';

import '../controllers/vault_controller.dart';
import '../data/models.dart';
import '../data/planning.dart';
import '../widgets/app_widgets.dart';
import 'card_form_screen.dart';
import 'document_scan_screen.dart';
import 'help_chat_screen.dart';
import 'subscription_form_screen.dart';
import 'vault_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final VaultController _controller;
  late Future<(List<VaultCard>, List<DocumentScan>, List<Subscription>)> _data;

  @override
  void initState() {
    super.initState();
    _controller = VaultScope.read(context);
    _data = _load();
  }

  Future<(List<VaultCard>, List<DocumentScan>, List<Subscription>)>
  _load() async {
    final repository = _controller.repository;
    final cards = await repository.getCards();
    final documents = await repository.getDocuments();
    final subscriptions = await repository.getSubscriptions();
    return (cards, documents, subscriptions);
  }

  Future<void> _refresh() async {
    final data = _load();
    setState(() {
      _data = data;
    });
    await data;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ShieldVault'),
        actions: [
          IconButton(
            tooltip: 'Help & guide',
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const HelpChatScreen())),
            icon: const Icon(Icons.support_agent_rounded),
          ),
          IconButton(
            tooltip: 'Lock vault now',
            onPressed: () => _controller.lock(),
            icon: const Icon(Icons.lock_outline_rounded),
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
          if (snapshot.hasError) {
            return EmptyState(
              icon: Icons.error_outline,
              title: 'Vault unavailable',
              message: 'Lock and reopen the vault to retry.',
              action: OutlinedButton(
                onPressed: _refresh,
                child: const Text('Retry'),
              ),
            );
          }
          final (cards, documents, subscriptions) = snapshot.data!;
          return RefreshIndicator(
            onRefresh: _refresh,
            color: AppTheme.violet,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              children: [
                _SecureStatus(controller: _controller),
                const SizedBox(height: 18),
                _NextExpiry(cards: cards),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _StatTile(
                        value:
                            '${cards.where((card) => card.kind == CardKind.official).length}',
                        label: 'Official cards',
                        icon: Icons.badge_outlined,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatTile(
                        value: '${documents.length}',
                        label: 'Scans secured',
                        icon: Icons.document_scanner_outlined,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _StatTile(
                        value:
                            '${subscriptions.where((item) => item.status == SubscriptionStatus.active).length}',
                        label: 'Active plans',
                        icon: Icons.autorenew_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                SectionTitle(
                  'Quick actions',
                  trailing: TextButton(
                    onPressed: _openVault,
                    child: const Text('Open vault'),
                  ),
                ),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.55,
                  children: [
                    _QuickAction(
                      icon: Icons.add_card_outlined,
                      label: 'Add payment card',
                      color: AppTheme.violet,
                      onTap: () => _openCard(CardKind.payment),
                    ),
                    _QuickAction(
                      icon: Icons.badge_outlined,
                      label: 'Add official card',
                      color: AppTheme.cyan,
                      onTap: () => _openCard(CardKind.official),
                    ),
                    _QuickAction(
                      icon: Icons.document_scanner_outlined,
                      label: 'Scan document',
                      color: Color(0xFF60A5FA),
                      onTap: _scan,
                    ),
                    _QuickAction(
                      icon: Icons.link_rounded,
                      label: 'Link subscription',
                      color: AppTheme.warning,
                      onTap: _linkSubscription,
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const SectionTitle('30-day outlook'),
                _Outlook(cards: cards, subscriptions: subscriptions),
                const SizedBox(height: 20),
                GlassCard(
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.cyan.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(Icons.shield_rounded, color: AppTheme.cyan),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Offline by design',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'No cloud sync, telemetry, ads or plaintext database.',
                              style: TextStyle(
                                color: AppTheme.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openVault() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const VaultScreen()))
        .then((_) => _refresh());
  }

  void _openCard(CardKind kind) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => CardFormScreen(kind: kind)))
        .then((_) => _refresh());
  }

  Future<void> _scan() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const DocumentScanScreen()));
    await _refresh();
  }

  void _linkSubscription() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SubscriptionFormScreen()))
        .then((_) => _refresh());
  }
}

class _SecureStatus extends StatelessWidget {
  const _SecureStatus({required this.controller});

  final VaultController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppTheme.cyan.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.cyan.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, color: AppTheme.cyan, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'Vault unlocked • locally encrypted',
              style: TextStyle(
                color: AppTheme.cyan,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            'SQLCipher',
            style: TextStyle(
              color: AppTheme.cyan.withValues(alpha: 0.65),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _NextExpiry extends StatelessWidget {
  const _NextExpiry({required this.cards});

  final List<VaultCard> cards;

  @override
  Widget build(BuildContext context) {
    final official =
        cards
            .where(
              (card) =>
                  card.kind == CardKind.official && card.expiryDate != null,
            )
            .toList()
          ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));
    if (official.isEmpty) {
      return GlassCard(
        child: Row(
          children: [
            Icon(
              Icons.event_available_outlined,
              color: AppTheme.muted,
              size: 34,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Add an official card to start renewal tracking.',
                style: TextStyle(color: AppTheme.muted),
              ),
            ),
          ],
        ),
      );
    }
    final card = official.first;
    final days = Planning.daysUntil(card.expiryDate!);
    final color = days < 0
        ? AppTheme.danger
        : days <= 7
        ? AppTheme.warning
        : AppTheme.cyan;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(card.colorValue),
            Color(card.colorValue).withValues(alpha: 0.55),
          ],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.event_outlined, color: Colors.white70),
              const SizedBox(width: 8),
              const Text(
                'NEXT RENEWAL',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              StatusPill(days < 0 ? 'Expired' : '$days days', color: color),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            card.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${card.issuer ?? 'Official document'} • ${formatDate(card.expiryDate!)}',
            style: const TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 18),
          LinearProgressIndicator(
            value: days < 0
                ? 0
                : (1 - (days / 365)).clamp(0.04, 1.0).toDouble(),
            backgroundColor: Colors.white.withValues(alpha: 0.18),
            valueColor: const AlwaysStoppedAnimation(Colors.white),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    required this.icon,
  });

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.violet, size: 21),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.muted, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color, size: 24),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Outlook extends StatelessWidget {
  const _Outlook({required this.cards, required this.subscriptions});

  final List<VaultCard> cards;
  final List<Subscription> subscriptions;

  @override
  Widget build(BuildContext context) {
    final controller = VaultScope.of(context);
    final active = subscriptions.where(
      (item) => item.status == SubscriptionStatus.active,
    );
    final cardIds = cards.map((card) => card.id).toSet();
    final affected = active.where((item) {
      if (item.cardId == null || !cardIds.contains(item.cardId)) {
        return true;
      }
      final card = cards.firstWhere((card) => card.id == item.cardId);
      return Planning.cardNeedsAttention(card);
    }).length;
    return GlassCard(
      child: Column(
        children: [
          _outlookRow(
            'Due in 30 days',
            formatMoney(
              Planning.upcomingTotal(active),
              controller.settings.currency,
            ),
            AppTheme.cyan,
          ),
          const Divider(height: 22),
          _outlookRow(
            'Monthly run-rate',
            formatMoney(
              Planning.monthlyTotal(active),
              controller.settings.currency,
            ),
            AppTheme.text,
          ),
          const Divider(height: 22),
          _outlookRow(
            'At-risk subscriptions',
            '$affected',
            affected > 0 ? AppTheme.warning : AppTheme.muted,
          ),
        ],
      ),
    );
  }

  Widget _outlookRow(String label, String value, Color color) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(color: AppTheme.muted, fontSize: 13),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    ],
  );
}
