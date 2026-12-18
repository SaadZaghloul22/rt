import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/styles.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'settings_screen.dart';

/// Type a name, get every decoration, tap to copy.
class DecorateScreen extends StatefulWidget {
  const DecorateScreen({super.key});

  @override
  State<DecorateScreen> createState() => DecorateScreenState();
}

class DecorateScreenState extends State<DecorateScreen> {
  final ctl = TextEditingController();
  Timer? _debounce;
  Timer? _recentTimer;
  List<String> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _recentTimer?.cancel();
    ctl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () => setInput(v, fromField: true));
  }

  /// Sets the text (also used by the symbols tab) and regenerates the styles.
  void setInput(String v, {bool fromField = false}) {
    if (!mounted) return;
    if (!fromField) {
      ctl.text = v;
      ctl.selection = TextSelection.collapsed(offset: v.length);
    }
    setState(() => _results = Zk.generate(v));
    _recentTimer?.cancel();
    _recentTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) context.read<AppState>().addRecent(v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final chips = {...app.recent, ...(app.lang == 'ar' ? sampleNames : sampleNamesEn)}.take(8).toList();
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 18, 20, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [AppColors.indigo, AppColors.indigoDeep],
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.auto_awesome, color: AppColors.gold, size: 26),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(context.t('hero_title'),
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                ),
                IconButton(
                  key: const Key('settings-btn'),
                  color: Colors.white,
                  tooltip: context.t('settings'),
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
              ]),
              const SizedBox(height: 6),
              Text(context.t('hero_sub'), style: TextStyle(color: Colors.white.withValues(alpha: .85), height: 1.6)),
              const SizedBox(height: 14),
              TextField(
                key: const Key('input'),
                controller: ctl,
                onChanged: _onChanged,
                maxLength: 40,
                style: TextStyle(color: scheme.onSurface, fontSize: 18),
                decoration: InputDecoration(
                  hintText: context.t('input_hint'),
                  fillColor: scheme.surface,
                  counterText: '',
                  prefixIcon: const Icon(Icons.edit_rounded),
                  suffixIcon: ctl.text.isEmpty
                      ? null
                      : IconButton(icon: const Icon(Icons.close), onPressed: () => setInput('')),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  Text(context.t('try'), style: const TextStyle(color: Colors.white)),
                  for (final c in chips)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 6),
                      child: ActionChip(label: Text(c), onPressed: () => setInput(c)),
                    ),
                ]),
              ),
            ]),
          ),
        ),
        if (_results.isEmpty) ...[
          if (app.tipAnywhere)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Card(
                  key: const Key('tip-anywhere'),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(Icons.touch_app_rounded, color: scheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(context.t('tip_anywhere_title'),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        ),
                      ]),
                      const SizedBox(height: 6),
                      Text(context.t('tip_anywhere_body'), style: const TextStyle(height: 1.6)),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
                          key: const Key('tip-anywhere-ok'),
                          onPressed: () => context.read<AppState>().hideTipAnywhere(),
                          child: Text(context.t('got_it')),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(child: EmptyState(icon: Icons.text_fields_rounded, text: context.t('empty_input'))),
        ] else ...[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            sliver: SliverToBoxAdapter(
              child: Text(context.t('results', {'n': '${_results.length}'}),
                  style: TextStyle(color: scheme.onSurface.withValues(alpha: .65), fontWeight: FontWeight.w600)),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverList.separated(
              itemCount: _results.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) => StyleTile(_results[i]),
            ),
          ),
        ],
      ],
    );
  }
}
