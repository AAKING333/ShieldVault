import 'package:flutter/material.dart';
import 'package:shieldvault/app.dart';

import '../data/models.dart';
import '../data/planning.dart';
import '../widgets/app_widgets.dart';

class CardFormScreen extends StatefulWidget {
  const CardFormScreen({super.key, required this.kind, this.card});

  final CardKind kind;
  final VaultCard? card;

  @override
  State<CardFormScreen> createState() => _CardFormScreenState();
}

class _CardFormScreenState extends State<CardFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _issuer = TextEditingController();
  final _holder = TextEditingController();
  final _number = TextEditingController();
  final _notes = TextEditingController();
  late int? _month;
  late int? _year;
  late CardStatus _status;
  late int _color;
  bool _saving = false;
  String? _error;

  static const _colors = [
    0xFF7C5CFC,
    0xFF2DD4BF,
    0xFF3B82F6,
    0xFFF59E0B,
    0xFFEC4899,
    0xFF64748B,
  ];
  static const _officialChecklist = [
    'Confirm current photo and size requirements',
    'Gather original supporting documents',
    'Arrange the renewal fee or receipt',
    'Book an appointment if required',
    'Carry a copy of the expiring card',
    'Complete biometrics or interview requirements',
  ];

  @override
  void initState() {
    super.initState();
    final card = widget.card;
    _name.text = card?.name ?? '';
    _issuer.text = card?.issuer ?? '';
    _holder.text = card?.holderName ?? '';
    _number.text = card?.number ?? '';
    _notes.text = card?.notes ?? '';
    _month = card?.expiryMonth;
    _year = card?.expiryYear;
    _status = card?.status ?? CardStatus.active;
    _color = card?.colorValue ?? _colors.first;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (widget.kind == CardKind.payment && (_month == null || _year == null)) {
      setState(() => _error = 'Select the card expiry month and year.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final previous = widget.card;
    final card = VaultCard(
      id: previous?.id ?? '',
      name: _name.text.trim(),
      kind: widget.kind,
      issuer: _issuer.text.trim().isEmpty ? null : _issuer.text.trim(),
      holderName: _holder.text.trim().isEmpty ? null : _holder.text.trim(),
      number: previous != null && _number.text.trim().isEmpty
          ? previous.number
          : _number.text.trim(),
      expiryMonth: _month,
      expiryYear: _year,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      colorValue: _color,
      status: _status,
      checklist:
          previous?.checklist ??
          (widget.kind == CardKind.official ? _officialChecklist : const []),
      createdAt: previous?.createdAt ?? DateTime.now(),
    );
    final controller = VaultScope.of(context);
    try {
      if (previous == null) {
        await controller.saveCard(
          VaultCard.newCard(
            name: card.name,
            kind: card.kind,
            number: card.number,
            issuer: card.issuer,
            holderName: card.holderName,
            expiryMonth: card.expiryMonth,
            expiryYear: card.expiryYear,
            notes: card.notes,
            colorValue: card.colorValue,
            status: card.status,
            checklist: card.checklist,
          ),
        );
      } else {
        await controller.saveCard(card);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save the encrypted card.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _issuer.dispose();
    _holder.dispose();
    _number.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final years = List.generate(26, (index) => DateTime.now().year - 5 + index);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.card == null ? 'Add ${widget.kind.name} card' : 'Edit card',
        ),
      ),
      body: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Card appearance',
                    style: TextStyle(color: AppTheme.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: _colors.map((color) {
                      final selected = _color == color;
                      return Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: GestureDetector(
                          onTap: () => setState(() => _color = color),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: selected
                                    ? Colors.white
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                            child: selected
                                ? const Icon(Icons.check_rounded, size: 18)
                                : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: widget.kind == CardKind.official
                    ? 'Document name (e.g. CNIC)'
                    : 'Card label (e.g. HBL Visa)',
              ),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Enter a name.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _issuer,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: widget.kind == CardKind.official
                    ? 'Issuing authority'
                    : 'Bank / issuer',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _holder,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Holder name (optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _number,
              maxLength: 24,
              keyboardType: widget.kind == CardKind.payment
                  ? TextInputType.phone
                  : TextInputType.number,
              style: const TextStyle(letterSpacing: 1),
              decoration: InputDecoration(
                labelText: widget.kind == CardKind.official
                    ? 'ID / document number'
                    : 'Card number / PK mobile number',
                helperText: widget.kind != CardKind.payment
                    ? 'Encrypted immediately on save. Never enter a CVV.'
                    : widget.card == null
                    ? 'Card: 13–19 digits, e.g. 4111 1111 1111 1111\nPK mobile: 0300 1234567 or +92 300 1234567'
                    : 'Leave blank to keep the stored number.\nCard: 13–19 digits or PK mobile: 03XXXXXXXXX',
                helperMaxLines: widget.kind == CardKind.payment ? 3 : null,
                counterText: '',
              ),
              validator: (value) {
                final input = (value ?? '').trim();
                if (widget.card != null && input.isEmpty) return null;
                if (input.isEmpty) return 'Enter the number.';
                if (widget.kind == CardKind.payment &&
                    !Planning.isPaymentNumberValid(input)) {
                  return 'Use a valid card number or PK mobile (03XXXXXXXXX).';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            const Text('Expiry', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _month,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Month'),
                    items: List.generate(
                      12,
                      (index) => DropdownMenuItem(
                        value: index + 1,
                        child: Text(
                          DateTime(
                            2000,
                            index + 1,
                          ).month.toString().padLeft(2, '0'),
                        ),
                      ),
                    ),
                    onChanged: (value) => setState(() => _month = value),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _year,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Year'),
                    items: years
                        .map(
                          (year) => DropdownMenuItem(
                            value: year,
                            child: Text('$year'),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => _year = value),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<CardStatus>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Card status'),
              items: const [
                DropdownMenuItem(
                  value: CardStatus.active,
                  child: Text('Active'),
                ),
                DropdownMenuItem(
                  value: CardStatus.blocked,
                  child: Text('Blocked — alert linked accounts'),
                ),
                DropdownMenuItem(
                  value: CardStatus.replaced,
                  child: Text('Replaced — alert linked accounts'),
                ),
              ],
              onChanged: (value) =>
                  setState(() => _status = value ?? CardStatus.active),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Private notes (optional)',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(_error!, style: TextStyle(color: AppTheme.danger)),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const CircularProgressIndicator()
                  : const Text('Save to encrypted vault'),
            ),
            const SizedBox(height: 10),
            Text(
              'Full numbers remain masked in lists. No CVV, PIN or magnetic-stripe data is stored.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}
