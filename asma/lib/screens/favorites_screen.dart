import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'names_screen.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final list = [for (final x in app.names) if (app.isFavorite(x.n)) x];
    if (list.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.favorite_border, size: 56, color: cs.primary.withValues(alpha: .5)),
            const SizedBox(height: 12),
            Text(context.t('fav_empty'), textAlign: TextAlign.center, style: const TextStyle(height: 1.6)),
          ]),
        ),
      );
    }
    return ListView.separated(
      key: const Key('fav-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) => NameTile(list[i], onTap: () => openName(context, list, i)),
    );
  }
}
