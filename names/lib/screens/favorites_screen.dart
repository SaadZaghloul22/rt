import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/names.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'name_screen.dart';

/// The shortlist of names the user liked.
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final db = context.watch<NamesStore>().db;
    final list = <NameEntry>[
      for (final f in app.favorites) ?(db?.find(f) ?? app.aiNames[NameEntry(ar: f).key]),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(context.t('fav_sub'), style: const TextStyle(height: 1.6)),
        const SizedBox(height: 10),
        if (list.isEmpty)
          EmptyState(icon: Icons.favorite_border_rounded, text: context.t('fav_empty'))
        else ...[
          OutlinedButton.icon(
            key: const Key('share-list'),
            onPressed: () {
              final lines = [
                for (final n in list)
                  '• ${n.ar}: ${app.lang == 'en' && n.meaningEn.isNotEmpty ? n.meaningEn : n.meaningAr}'
              ];
              SharePlus.instance.share(ShareParams(text: '${lines.join('\n')}\n\n${context.tr('share_footer')}'));
            },
            icon: const Icon(Icons.share_rounded),
            label: Text(context.t('share_list')),
          ),
          const SizedBox(height: 10),
          for (final n in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: NameTile(
                name: n,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => NameScreen(name: n))),
                trailing: IconButton(
                  icon: const Icon(Icons.favorite_rounded),
                  onPressed: () => app.toggleFavorite(n.ar),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
