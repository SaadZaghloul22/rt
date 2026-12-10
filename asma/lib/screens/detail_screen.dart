import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/links.dart';
import '../core/theme.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../main.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

String shareText(Name x, String lang) {
  final b = StringBuffer()..writeln(x.ar);
  if (lang != 'ar') b.writeln(x.lat);
  b
    ..writeln(x.meaning(lang))
    ..writeln()
    ..writeln(x.note(lang))
    ..writeln()
    ..write(tx(lang, 'share_app_text', {'url': storeUrl}));
  return b.toString();
}

/// Swipe through [list], starting at [index].
class DetailScreen extends StatefulWidget {
  final List<Name> list;
  final int index;
  const DetailScreen({super.key, required this.list, required this.index});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late final PageController _pc = PageController(initialPage: widget.index);
  late int page = widget.index;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _go(int i) => _pc.animateToPage(i, duration: const Duration(milliseconds: 280), curve: Curves.easeOut);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final x = widget.list[page];
    final fav = app.isFavorite(x.n);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('of99', {'n': '${x.n}'})),
        actions: [
          IconButton(
            key: const Key('detail-fav'),
            tooltip: context.t(fav ? 'fav_remove' : 'fav_add'),
            icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: fav ? const Color(0xFFD0465E) : null),
            onPressed: () => app.toggleFavorite(x.n),
          ),
          IconButton(
            tooltip: context.t('copy'),
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: shareText(x, app.lang)));
              messengerKey.currentState?.showSnackBar(SnackBar(content: Text(tx(app.lang, 'copied'))));
            },
          ),
          IconButton(
            key: const Key('detail-share'),
            tooltip: context.t('share'),
            icon: const Icon(Icons.ios_share),
            onPressed: () async {
              await SharePlus.instance.share(ShareParams(text: shareText(x, app.lang)));
              StorePrompts.success();
            },
          ),
        ],
      ),
      body: PageView.builder(
        key: const Key('detail-pages'),
        controller: _pc,
        itemCount: widget.list.length,
        onPageChanged: (i) => setState(() => page = i),
        itemBuilder: (context, i) => _NamePage(name: widget.list[i]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(children: [
            IconButton.filledTonal(
              key: const Key('prev'),
              tooltip: context.t('prev'),
              onPressed: page > 0 ? () => _go(page - 1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            const Spacer(),
            Text('${page + 1} / ${widget.list.length}', style: const TextStyle(fontWeight: FontWeight.w700)),
            const Spacer(),
            IconButton.filledTonal(
              key: const Key('next'),
              tooltip: context.t('next'),
              onPressed: page < widget.list.length - 1 ? () => _go(page + 1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ]),
        ),
      ),
    );
  }
}

class _NamePage extends StatelessWidget {
  final Name name;
  const _NamePage({required this.name});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final cs = Theme.of(context).colorScheme;
    final learned = app.isLearned(name.n);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Column(children: [
            NumberBadge(name.n, size: 46, done: learned),
            const SizedBox(height: 4),
            FittedBox(child: Text(name.ar, style: nameStyle(60, color: Colors.white))),
            Text(name.lat, style: const TextStyle(color: AppColors.gold, fontSize: 18, fontWeight: FontWeight.w800)),
          ]),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(context.t('meaning'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: cs.primary)),
              const SizedBox(height: 2),
              Text(name.meaning(app.lang), key: const Key('meaning'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.5)),
              const Divider(height: 22),
              Text(context.t('explanation'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: cs.primary)),
              const SizedBox(height: 2),
              Text(name.note(app.lang), style: const TextStyle(fontSize: 15.5, height: 1.8)),
              if (app.lang != 'ar' && app.lang != 'en') ...[
                const SizedBox(height: 10),
                Text(name.meaning('en'), style: TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: cs.onSurface.withValues(alpha: .6))),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 50,
          child: learned
              ? FilledButton.icon(
                  key: const Key('learned-btn'),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.gold, foregroundColor: AppColors.ink),
                  onPressed: () => app.toggleLearned(name.n),
                  icon: const Icon(Icons.check_circle),
                  label: Text(context.t('memorized')),
                )
              : OutlinedButton.icon(
                  key: const Key('learned-btn'),
                  onPressed: () {
                    app.toggleLearned(name.n);
                    StorePrompts.success();
                  },
                  icon: const Icon(Icons.check_circle_outline),
                  label: Text(context.t('mark_memorized')),
                ),
        ),
      ],
    );
  }
}
