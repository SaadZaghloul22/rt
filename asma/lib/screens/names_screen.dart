import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'detail_screen.dart';

void openName(BuildContext context, List<Name> list, int index) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailScreen(list: list, index: index)));

void showAboutList(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ctx.t('about_list'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Text(ctx.t('about_list_body'), style: const TextStyle(height: 1.8)),
          ]),
        ),
      ),
    );

class NamesScreen extends StatefulWidget {
  const NamesScreen({super.key});

  @override
  State<NamesScreen> createState() => _NamesScreenState();
}

class _NamesScreenState extends State<NamesScreen> {
  final _q = TextEditingController();
  String query = '';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final list = search(app.names, query, app.lang);
    final searching = query.trim().isNotEmpty;
    final header = <Widget>[
      const RateCard(),
      if (!searching) ...[
        _TodayCard(name: app.today),
        const SizedBox(height: 12),
      ],
      TextField(
        key: const Key('search'),
        controller: _q,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: context.t('search'),
          suffixIcon: searching
              ? IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _q.clear();
                    setState(() => query = '');
                  },
                )
              : null,
        ),
        onChanged: (s) => setState(() => query = s),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 0, 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('learned_count', {'n': '${app.learned.length}'}), key: const Key('learned-count'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: app.learned.length / 99, minHeight: 6, color: AppColors.gold, backgroundColor: cs.surfaceContainerHighest),
              ),
            ]),
          ),
          IconButton(
            key: const Key('about-list'),
            tooltip: context.t('about_list'),
            icon: const Icon(Icons.info_outline),
            onPressed: () => showAboutList(context),
          ),
        ]),
      ),
    ];
    return ListView.separated(
      key: const Key('names-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: header.length + (list.isEmpty ? 1 : list.length),
      separatorBuilder: (_, i) => SizedBox(height: i < header.length ? 0 : 8),
      itemBuilder: (context, i) {
        if (i < header.length) return header[i];
        if (list.isEmpty) {
          return Padding(padding: const EdgeInsets.all(32), child: Text(context.t('no_results'), textAlign: TextAlign.center));
        }
        final k = i - header.length;
        return NameTile(list[k], onTap: () => openName(context, list, k));
      },
    );
  }
}

class _TodayCard extends StatelessWidget {
  final Name name;
  const _TodayCard({required this.name});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Material(
      key: const Key('today-card'),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: InkWell(
          onTap: () => openName(context, app.names, name.n - 1),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: Column(children: [
              Row(children: [
                const Icon(Icons.wb_sunny_outlined, color: AppColors.gold, size: 18),
                const SizedBox(width: 6),
                Expanded(child: Text(context.t('name_of_day'), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800))),
                Text(context.t('of99', {'n': '${name.n}'}), style: TextStyle(color: Colors.white.withValues(alpha: .7), fontWeight: FontWeight.w700)),
              ]),
              Text(name.ar, style: nameStyle(44, color: Colors.white), textAlign: TextAlign.center),
              if (app.lang != 'ar') Text(name.lat, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(name.meaning(app.lang), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: .9), fontSize: 15)),
            ]),
          ),
        ),
      ),
    );
  }
}
