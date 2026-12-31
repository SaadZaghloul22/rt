import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme.dart';
import '../engine/frac.dart';
import '../engine/heirs.dart';
import '../engine/solver.dart';
import '../l10n/strings.dart';
import '../paper/paper.dart';
import '../services/report.dart';
import '../services/store_prompts.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'land_screen.dart';

String fracText(Frac f) => f.toString();
String pct(Frac f) => fmt(double.parse((f.value * 100).toStringAsFixed(2)));

String basisText(String lang, HeirShare h) => switch (h.basis) {
      Basis.fard => tx(lang, 'b_fard', {'f': fracText(h.fard ?? h.share)}),
      Basis.asaba => tx(lang, 'b_asaba'),
      Basis.fardAsaba => tx(lang, 'b_fardAsaba'),
      Basis.asabaByOther => tx(lang, 'b_asabaByOther'),
      Basis.asabaWithOther => tx(lang, 'b_asabaWithOther'),
      Basis.muqasama => tx(lang, 'b_muqasama'),
      Basis.shared => tx(lang, 'b_shared'),
      Basis.blocked => tx(lang, 'blocked_by', {'h': h.blockedBy == null ? '' : heirName(lang, h.blockedBy!)}),
      Basis.nothingLeft => tx(lang, 'nothing_left'),
    };

/// Plain-text summary for sharing.
String solutionText(String lang, Solution s, Estate e) {
  final b = StringBuffer()..writeln('${tx(lang, 'result')} — ${tx(lang, s.school == School.saudi ? 'law_saudi_full' : 'law_egypt_full')}');
  for (final h in s.heirs.where((h) => h.inherits)) {
    final name = '${heirName(lang, h.heir, h.count)}${h.count > 1 ? ' (${h.count})' : ''}';
    final amount = e.net > 0 ? ' = ${money(e.net * h.share.value)}' : '';
    b.writeln('• $name: ${fracText(h.share)} (${pct(h.share)}%)$amount');
  }
  final blocked = s.heirs.where((h) => !h.inherits).map((h) => heirName(lang, h.heir, h.count)).toList();
  if (blocked.isNotEmpty) b.writeln('${tx(lang, 'blocked_list')}: ${blocked.join('، ')}');
  b
    ..writeln()
    ..writeln(tx(lang, 'app'));
  return b.toString();
}

class ResultScreen extends StatelessWidget {
  final School school;
  final Gender gender;
  final Map<Heir, int> counts;
  final Estate estate;
  const ResultScreen({super.key, required this.school, required this.gender, required this.counts, required this.estate});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final lang = app.lang;
    final s = Solver.solve(counts, school);
    final inherit = s.heirs.where((h) => h.inherits).toList();
    final excluded = s.heirs.where((h) => !h.inherits).toList();
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: .62);
    final hasMoney = estate.net > 0;

    var baseLine = context.t('base', {'asl': '${s.statedAsl}'});
    if (s.awlTo != null) baseLine += ' ${context.t('awl_to', {'n': '${s.awlTo}'})}';
    if (s.corrected) baseLine += ' · ${context.t('tashih', {'n': '${s.base}'})}';

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('result')),
        actions: [
          IconButton(
            tooltip: context.t('share_btn'),
            icon: const Icon(Icons.share_outlined),
            onPressed: () => showShareSheet(context, s, estate),
          ),
        ],
      ),
      body: ListView(
        key: const Key('result-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Card(
            color: AppColors.indigo,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t(school == School.saudi ? 'law_saudi_full' : 'law_egypt_full'),
                    style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 12.5)),
                if (hasMoney) ...[
                  const SizedBox(height: 6),
                  Text(context.t('net_estate'), style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 13)),
                  Text(money(estate.net), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                ],
                const SizedBox(height: 6),
                Text(baseLine, key: const Key('base-line'), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 16,
                    // The first colour is the card's own green, so the bar sits on a light frame.
                    color: Colors.white.withValues(alpha: .75),
                    padding: const EdgeInsets.all(1.5),
                    child: Row(children: [
                      for (final (i, h) in inherit.indexed)
                        Expanded(flex: (h.share.value * 1000).round().clamp(1, 1000), child: Container(color: _color(i))),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          for (final (i, h) in inherit.indexed) ...[
            Card(
              key: Key('heir-${h.heir.name}'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 6, height: 44, decoration: BoxDecoration(color: _color(i), borderRadius: BorderRadius.circular(4))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        h.count > 1 ? '${heirName(lang, h.heir, h.count)} (${h.count})' : heirName(lang, h.heir),
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                      ),
                      Text(basisText(lang, h), style: TextStyle(fontSize: 12.5, color: muted)),
                      const SizedBox(height: 2),
                      Text(
                        h.count > 1
                            ? '${context.t('siham', {'n': '${s.siham(h)}'})} · ${context.t('siham_each', {'n': '${s.sihamPerPerson(h)}'})}'
                            : context.t('siham', {'n': '${s.siham(h)}'}),
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(fracText(h.share), textDirection: TextDirection.ltr, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
                    Text('${pct(h.share)}%', style: TextStyle(fontSize: 12, color: muted)),
                    if (hasMoney) ...[
                      Text(money(estate.net * h.share.value), style: const TextStyle(fontWeight: FontWeight.w800)),
                      if (h.count > 1) Text(context.t('each', {'v': money(estate.net * h.perPerson.value)}), style: TextStyle(fontSize: 11.5, color: muted)),
                    ],
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 8),
          ],
          Card(
            child: ListTile(
              key: const Key('open-land'),
              leading: Icon(Icons.landscape_outlined, color: Theme.of(context).colorScheme.primary),
              title: Text(context.t('land'), style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text(context.t('land_help')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LandScreen(solution: s, estate: estate))),
            ),
          ),
          const RateCard(),
          if (excluded.isNotEmpty) ...[
            SectionTitle(context.t('blocked_list')),
            Card(
              child: Column(children: [
                for (final h in excluded)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.block, size: 20),
                    title: Text(h.count > 1 ? '${heirName(lang, h.heir, h.count)} (${h.count})' : heirName(lang, h.heir)),
                    subtitle: Text(basisText(lang, h)),
                  ),
              ]),
            ),
          ],
          if (s.notes.isNotEmpty || estate.willCapped) ...[
            SectionTitle(context.t('notes')),
            if (estate.willCapped) ...[NoteBox(context.t('will_capped'), color: AppColors.warn), const SizedBox(height: 8)],
            for (final n in s.notes) ...[NoteBox(noteText(lang, n), icon: Icons.menu_book_outlined), const SizedBox(height: 8)],
          ],
          const SizedBox(height: 8),
          NoteBox(context.t('disclaimer'), icon: Icons.gavel_outlined, color: AppColors.warn),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                key: const Key('save-case'),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: Text(context.t('save')),
                onPressed: () {
                  app.saveCase();
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.tr('saved'))));
                  StorePrompts.success();
                },
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.share_outlined),
              label: Text(context.t('share_btn')),
              onPressed: () => showShareSheet(context, s, estate),
            ),
          ]),
        ],
      ),
    );
  }

  static Color _color(int i) => AppColors.part(i);
}


/// Prepares the report and opens the share sheet; shows progress while the pages are drawn.
class PdfButton extends StatefulWidget {
  final PaperDoc Function() build;
  const PdfButton({super.key, required this.build});

  @override
  State<PdfButton> createState() => _PdfButtonState();
}

class _PdfButtonState extends State<PdfButton> {
  bool _busy = false;

  Future<void> _share() async {
    final failed = context.tr('pdf_failed');
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await sharePdf(widget.build());
      StorePrompts.success();
    } catch (e) {
      debugPrint('pdf: $e');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        key: const Key('share-pdf'),
        onPressed: _busy ? null : _share,
        icon: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2))
            : const Icon(Icons.picture_as_pdf_outlined),
        label: Text(context.t('share_pdf')),
      );
}

/// Share as a picture (preview first), a PDF or plain text.
Future<void> showShareSheet(BuildContext context, Solution s, Estate estate) async {
  final lang = context.read<AppState>().lang;
  final key = GlobalKey();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RepaintBoundary(key: key, child: ShareCard(solution: s, estate: estate, lang: lang)),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const Key('share-image'),
            icon: const Icon(Icons.image_outlined),
            label: Text(tx(lang, 'share_image')),
            onPressed: () async {
              try {
                final ro = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
                final img = await ro.toImage(pixelRatio: 3);
                final png = await img.toByteData(format: ui.ImageByteFormat.png);
                if (png == null) return;
                await SharePlus.instance.share(ShareParams(
                  files: [XFile.fromData(png.buffer.asUint8List(), mimeType: 'image/png', name: 'mawarith.png')],
                  text: tx(lang, 'app'),
                ));
              } catch (e) {
                debugPrint('share image: $e');
              }
            },
          ),
          const SizedBox(height: 8),
          PdfButton(build: () => reportOf(lang, s, estate, reason: (h) => basisText(lang, h))),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.notes),
            label: Text(tx(lang, 'share_text')),
            onPressed: () => SharePlus.instance.share(ShareParams(text: solutionText(lang, s, estate))),
          ),
        ]),
      ),
    ),
  );
}

/// A compact, self-contained picture of the division for WhatsApp and the like.
class ShareCard extends StatelessWidget {
  final Solution solution;
  final Estate estate;
  final String lang;
  const ShareCard({super.key, required this.solution, required this.estate, required this.lang});

  @override
  Widget build(BuildContext context) {
    final s = solution;
    final inherit = s.heirs.where((h) => h.inherits).toList();
    final hasMoney = estate.net > 0;
    const ink = Color(0xFF1A2420);
    return Directionality(
      textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        decoration: BoxDecoration(color: const Color(0xFFFBFAF6), borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.gold, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            color: AppColors.indigo,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(children: [
              const Icon(Icons.balance, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tx(lang, 'result'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
                  Text(tx(lang, s.school == School.saudi ? 'law_saudi_full' : 'law_egypt_full'),
                      style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 11.5)),
                ]),
              ),
              if (hasMoney) Text(money(estate.net), style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800, fontSize: 16)),
            ]),
          ),
          for (final (i, h) in inherit.indexed)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: i.isOdd ? const Color(0xFFF1EEE5) : null,
                border: BorderDirectional(start: BorderSide(color: AppColors.part(i), width: 5)),
              ),
              child: Row(children: [
                Expanded(
                  child: Text(
                    h.count > 1 ? '${heirName(lang, h.heir, h.count)} (${h.count})' : heirName(lang, h.heir),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: ink, fontSize: 14),
                  ),
                ),
                Text(fracText(h.share), textDirection: TextDirection.ltr, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.indigo, fontSize: 15)),
                SizedBox(width: 62, child: Text('${pct(h.share)}%', textAlign: TextAlign.end, style: const TextStyle(color: ink, fontSize: 12.5))),
                if (hasMoney)
                  SizedBox(
                    width: 92,
                    child: Text(money(estate.net * h.share.value), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700, color: ink, fontSize: 13)),
                  ),
              ]),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Text('${tx(lang, 'app')} · ${tx(lang, 'for_guidance')}',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Color(0xFF6B6B6B))),
          ),
        ]),
      ),
    );
  }
}
