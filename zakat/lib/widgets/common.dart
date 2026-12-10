import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/format.dart';
import '../core/links.dart';
import '../data/countries.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';

Future<void> openLink(String url) async {
  final uri = Uri.parse(url);
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) await launchUrl(uri);
  } catch (e) {
    debugPrint('link: $e');
  }
}

/// Opens the store page through Play, falling back to the web page.
Future<void> rateApp() async {
  if (!await StorePrompts.openStore()) await openLink(storeUrl);
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Row(children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
          ?trailing,
        ]),
      );
}

class NoteBox extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? color;
  const NoteBox(this.text, {super.key, this.icon = Icons.info_outline, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.withValues(alpha: .09), borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: c),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5, height: 1.6))),
      ]),
    );
  }
}

/// A titled card that groups related inputs.
class GroupCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Key? cardKey;
  const GroupCard({super.key, required this.icon, required this.title, this.subtitle, required this.children, this.cardKey});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      key: cardKey,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: cs.primary.withValues(alpha: .1), borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, size: 19, color: cs.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                if (subtitle != null)
                  Text(subtitle!, style: TextStyle(fontSize: 12, height: 1.4, color: cs.onSurface.withValues(alpha: .65))),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          ...children,
        ]),
      ),
    );
  }
}

/// A number field that keeps its own text while typing and reports parsed values.
class NumField extends StatefulWidget {
  final double value;
  final String label;
  final String? suffix;
  final ValueChanged<double> onChanged;
  final Key? fieldKey;
  const NumField({super.key, required this.value, required this.label, this.suffix, required this.onChanged, this.fieldKey});

  @override
  State<NumField> createState() => _NumFieldState();
}

class _NumFieldState extends State<NumField> {
  late final TextEditingController _c = TextEditingController(text: plain(widget.value));

  @override
  void didUpdateWidget(NumField old) {
    super.didUpdateWidget(old);
    // reflect outside changes (e.g. "clear all") without fighting the user's typing
    final typed = parseNum(_c.text) ?? 0;
    if (typed != widget.value) _c.text = plain(widget.value);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: TextField(
          key: widget.fieldKey,
          controller: _c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: widget.label, suffixText: widget.suffix, isDense: true),
          onChanged: (s) => widget.onChanged(parseNum(s) ?? 0),
        ),
      );
}

/// One-time card asking for a rating on Google Play.
class RateCard extends StatelessWidget {
  const RateCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: StorePrompts.card,
        builder: (context, show, _) {
          if (!show) return const SizedBox.shrink();
          final cs = Theme.of(context).colorScheme;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              key: const Key('rate-card'),
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
              decoration: BoxDecoration(
                color: AppColors.gold.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.gold.withValues(alpha: .5)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Text('⭐', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.t('rate_title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                ]),
                const SizedBox(height: 4),
                Text(context.t('rate_body'), style: TextStyle(fontSize: 12.5, height: 1.5, color: cs.onSurface.withValues(alpha: .75))),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  TextButton(onPressed: StorePrompts.closeCard, child: Text(context.t('later'))),
                  FilledButton.icon(
                    key: const Key('rate-now'),
                    icon: const Icon(Icons.star_rounded, size: 18),
                    onPressed: () {
                      StorePrompts.closeCard();
                      rateApp();
                    },
                    label: Text(context.t('rate_now')),
                  ),
                ]),
              ]),
            ),
          );
        },
      );
}

/// Country picker sheet.
Future<void> pickCountry(BuildContext context) async {
  final app = context.read<AppState>();
  final picked = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _CountrySheet(lang: app.lang, current: app.country.code),
  );
  if (picked != null) app.setCountry(countryByCode(picked));
}

class _CountrySheet extends StatefulWidget {
  final String lang;
  final String current;
  const _CountrySheet({required this.lang, required this.current});

  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final list = countries
        .where((c) => q.isEmpty || c.name(widget.lang).toLowerCase().contains(q) || c.names[1].toLowerCase().contains(q) || c.currency.toLowerCase().contains(q))
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * .8,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            key: const Key('country-search'),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tx(widget.lang, 'search_country'), isDense: true),
            onChanged: (s) => setState(() => q = s.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final c = list[i];
              return ListTile(
                key: Key('country-${c.code}'),
                leading: Text(c.flag, style: const TextStyle(fontSize: 24)),
                title: Text(c.name(widget.lang)),
                trailing: Text(c.currency, style: const TextStyle(fontWeight: FontWeight.w700)),
                selected: c.code == widget.current,
                onTap: () => Navigator.pop(context, c.code),
              );
            },
          ),
        ),
      ]),
    );
  }
}
