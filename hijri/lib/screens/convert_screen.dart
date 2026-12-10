import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/format.dart';
import '../core/links.dart';
import '../core/theme.dart';
import '../engine/calendar.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

class ConvertScreen extends StatefulWidget {
  const ConvertScreen({super.key});

  @override
  State<ConvertScreen> createState() => ConvertScreenState();
}

class ConvertScreenState extends State<ConvertScreen> {
  bool toHijriMode = true;
  DateTime g = dateOnly(DateTime.now());
  HDate h = toHijri(DateTime.now());
  bool _counted = false;

  void _done() {
    if (_counted) return;
    _counted = true;
    StorePrompts.success();
  }

  void setMode(bool v) => setState(() => toHijriMode = v);

  void setGregorian(DateTime d) => setState(() {
        g = dateOnly(d);
        _done();
      });

  void setHijri(HDate v) => setState(() {
        h = v;
        _done();
      });

  /// The converted date and its Gregorian day, or why there is none.
  (String?, DateTime?, String?) _convert(String lang) {
    if (toHijriMode) {
      return inRange(g) ? (hijriText(lang, toHijri(g)), g, null) : (null, null, tx(lang, 'out_of_range'));
    }
    final r = toGregorian(h);
    if (r != null) return (gregText(lang, r), r, null);
    if (h.y >= minHijriYear && h.y <= maxHijriYear) {
      return (null, null, tx(lang, 'invalid_day', {'n': '${hijriMonthLength(h.y, h.m)}'}));
    }
    return (null, null, tx(lang, 'out_of_range'));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lang = app.lang;
    final cs = Theme.of(context).colorScheme;
    final today = dateOnly(DateTime.now());

    final (String? main, DateTime? day, String? error) = _convert(lang);
    final sub = day == null ? null : '${weekday(lang, day)} · ${relative(lang, day, today)}';
    final shareText = main == null || day == null
        ? null
        : '${toHijriMode ? gregText(lang, g) : hijriText(lang, h)} = $main\n${weekday(lang, day)}\n\n${tx(lang, 'share_app_text', {'url': storeUrl})}';

    return ListView(
      key: const Key('convert-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const RateCard(),
        TodayCard(lang: lang),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            key: const Key('mode'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: true, label: _Dir(key: const Key('mode-g2h'), from: context.t('birth_g'), to: context.t('birth_h'))),
              ButtonSegment(value: false, label: _Dir(key: const Key('mode-h2g'), from: context.t('birth_h'), to: context.t('birth_g'))),
            ],
            selected: {toHijriMode},
            onSelectionChanged: (s) => setMode(s.first),
          ),
        ),
        const SizedBox(height: 12),
        if (toHijriMode)
          GregorianButton(buttonKey: const Key('g-input'), value: g, first: minGregorian, last: maxGregorian, onChanged: setGregorian, lang: lang)
        else
          HijriPicker(key: const Key('h-input'), value: h, onChanged: setHijri, lang: lang),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(children: [
              Text(context.t('result'), style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary)),
              const SizedBox(height: 6),
              if (main != null && sub != null && shareText != null) ...[
                FittedBox(child: Text(main, key: const Key('result'), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900))),
                const SizedBox(height: 2),
                Text(sub, key: const Key('result-sub'), textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, color: cs.onSurface.withValues(alpha: .75))),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  TextButton.icon(
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(context.t('copy')),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: main));
                      messengerKey.currentState?.showSnackBar(SnackBar(content: Text(tx(lang, 'copied'))));
                    },
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.ios_share, size: 18),
                    label: Text(context.t('share')),
                    onPressed: () async {
                      await SharePlus.instance.share(ShareParams(text: shareText));
                      StorePrompts.success();
                    },
                  ),
                ]),
              ] else
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(error ?? '', key: const Key('result-error'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.warn, fontWeight: FontWeight.w700, height: 1.5)),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        NoteBox(context.t('calendar_src')),
      ],
    );
  }
}

/// "Gregorian → Hijri" with an arrow that follows the reading direction.
class _Dir extends StatelessWidget {
  final String from, to;
  const _Dir({super.key, required this.from, required this.to});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: Text(from, overflow: TextOverflow.ellipsis)),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward, size: 16)),
        Flexible(child: Text(to, overflow: TextOverflow.ellipsis)),
      ]);
}
