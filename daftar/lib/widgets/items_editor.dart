import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../l10n/strings.dart';

/// The text fields of one invoice line.
class ItemRow {
  final TextEditingController name;
  final TextEditingController qty;
  final TextEditingController price;
  final focus = FocusNode();

  ItemRow({String name = '', String qty = '1', String price = ''})
      : name = TextEditingController(text: name),
        qty = TextEditingController(text: qty),
        price = TextEditingController(text: price);

  factory ItemRow.of(Item i, int decimals) =>
      ItemRow(name: i.name, qty: qtyText(i.qty), price: i.price == 0 ? '' : amountInput(i.price, decimals: decimals));

  bool get blank => name.text.trim().isEmpty && price.text.trim().isEmpty;

  /// The line as typed; null while the price or quantity is not a usable number.
  Item? item(int decimals) {
    final q = qty.text.trim().isEmpty ? unit : parseAmount(qty.text, decimals: 3);
    final p = parseAmount(price.text, decimals: decimals);
    return q == null || p == null ? null : Item(name: name.text.trim(), qty: q, price: p);
  }

  void dispose() {
    name.dispose();
    qty.dispose();
    price.dispose();
    focus.dispose();
  }
}

/// Lines of an invoice: what, how many, the price of one. [onChanged] runs on every edit.
class ItemsEditor extends StatelessWidget {
  final List<ItemRow> rows;
  final List<Item> usual;
  final int decimals;
  final String symbol;

  /// Marks lines without a usable price, after the owner tried to save.
  final bool showErrors;
  final VoidCallback onChanged;
  final VoidCallback onAdd;
  final ValueChanged<Item> onPick;
  final ValueChanged<ItemRow> onRemove;
  const ItemsEditor({
    super.key,
    required this.rows,
    required this.usual,
    required this.decimals,
    required this.symbol,
    required this.showErrors,
    required this.onChanged,
    required this.onAdd,
    required this.onPick,
    required this.onRemove,
  });

  static final _digits = [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹.,٫٬]'))];

  @override
  Widget build(BuildContext context) {
    final used = {for (final r in rows) r.name.text.trim()};
    final offer = usual.where((i) => !used.contains(i.name)).take(8).toList();
    InputDecoration box(String label, {bool bad = false}) => InputDecoration(
          labelText: label,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          enabledBorder: bad ? OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.debt(context), width: 1.6)) : null,
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, r) in rows.indexed)
        Padding(
          key: ObjectKey(r),
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(
              flex: 10,
              child: TextField(
                key: Key('item-name-$i'),
                controller: r.name,
                focusNode: r.focus,
                textInputAction: TextInputAction.next,
                inputFormatters: [LengthLimitingTextInputFormatter(60)],
                onChanged: (_) => onChanged(),
                decoration: box(context.t('item')),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 5,
              child: TextField(
                key: Key('item-qty-$i'),
                controller: r.qty,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: _digits,
                textInputAction: TextInputAction.next,
                onChanged: (_) => onChanged(),
                decoration: box(context.t('qty')),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 7,
              child: TextField(
                key: Key('item-price-$i'),
                controller: r.price,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.numberWithOptions(decimal: decimals > 0),
                inputFormatters: _digits,
                textInputAction: TextInputAction.done,
                onChanged: (_) => onChanged(),
                decoration: box(context.t('price'), bad: showErrors && !r.blank && r.item(decimals) == null),
              ),
            ),
            IconButton(
              key: Key('item-remove-$i'),
              tooltip: context.t('items_remove'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () => onRemove(r),
            ),
          ]),
        ),
      if (offer.isNotEmpty) ...[
        Text(context.t('items_usual'), style: TextStyle(fontSize: 12.5, color: Theme.of(context).hintColor)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (final i in offer)
            ActionChip(
              key: Key('usual-${i.name}'),
              visualDensity: VisualDensity.compact,
              label: Text('${i.name}  ${amountText(i.price, decimals: decimals)}'),
              onPressed: () => onPick(i),
            ),
        ]),
      ],
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          key: const Key('item-add'),
          onPressed: onAdd,
          icon: const Icon(Icons.add_rounded),
          label: Text(context.t('items_more')),
        ),
      ),
    ]);
  }
}
