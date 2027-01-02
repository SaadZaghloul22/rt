import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../services/messages.dart';
import '../state/app_state.dart';

final messengerKey = GlobalKey<ScaffoldMessengerState>();

void toast(String text, {SnackBarAction? action, Duration duration = const Duration(seconds: 4)}) {
  messengerKey.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), action: action, duration: duration));
}

Future<bool> openExternal(Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return true;
    return await launchUrl(uri);
  } catch (_) {
    return false;
  }
}

/// Opens WhatsApp on the customer's number with [text]; without a number, the share sheet.
/// Takes the settings rather than a context, so it also works from a snackbar after the page closed.
Future<void> sendToCustomer(AppState app, String phone, String text) async {
  final uri = whatsappUri(phone, app.country.dial, text);
  if (uri == null) {
    toast(tx(app.lang, 'no_phone'));
    await SharePlus.instance.share(ShareParams(text: text));
    return;
  }
  if (!await openExternal(uri)) {
    await SharePlus.instance.share(ShareParams(text: text));
  }
}

Messages messagesOf(BuildContext context) {
  final a = context.read<AppState>();
  return Messages(lang: a.lang, shop: a.shop, symbol: a.symbol, decimals: a.decimals, template: a.template);
}

/// An amount in [currency] ('' is the shop's own), coloured: red when owed, green when in credit.
class Money extends StatelessWidget {
  final int value;
  final String currency;
  final double size;
  final bool colored;
  final FontWeight weight;
  final Color? color;
  const Money(this.value, {super.key, this.currency = '', this.size = 16, this.colored = true, this.weight = FontWeight.w700, this.color});

  @override
  Widget build(BuildContext context) {
    final a = context.watch<AppState>();
    final c = color ??
        (!colored || value == 0 ? Theme.of(context).colorScheme.onSurface : (value > 0 ? AppColors.debt(context) : AppColors.pay(context)));
    return Text(
      a.amount(value, currency),
      style: TextStyle(fontSize: size, fontWeight: weight, color: c, height: 1.25),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

String moneyOf(BuildContext context, int v, [String currency = '']) => context.read<AppState>().amount(v, currency);

/// The word next to a balance: owes, in credit or settled.
String standing(BuildContext context, Customer c) => context.ts(c.owes ? 'owes' : (c.inCredit ? 'advance' : 'settled'), c.side);

/// Texts that read differently for suppliers.
extension SidedText on BuildContext {
  String ts(String key, Side side, [Map<String, Object?> args = const {}]) => t(sided(key, side.isSupplier), args);

  /// For callbacks.
  String trs(String key, Side side, [Map<String, Object?> args = const {}]) => tr(sided(key, side.isSupplier), args);
}

/// The two halves of the book.
class SideSwitch extends StatelessWidget {
  final Side side;
  final ValueChanged<Side> onChanged;
  const SideSwitch({super.key, required this.side, required this.onChanged});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<Side>(
            key: const Key('side'),
            showSelectedIcon: false,
            segments: [
              for (final (s, k) in const [(Side.customer, 'side_customers'), (Side.supplier, 'side_suppliers')])
                ButtonSegment(value: s, label: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t(k), key: Key(k)))),
            ],
            selected: {side},
            onSelectionChanged: (v) => onChanged(v.first),
          ),
        ),
      );
}

class Avatar extends StatelessWidget {
  final String name;
  final double size;
  const Avatar(this.name, {super.key, this.size = 44});

  static const _tones = [Color(0xFF1E4E8C), Color(0xFF8C5A1E), Color(0xFF1E7A6B), Color(0xFF7A3E8C), Color(0xFF8C1E3E), Color(0xFF3E6B1E)];

  @override
  Widget build(BuildContext context) {
    final n = name.trim();
    final letter = n.isEmpty ? '?' : String.fromCharCode(n.runes.first).toUpperCase();
    final tone = _tones[n.hashCode.abs() % _tones.length];
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tone.withValues(alpha: dark ? .35 : .12), shape: BoxShape.circle),
      child: Text(letter,
          style: TextStyle(fontSize: size * .42, fontWeight: FontWeight.w800, color: dark ? Colors.white : tone, height: 1.1)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 12, 8),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
          ),
          ?trailing,
        ]),
      );
}

/// A yes/no question inside the app; returns true when confirmed.
Future<bool> confirm(BuildContext context, {required String title, required String body, required String yes, bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx(c.read<AppState>().lang, 'cancel'))),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.debt(c), minimumSize: const Size(64, 44)) : FilledButton.styleFrom(minimumSize: const Size(64, 44)),
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// "Today", "Yesterday" or a short date.
String dayLabel(BuildContext context, DateTime d) {
  final lang = context.read<AppState>().lang;
  final today = dayStart(DateTime.now());
  final day = dayStart(d);
  final diff = today.difference(day).inDays;
  if (diff == 0) return tx(lang, 'today');
  if (diff == 1) return tx(lang, 'yesterday');
  return shortDate(d, lang);
}
