import 'package:flutter/material.dart';

import '../data/models.dart';
import '../widgets/app_widgets.dart';

import 'package:shieldvault/app.dart';

class SubscriptionFormScreen extends StatefulWidget {
  const SubscriptionFormScreen({
    super.key,
    this.subscription,
    this.initialCardId,
  });

  final Subscription? subscription;
  final String? initialCardId;

  @override
  State<SubscriptionFormScreen> createState() => _SubscriptionFormScreenState();
}

class _SubscriptionFormScreenState extends State<SubscriptionFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  late final Future<List<VaultCard>> _cards;
  String _category = 'Entertainment';
  late BillingCycle _cycle;
  late DateTime _nextBilling;
  String? _cardId;
  late SubscriptionStatus _status;
  bool _saving = false;

  static const _categories = [
    'Entertainment',
    'Software',
    'Shopping',
    'Food',
    'Health',
    'Finance',
    'Education',
    'Other',
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      final controller = VaultScope.of(context);
      _cards = controller.repository.getCards();
      _ready = true;
    }
  }

  bool _ready = false;

  @override
  void initState() {
    super.initState();
    final subscription = widget.subscription;
    _name.text = subscription?.name ?? '';
    _amount.text = subscription?.amount.toString() ?? '';
    _category = subscription?.category ?? 'Entertainment';
    _cycle = subscription?.cycle ?? BillingCycle.monthly;
    _nextBilling =
        subscription?.nextBillingDate ??
        DateTime.now().add(const Duration(days: 7));
    _cardId = subscription?.cardId ?? widget.initialCardId;
    _status = subscription?.status ?? SubscriptionStatus.active;
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _nextBilling.isBefore(DateTime.now())
          ? DateTime.now()
          : _nextBilling,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (date != null) setState(() => _nextBilling = date);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final amount = double.parse(_amount.text.trim());
    final controller = VaultScope.of(context);
    final previous = widget.subscription;
    final subscription = Subscription(
      id: previous?.id ?? '',
      name: _name.text.trim(),
      category: _category,
      amount: amount,
      cycle: _cycle,
      nextBillingDate: _nextBilling,
      cardId: _cardId,
      status: _status,
      notes: previous?.notes,
      createdAt: previous?.createdAt ?? DateTime.now(),
    );
    try {
      if (previous == null) {
        await controller.saveSubscription(
          Subscription.newSubscription(
            name: subscription.name,
            category: subscription.category,
            amount: subscription.amount,
            cycle: subscription.cycle,
            nextBillingDate: subscription.nextBillingDate,
            cardId: subscription.cardId,
            status: subscription.status,
          ),
        );
      } else {
        await controller.saveSubscription(subscription);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        showAppMessage(context, 'Could not save this plan.', error: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final subscription = widget.subscription;
    if (subscription == null) return;
    final controller = VaultScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete subscription?'),
        content: Text(
          '${subscription.name} will be removed from the encrypted budget plan.',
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
    await controller.deleteSubscription(subscription.id);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = VaultScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.subscription == null
              ? 'Link subscription'
              : 'Edit subscription',
        ),
        actions: widget.subscription == null
            ? null
            : [
                IconButton(
                  onPressed: _delete,
                  icon: Icon(Icons.delete_outline, color: AppTheme.danger),
                ),
              ],
      ),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Service name',
                hintText: 'Netflix, Spotify, cloud tool…',
              ),
              validator: (value) => (value ?? '').trim().isEmpty
                  ? 'Enter the service name.'
                  : null,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Amount (${controller.settings.currency})',
                    ),
                    validator: (value) {
                      final amount = double.tryParse((value ?? '').trim());
                      return amount == null || amount <= 0
                          ? 'Enter a valid amount.'
                          : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<BillingCycle>(
                    initialValue: _cycle,
                    decoration: const InputDecoration(
                      labelText: 'Billing cycle',
                    ),
                    items: BillingCycle.values
                        .map(
                          (cycle) => DropdownMenuItem(
                            value: cycle,
                            child: Text(cycle.name.toUpperCase()),
                          ),
                        )
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _cycle = value ?? BillingCycle.monthly),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: _categories
                  .map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(category),
                    ),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => _category = value ?? 'Other'),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<VaultCard>>(
              future: _cards,
              builder: (context, snapshot) {
                final cards = (snapshot.data ?? [])
                    .where((card) => card.kind == CardKind.payment)
                    .toList();
                final selected = cards.any((card) => card.id == _cardId)
                    ? _cardId
                    : null;
                return DropdownButtonFormField<String>(
                  initialValue: selected,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Billing card'),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Unlinked'),
                    ),
                    ...cards.map(
                      (card) => DropdownMenuItem(
                        value: card.id,
                        child: Text(
                          '${card.name} • ${card.last4}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _cardId = value),
                );
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<SubscriptionStatus>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Plan status'),
              items: const [
                DropdownMenuItem(
                  value: SubscriptionStatus.active,
                  child: Text('Active'),
                ),
                DropdownMenuItem(
                  value: SubscriptionStatus.paused,
                  child: Text('Paused'),
                ),
                DropdownMenuItem(
                  value: SubscriptionStatus.cancelled,
                  child: Text('Cancelled'),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _status = value ?? SubscriptionStatus.active),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              tileColor: AppTheme.surfaceRaised,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: Icon(Icons.event_rounded, color: AppTheme.violet),
              title: const Text('Next billing date'),
              subtitle: Text(formatDate(_nextBilling)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _pickDate,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const CircularProgressIndicator()
                  : const Text('Save encrypted plan'),
            ),
          ],
        ),
      ),
    );
  }
}
