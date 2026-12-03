import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/tariff_store.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';

Future<void> showRegionPicker(BuildContext context) async {
  final app = context.read<AppState>();
  final book = context.read<TariffStore>().book;
  if (book == null) return;
  final lang = app.lang;
  final current = book.region(app.regionId).id;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(tx(lang, 'choose_region'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            for (final r in book.regions)
              ListTile(
                key: Key('region-${r.id}'),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                selected: r.id == current,
                leading: Text(r.flag, style: const TextStyle(fontSize: 26)),
                title: Text(r.name(lang), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(r.provider(lang), maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: r.id == current ? const Icon(Icons.check_circle) : null,
                onTap: () {
                  app.setRegion(r.id);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    ),
  );
}
