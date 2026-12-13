import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/store_prompts.dart';
import '../core/eos_math.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/result_card.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});
  @override
  State<CalculatorScreen> createState() => CalculatorScreenState();
}

class CalculatorScreenState extends State<CalculatorScreen> with AutomaticKeepAliveClientMixin {
  final wage = TextEditingController();
  final excluded = TextEditingController();
  final leave = TextEditingController();
  DateTime? start;
  DateTime end = DateTime.now();
  Reason reason = Reason.employer;
  Saved? result;
  final _scroll = ScrollController();
  final _resultKey = GlobalKey();

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    wage.dispose();
    excluded.dispose();
    leave.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Fills the form (used by history "open" and by screenshot tests).
  void fill({required Country country, required double w, required DateTime s, required DateTime e, Reason r = Reason.employer, int ex = 0, double lv = 0}) {
    context.read<AppState>().setCountry(country);
    setState(() {
      wage.text = w.toStringAsFixed(w == w.roundToDouble() ? 0 : 2);
      start = s;
      end = e;
      reason = r;
      excluded.text = ex == 0 ? '' : '$ex';
      leave.text = lv == 0 ? '' : '${lv.toInt()}';
    });
    compute();
  }

  List<Reason> _reasons(Country c) => reasonsFor(c);

  String? _error;

  void compute() {
    final c = context.read<AppState>().country;
    final w = parseNum(wage.text);
    setState(() {
      _error = null;
      result = null;
      if (w == null || w <= 0) {
        _error = context.tr('enter_wage');
        return;
      }
      if (start == null || !end.isAfter(start!)) {
        _error = context.tr('bad_dates');
        return;
      }
      result = Saved(
        id: 0,
        country: c,
        wage: w,
        start: start!,
        end: end,
        reason: _reasons(c).contains(reason) ? reason : Reason.employer,
        excluded: (parseNum(excluded.text) ?? 0).round().clamp(0, 100000),
        leaveDays: (parseNum(leave.text) ?? 0).clamp(0, 10000).toDouble(),
        savedAt: DateTime.now(),
      );
    });
    FocusManager.instance.primaryFocus?.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showResult());
  }

  /// Scrolls the result into view; when it is still below the built area, jumps down first.
  void _showResult([int tries = 0]) {
    if (!mounted) return;
    final ctx = _resultKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    } else if (_scroll.hasClients && tries < 4) {
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
      WidgetsBinding.instance.addPostFrameCallback((_) => _showResult(tries + 1));
    }
  }

  Future<void> _pickDate(bool isStart) async {
    final now = DateTime.now();
    final initial = isStart ? (start ?? DateTime(now.year - 3, now.month, now.day)) : end;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1970),
      lastDate: DateTime(now.year + 5),
    );
    if (d == null) return;
    setState(() => isStart ? start = d : end = d);
    if (result != null) compute();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final s = context.watch<AppState>();
    final c = s.country;
    final scheme = Theme.of(context).colorScheme;
    final reasons = _reasons(c);
    if (!reasons.contains(reason)) reason = Reason.employer;
    final cur = context.t(countryInfo[c]!.currency);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('app')),
        actions: [
          TextButton(
            key: const Key('lang'),
            onPressed: () => s.setLang(s.lang == 'ar' ? 'en' : 'ar'),
            child: Text(s.lang == 'ar' ? 'English' : 'العربية', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final x in Country.values)
                ChoiceChip(
                  key: Key('country-${x.name}'),
                  avatar: Text(countryInfo[x]!.flag, style: const TextStyle(fontSize: 16)),
                  label: Text(context.t(x.name)),
                  selected: x == c,
                  showCheckmark: false,
                  onSelected: (_) {
                    s.setCountry(x);
                    setState(() => result = null);
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _DateField(label: context.t('start'), value: start, onTap: () => _pickDate(true), fieldKey: const Key('start'))),
            const SizedBox(width: 10),
            Expanded(child: _DateField(label: context.t('end'), value: end, onTap: () => _pickDate(false), fieldKey: const Key('end'))),
          ]),
          const SizedBox(height: 12),
          TextField(
            key: const Key('wage'),
            controller: wage,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: context.t('wage_${c.name}'),
              helperText: context.t('wage_${c.name}_hint'),
              helperMaxLines: 2,
              suffixText: cur,
            ),
          ),
          const SizedBox(height: 14),
          Text(context.t('reason'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Card(
            child: RadioGroup<Reason>(
              groupValue: reason,
              onChanged: (v) => setState(() {
                reason = v ?? Reason.employer;
                if (result != null) compute();
              }),
              child: Column(children: [
                for (final r in reasons)
                  RadioListTile<Reason>(
                    key: Key('reason-${r.name}'),
                    value: r,
                    dense: true,
                    title: Text(context.t(reasonKey(c, r)), style: const TextStyle(fontSize: 14)),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(context.t('more'),
                style: TextStyle(fontSize: 14, color: scheme.primary, fontWeight: FontWeight.w700)),
            children: [
              TextField(
                key: const Key('excluded'),
                controller: excluded,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: context.t('excluded'),
                  helperText: context.t(switch (c) { Country.sa => 'excluded_hint_sa', Country.ae => 'excluded_hint_ae', _ => 'excluded_hint_other' }),
                  suffixText: context.t('days'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('leave'),
                controller: leave,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: context.t('leave'), suffixText: context.t('days')),
              ),
              const SizedBox(height: 8),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('calculate'),
            onPressed: compute,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: const Icon(Icons.calculate),
            label: Text(context.t('calculate'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, style: const TextStyle(color: AppColors.bad, fontWeight: FontWeight.w700)),
            ),
          if (result != null) ...[
            const SizedBox(height: 16),
            ResultCard(key: _resultKey, saved: result!),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('save'),
                  onPressed: () async {
                    await s.save(result!);
                    StorePrompts.maybeAskReview();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('saved'))));
                    }
                  },
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: Text(context.t('save')),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: ShareResultButton(saved: result!)),
            ]),
          ],
          const SizedBox(height: 16),
          Text(context.t('rule_${c.name}'),
              style: TextStyle(fontSize: 12.5, height: 1.65, color: scheme.onSurface.withValues(alpha: .7))),
          const SizedBox(height: 8),
          Text(context.t('disclaimer'),
              style: TextStyle(fontSize: 12, height: 1.6, color: scheme.onSurface.withValues(alpha: .55))),
        ],
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onTap, this.fieldKey});
  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    return InkWell(
      key: fieldKey,
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.event, size: 20)),
        child: Text(value == null ? '—' : date(value!, lang), style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}
