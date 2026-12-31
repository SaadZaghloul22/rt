import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/arabic.dart';
import '../core/theme.dart';
import '../data/names.dart';
import '../l10n/strings.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'match_screen.dart';
import 'settings_screen.dart';

/// One name: meaning in both languages, gender, origin, root, Quran, a famous
/// bearer, similar names, favourite and a shareable card.
class NameScreen extends StatefulWidget {
  final NameEntry name;
  const NameScreen({super.key, required this.name});

  @override
  State<NameScreen> createState() => _NameScreenState();
}

class _NameScreenState extends State<NameScreen> {
  final _cardKey = GlobalKey();

  NameEntry get n => widget.name;

  String _text(BuildContext context) {
    final lines = <String>[
      n.ar + (n.en.isNotEmpty ? ' (${n.en})' : ''),
      '${context.tr('meaning')}: ${n.meaningAr}',
      if (n.meaningEn.isNotEmpty) n.meaningEn,
      if (n.origin.isNotEmpty) '${context.tr('origin')}: ${originLabel(context.read<AppState>().lang, n.origin)}',
      if (n.quran) context.tr('quranic'),
      '',
      context.tr('share_footer'),
    ];
    return lines.join('\n');
  }

  Future<void> _shareCard() async {
    final footer = context.tr('share_footer');
    try {
      final ro = _cardKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) return;
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(png.buffer.asUint8List(), mimeType: 'image/png', name: 'name.png')],
        text: footer,
      ));
      StorePrompts.success();
    } catch (e) {
      debugPrint('share card: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    // Reading a meaning is what people come for.
    StorePrompts.success();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final db = context.watch<NamesStore>().db;
    final fav = app.isFavorite(n.ar);
    final scheme = Theme.of(context).colorScheme;
    final similar = db == null
        ? const <NameEntry>[]
        : db.names
            .where((x) =>
                x.key != n.key &&
                ((n.root.isNotEmpty && x.root == n.root) || (n.key.length >= 3 && x.key.startsWith(n.key.substring(0, 3)))))
            .take(16)
            .toList();
    Widget row(String label, String value, {IconData? icon}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon ?? Icons.circle, size: 18, color: AppColors.calm),
            const SizedBox(width: 8),
            SizedBox(width: 92, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
            Expanded(child: SelectableText(value, style: const TextStyle(height: 1.6))),
          ]),
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(n.ar),
        actions: [
          IconButton(
            key: const Key('fav-btn'),
            tooltip: context.t(fav ? 'fav_remove' : 'fav_add'),
            icon: Icon(fav ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: fav ? AppColors.girl : null),
            onPressed: () => app.toggleFavorite(n.ar),
          ),
          IconButton(
            tooltip: context.t('copy'),
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _text(context)));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('copied'))));
            },
          ),
          IconButton(
            tooltip: context.t('share'),
            icon: const Icon(Icons.share_rounded),
            onPressed: () async {
              await SharePlus.instance.share(ShareParams(text: _text(context)));
              StorePrompts.success();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          RepaintBoundary(key: _cardKey, child: NameCard(name: n)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const Key('share-card'),
            onPressed: _shareCard,
            icon: const Icon(Icons.image_outlined),
            label: Text(context.t('share_card')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('name-match'),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MatchScreen(initial: n.ar))),
            icon: const Icon(Icons.family_restroom_rounded),
            label: Text(context.t('match_with', {'q': n.ar})),
          ),
          const SizedBox(height: 12),
          if (n.fromAi) ...[
            NoteBox(context.t('ai_note'), icon: Icons.auto_awesome, color: AppColors.warn),
            const SizedBox(height: 12),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 6),
              child: Column(children: [
                row(context.t('meaning'), n.meaningAr, icon: Icons.lightbulb_outline),
                if (n.meaningEn.isNotEmpty)
                  row(app.lang == 'ar' ? context.t('meaning_en') : 'English', n.meaningEn, icon: Icons.translate),
                if (n.en.isNotEmpty) row(context.t('english_spelling'), n.en, icon: Icons.abc),
                if (n.origin.isNotEmpty) row(context.t('origin'), originLabel(app.lang, n.origin), icon: Icons.public),
                if (n.root.isNotEmpty) row(context.t('root'), n.root, icon: Icons.account_tree_outlined),
                if (n.famousAr.isNotEmpty) row(context.t('famous'), n.famousAr, icon: Icons.history_edu),
              ]),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: () => reportName(context, _text(context)),
              icon: const Icon(Icons.flag_outlined, size: 18),
              label: Text(context.t('report')),
            ),
          ),
          if (similar.isNotEmpty) ...[
            SectionTitle(context.t('similar')),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in similar)
                ActionChip(
                  label: Text(s.ar),
                  side: BorderSide(color: scheme.outlineVariant),
                  onPressed: () =>
                      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => NameScreen(name: s))),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

/// The decorative card used on the page and in the shared image.
class NameCard extends StatelessWidget {
  final NameEntry name;
  const NameCard({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final accent = name.gender == 'f' ? AppColors.girl : (name.gender == 'm' ? AppColors.boy : AppColors.gold);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [AppColors.indigo, AppColors.indigoDeep],
        ),
      ),
      child: Column(children: [
        Container(width: 46, height: 4, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(4))),
        const SizedBox(height: 14),
        Text(name.ar,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.goldSoft, fontSize: 46, fontWeight: FontWeight.w800, height: 1.25)),
        if (name.en.isNotEmpty)
          Text(name.en, style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 15, letterSpacing: .5)),
        const SizedBox(height: 14),
        Text(
          lang == 'en' && name.meaningEn.isNotEmpty ? name.meaningEn : name.meaningAr,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.7),
        ),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
          _pill(tx(lang, name.gender == 'm' ? 'male' : name.gender == 'f' ? 'female' : 'unisex'), accent),
          if (name.origin.isNotEmpty) _pill(originLabel(lang, name.origin), AppColors.gold),
          if (name.quran) _pill(tx(lang, 'quranic'), AppColors.gold),
        ]),
        const SizedBox(height: 12),
        Text(tx(lang, 'app'), style: TextStyle(color: Colors.white.withValues(alpha: .45), fontSize: 11)),
      ]),
    );
  }

  static Widget _pill(String text, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: .25), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
      );
}

/// First letter key used by "similar names" (kept for tests).
String firstLetter(NameEntry n) => Ar.letter(n.ar);
