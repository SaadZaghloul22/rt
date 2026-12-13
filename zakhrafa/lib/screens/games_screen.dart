import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/styles.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../widgets/common.dart';

/// Gamer names (PUBG, Free Fire…) with an optional clan tag, plus an invisible name.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key});

  @override
  State<GamesScreen> createState() => GamesScreenState();
}

class GamesScreenState extends State<GamesScreen> {
  final name = TextEditingController();
  final tag = TextEditingController();
  final _rand = Random();

  /// Fills the name field with a random English nickname.
  void randomName([Random? r]) {
    final v = Zk.randomNick(r ?? _rand);
    setState(() {
      name.text = v;
      name.selection = TextSelection.collapsed(offset: v.length);
    });
  }

  @override
  void dispose() {
    name.dispose();
    tag.dispose();
    super.dispose();
  }

  Future<void> _copyInvisible(int count) async {
    final messenger = ScaffoldMessenger.of(context);
    final msg = context.tr('invisible_copied');
    await Clipboard.setData(ClipboardData(text: Zk.invisible * count));
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final results = Zk.gameNames(name.text, tag: tag.text);
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      key: const Key('games-list'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(context.t('games_sub'), style: TextStyle(height: 1.6, color: scheme.onSurface.withValues(alpha: .75))),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            flex: 3,
            child: TextField(
              key: const Key('game-input'),
              controller: name,
              maxLength: 20,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: context.t('game_name'), counterText: '', prefixIcon: const Icon(Icons.sports_esports_outlined)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: TextField(
              key: const Key('tag-input'),
              controller: tag,
              maxLength: 6,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: context.t('clan_tag'), counterText: ''),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const Key('random-name'),
            onPressed: randomName,
            icon: const Icon(Icons.casino_outlined),
            label: Text(context.t('random_name')),
          ),
        ),
        const SizedBox(height: 4),
        Card(
          color: AppColors.gold.withValues(alpha: .14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.visibility_off_outlined),
                const SizedBox(width: 8),
                Expanded(child: Text(context.t('invisible_title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
              ]),
              const SizedBox(height: 4),
              Text(context.t('invisible_sub'), style: const TextStyle(fontSize: 12.5, height: 1.6)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton.icon(
                  key: const Key('invisible-copy'),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(context.t('invisible_one')),
                  onPressed: () => _copyInvisible(1),
                ),
                OutlinedButton(onPressed: () => _copyInvisible(3), child: Text(context.t('invisible_three'))),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        if (results.isEmpty)
          EmptyState(icon: Icons.sports_esports_rounded, text: context.t('games_empty'))
        else ...[
          Text(context.t('games_note'), style: TextStyle(fontSize: 12, color: scheme.onSurface.withValues(alpha: .6))),
          const SizedBox(height: 8),
          for (final r in results) ...[
            StyleTile(r),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}
