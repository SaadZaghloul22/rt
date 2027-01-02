import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../state/ledger.dart';
import '../widgets/common.dart';
import '../widgets/currencies.dart';

/// New customer or supplier (returns its id), or edit an existing one.
class CustomerForm extends StatefulWidget {
  final Customer? customer;
  final Side _side;
  const CustomerForm({super.key, this.customer, Side side = Side.customer}) : _side = side;

  Side get side => customer?.side ?? _side;

  @override
  State<CustomerForm> createState() => CustomerFormState();
}

class CustomerFormState extends State<CustomerForm> {
  late final TextEditingController name;
  late final TextEditingController phone;
  late final TextEditingController note;
  final opening = TextEditingController();
  String? nameError;
  String? openingError;
  String currency = '';
  bool saving = false;

  bool get editing => widget.customer != null;

  @override
  void initState() {
    super.initState();
    final c = widget.customer;
    name = TextEditingController(text: c?.name ?? '');
    phone = TextEditingController(text: c?.phone ?? '');
    note = TextEditingController(text: c?.note ?? '');
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    note.dispose();
    opening.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final app = context.read<AppState>();
    final n = name.text.trim();
    int? open;
    if (opening.text.trim().isNotEmpty) open = parseAmount(opening.text, decimals: app.decimalsOf(currency));
    setState(() {
      nameError = n.isEmpty ? context.trs('name_needed', widget.side) : null;
      openingError = opening.text.trim().isNotEmpty && open == null ? context.tr('amount_bad') : null;
    });
    if (nameError != null || openingError != null || saving) return;
    setState(() => saving = true);
    final ledger = context.read<Ledger>();
    final nav = Navigator.of(context);
    final c = widget.customer;
    if (c != null) {
      await ledger.change((db) => db.updateCustomer(c.id, name: n, phone: phone.text, note: note.text));
      toast(tx(app.lang, 'saved'));
      nav.pop(c.id);
      return;
    }
    final first = open;
    final id = await ledger.change((db) async {
      final id = await db.addCustomer(side: widget.side, name: n, phone: phone.text, note: note.text);
      if (first != null) {
        await db.addEntry(
          customerId: id,
          kind: EntryKind.credit,
          amount: first,
          currency: currency,
          note: tx(app.lang, 'opening_note'),
          at: DateTime.now().millisecondsSinceEpoch,
        );
      }
      return id;
    });
    nav.pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(context.ts(editing ? 'edit_customer' : 'new_customer', widget.side))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          TextField(
            key: const Key('name'),
            controller: name,
            autofocus: !editing,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            maxLength: 60,
            decoration: InputDecoration(
              labelText: context.ts('customer_name', widget.side),
              prefixIcon: const Icon(Icons.person_outline_rounded),
              errorText: nameError,
              counterText: '',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('phone'),
            controller: phone,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹+\- ]'))],
            maxLength: 20,
            decoration: InputDecoration(
              labelText: context.t('phone'),
              helperText: context.ts('phone_help', widget.side),
              prefixIcon: const Icon(Icons.phone_iphone_rounded),
              counterText: '',
            ),
          ),
          if (!editing) ...[
            const SizedBox(height: 14),
            TextField(
              key: const Key('opening'),
              controller: opening,
              keyboardType: TextInputType.numberWithOptions(decimal: app.decimalsOf(currency) > 0),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹.,٫٬]'))],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: context.ts('opening', widget.side),
                helperText: context.ts('opening_help', widget.side),
                suffixText: app.symbolOf(currency),
                errorText: openingError,
                prefixIcon: const Icon(Icons.history_edu_rounded),
              ),
            ),
            if (app.extras.isNotEmpty) ...[
              const SizedBox(height: 4),
              CurrencyChips(
                value: currency,
                onChanged: (v) => setState(() {
                  currency = v;
                  openingError = null;
                }),
              ),
            ],
          ],
          const SizedBox(height: 14),
          TextField(
            key: const Key('customer-note'),
            controller: note,
            maxLength: 120,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => save(),
            decoration: InputDecoration(
              labelText: context.ts('customer_note', widget.side),
              prefixIcon: const Icon(Icons.sticky_note_2_outlined),
              counterText: '',
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(key: const Key('save-customer'), onPressed: saving ? null : save, child: Text(context.t('save'))),
        ],
      ),
    );
  }
}
