import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/countries.dart';
import '../data/currencies.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';

/// Currencies people most often mix with their own, listed first.
const _common = ['USD', 'SAR', 'EUR', 'TRY', 'AED', 'EGP', 'YER'];

/// Lets the owner pick another currency, or name their own unit. Returns its code.
Future<String?> pickCurrency(BuildContext context) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CurrencyPicker(),
    );

class _CurrencyPicker extends StatelessWidget {
  const _CurrencyPicker();

  Future<void> _custom(BuildContext context) async {
    final nav = Navigator.of(context);
    final name = await showDialog<String>(context: context, builder: (_) => const _CustomName());
    final code = name == null ? null : customCurrency(name);
    if (code != null) nav.pop(code);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final own = app.country.currency;
    final list = [
      for (final code in _common) countries.firstWhere((c) => c.currency == code),
      for (final c in countries)
        if (!_common.contains(c.currency)) c,
    ].where((c) => c.currency != own).toList();
    // The list is built while laying out, where `context.t` cannot listen.
    final title = context.t('pick_currency');
    final custom = context.t('custom_currency');
    final customHelp = context.t('custom_currency_help');
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .7,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          ),
          ListTile(
            key: const Key('currency-custom'),
            leading: const _Mark(child: Icon(Icons.edit_rounded, size: 20)),
            title: Text(custom),
            subtitle: Text(customHelp),
            onTap: () => _custom(context),
          ),
          const Divider(),
          for (final c in list)
            ListTile(
              key: Key('currency-${c.currency}'),
              leading: _Mark(
                child: FittedBox(
                  child: Text(currencyOf(c.currency).symbol(app.lang), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                ),
              ),
              title: Text(currencyOf(c.currency).name(app.lang)),
              subtitle: Text(c.currency),
              onTap: () => Navigator.pop(context, c.currency),
            ),
        ],
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  final Widget child;
  const _Mark({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: 46,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: child,
      );
}

class _CustomName extends StatefulWidget {
  const _CustomName();

  @override
  State<_CustomName> createState() => _CustomNameState();
}

class _CustomNameState extends State<_CustomName> {
  final name = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.t('custom_currency')),
        content: TextField(
          key: const Key('custom-name'),
          controller: name,
          autofocus: true,
          maxLength: 16,
          onChanged: (_) => setState(() {}),
          onSubmitted: (v) => v.trim().isEmpty ? null : Navigator.pop(context, v),
          decoration: InputDecoration(labelText: context.t('custom_name'), hintText: context.t('custom_currency_help')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('cancel'))),
          FilledButton(
            key: const Key('custom-save'),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
            onPressed: customCurrency(name.text) == null ? null : () => Navigator.pop(context, name.text),
            child: Text(context.t('save')),
          ),
        ],
      );
}

/// The currency of an amount: the shop's own, the ones already in use, and a way to add another.
/// With nothing but the shop's own it stays a single quiet button, so the simple case stays simple.
class CurrencyChips extends StatelessWidget {
  final String value;

  /// Currencies this customer already has, offered even when they are not on the shop's list.
  final Iterable<String> also;
  final ValueChanged<String> onChanged;
  const CurrencyChips({super.key, required this.value, this.also = const [], required this.onChanged});

  Future<void> _add(BuildContext context) async {
    final app = context.read<AppState>();
    final code = await pickCurrency(context);
    if (code == null) return;
    await app.addExtras([code]);
    onChanged(code);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final codes = {'', ...app.extras, ...also, value}.toList();
    if (codes.length == 1) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          key: const Key('add-currency'),
          style: TextButton.styleFrom(minimumSize: const Size(10, 36), padding: const EdgeInsets.symmetric(horizontal: 8)),
          onPressed: () => _add(context),
          icon: const Icon(Icons.currency_exchange_rounded, size: 18),
          label: Text(context.t('other_currency')),
        ),
      );
    }
    return Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final c in codes)
        ChoiceChip(
          key: Key('cur-${c.isEmpty ? 'own' : c}'),
          label: Text(app.symbolOf(c)),
          selected: c == value,
          onSelected: (_) => onChanged(c),
        ),
      ActionChip(
        key: const Key('add-currency'),
        tooltip: context.t('add_currency'),
        label: const Icon(Icons.add_rounded, size: 18),
        onPressed: () => _add(context),
      ),
    ]);
  }
}

/// Settings: the shop's list of extra currencies.
Future<void> showCurrencies(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CurrenciesSheet(),
    );

class _CurrenciesSheet extends StatelessWidget {
  const _CurrenciesSheet();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final hint = TextStyle(fontSize: 13.5, color: Theme.of(context).hintColor, height: 1.5);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(context.t('extra_currencies'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(context.t('extra_currencies_help'), style: hint),
        const SizedBox(height: 8),
        for (final code in app.extras)
          Builder(builder: (context) {
            final c = currencyOf(code);
            return ListTile(
              key: Key('extra-$code'),
              contentPadding: EdgeInsets.zero,
              title: Text(c.name(app.lang), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: c.country == null ? null : Text('$code • ${c.symbol(app.lang)}'),
              trailing: IconButton(
                key: Key('remove-$code'),
                tooltip: context.t('delete'),
                icon: Icon(Icons.remove_circle_outline_rounded, color: AppColors.debt(context)),
                onPressed: () => app.removeExtra(code),
              ),
            );
          }),
        if (app.extras.isNotEmpty) Text(context.t('extra_remove_help'), style: hint),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('settings-add-currency'),
          onPressed: () async {
            final code = await pickCurrency(context);
            if (code != null) await app.addExtras([code]);
          },
          icon: const Icon(Icons.add_rounded),
          label: Text(context.t('add_currency')),
        ),
      ]),
    );
  }
}
