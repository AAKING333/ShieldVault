import 'package:flutter/material.dart';
import 'package:shieldvault/app.dart';

import '../controllers/vault_controller.dart';
import '../data/models.dart';
import '../data/planning.dart';
import '../widgets/app_widgets.dart';
import 'card_detail_screen.dart';
import 'card_form_screen.dart';
import 'document_scan_screen.dart';
import 'document_viewer_screen.dart';

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key});

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  late final VaultController _controller;
  late Future<(List<VaultCard>, List<DocumentScan>)> _data;
  int _tab = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_controllerInitialized) {
      _controller = VaultScope.of(context);
      _data = _load();
      _controllerInitialized = true;
    }
  }

  bool _controllerInitialized = false;

  Future<(List<VaultCard>, List<DocumentScan>)> _load() async {
    final repository = _controller.repository;
    return (await repository.getCards(), await repository.getDocuments());
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _data = next;
    });
    await next;
  }

  void _add() {
    if (_tab == 2) {
      _scan();
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => CardFormScreen(
              kind: _tab == 0 ? CardKind.official : CardKind.payment,
            ),
          ),
        )
        .then((_) => _refresh());
  }

  Future<void> _scan() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const DocumentScanScreen()));
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Encrypted vault')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: AppTheme.violet,
        icon: Icon(
          _tab == 2 ? Icons.document_scanner_outlined : Icons.add_rounded,
        ),
        label: Text(_tab == 2 ? 'Scan' : 'Add card'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Official')),
                ButtonSegment(value: 1, label: Text('Payment')),
                ButtonSegment(value: 2, label: Text('Documents')),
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
                  return EmptyState(
                    icon: Icons.lock_outline,
                    title: 'Vault locked',
                    message: 'Re-authenticate to load encrypted records.',
                  );
                }
                final (cards, documents) = snapshot.data!;
                final visible = _tab == 2
                    ? documents
                    : cards
                          .where(
                            (card) =>
                                card.kind ==
                                (_tab == 0
                                    ? CardKind.official
                                    : CardKind.payment),
                          )
                          .toList();
                if (visible.isEmpty) {
                  return EmptyState(
                    icon: _tab == 2
                        ? Icons.document_scanner_outlined
                        : Icons.credit_card_off_outlined,
                    title: _tab == 2
                        ? 'No document scans yet'
                        : 'No ${_tab == 0 ? 'official' : 'payment'} cards yet',
                    message: _tab == 2
                        ? 'Scan an ID, license or certificate. Images are encrypted before storage.'
                        : 'Add a card to track expiry, linked subscriptions and spending.',
                    action: OutlinedButton(
                      onPressed: _add,
                      child: Text(_tab == 2 ? 'Scan document' : 'Add card'),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: _refresh,
                  color: AppTheme.violet,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 100),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final item = visible[index];
                      if (item is VaultCard) {
                        return _CardTile(card: item, onTap: _openCard);
                      }
                      return _DocumentTile(
                        document: item as DocumentScan,
                        onTap: _openDocument,
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openCard(VaultCard card) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (_) => CardDetailScreen(cardId: card.id)),
        )
        .then((_) => _refresh());
  }

  void _openDocument(DocumentScan document) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DocumentViewerScreen(documentId: document.id),
      ),
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({required this.card, required this.onTap});

  final VaultCard card;
  final ValueChanged<VaultCard> onTap;

  @override
  Widget build(BuildContext context) {
    final days = card.expiryDate == null
        ? null
        : Planning.daysUntil(card.expiryDate!);
    final warning = Planning.cardNeedsAttention(card);
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => onTap(card),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Color(card.colorValue).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  card.kind == CardKind.official
                      ? Icons.badge_outlined
                      : Icons.credit_card_rounded,
                  color: Color(card.colorValue),
                ),
              ),
              const SizedBox(width: 13),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      card.maskedNumber,
                      style: TextStyle(
                        color: AppTheme.muted,
                        fontSize: 12,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        if (warning) ...[
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 13,
                            color: days != null && days <= 7
                                ? AppTheme.danger
                                : AppTheme.warning,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          Planning.expiryLabel(card),
                          style: TextStyle(
                            color: warning ? AppTheme.warning : AppTheme.muted,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppTheme.muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentTile extends StatelessWidget {
  const _DocumentTile({required this.document, required this.onTap});

  final DocumentScan document;
  final ValueChanged<DocumentScan> onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => onTap(document),
        borderRadius: BorderRadius.circular(18),
        child: ListTile(
          contentPadding: const EdgeInsets.all(14),
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppTheme.cyan.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.description_outlined, color: AppTheme.cyan),
          ),
          title: Text(
            document.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(
              '${document.category.name.toUpperCase()} • ${formatDate(document.createdAt)}',
              style: TextStyle(color: AppTheme.muted, fontSize: 11),
            ),
          ),
          trailing: Icon(Icons.fingerprint_rounded, color: AppTheme.muted),
        ),
      ),
    );
  }
}
