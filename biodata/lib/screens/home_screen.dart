import 'package:flutter/material.dart';

import '../art/paper.dart';
import '../art/pen.dart';
import '../data/bio.dart';
import '../data/words.dart';
import '../kit/kit.dart';
import '../services/store_prompts.dart';
import 'edit_screen.dart';
import 'page_screen.dart';

class Pal {
  static const green = Color(0xFF0F5A4A);
  static const deep = Color(0xFF0A3F34);
  static const gold = Color(0xFFE2B95A);
  static const ground = Color(0xFFF3F0E8);
  static const ink = Color(0xFF20302B);
}

class HomeScreen extends StatelessWidget {
  final Desk desk;
  const HomeScreen({super.key, required this.desk});

  Future<void> _edit(BuildContext context, Bio bio) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EditScreen(desk: desk, bio: bio)));
    // An untouched new biodata is not worth keeping.
    if (bio.values.values.every((v) => v.trim().isEmpty) && bio.extra.values.every((l) => l.isEmpty) && desk.photo(bio) == null) desk.delete(bio);
  }

  Future<void> _page(BuildContext context, Bio bio) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PageScreen(desk: desk, bio: bio)));
    StorePrompts.success();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Pal.ground,
        body: ListenableBuilder(
          listenable: desk,
          builder: (context, _) => ListView(padding: EdgeInsets.only(bottom: 28 + MediaQuery.paddingOf(context).bottom), children: [
            _Top(onMake: () => _edit(context, desk.create(Lang.of(context)))),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: RateCard()),
            if (desk.bios.isNotEmpty) ...[
              _heading(context.t('mine')),
              for (final b in desk.bios) _BioCard(key: Key('bio-${desk.bios.indexOf(b)}'), desk: desk, bio: b, onEdit: () => _edit(context, b), onPage: () => _page(context, b)),
            ],
            _heading(context.t('sample')),
            SizedBox(
              height: 306,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: designs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (context, i) => GestureDetector(
                  key: Key('sample-$i'),
                  onTap: () => _page(context, sample(Lang.of(context), design: i)),
                  child: Sheet(bio: sample(Lang.of(context), design: i)),
                ),
              ),
            ),
            const SizedBox(height: 22),
            for (final (icon, key) in [(Icons.money_off_rounded, 'free'), (Icons.verified_outlined, 'clean'), (Icons.lock_outline_rounded, 'stays')])
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 14),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icon, color: Pal.green, size: 26),
                  const SizedBox(width: 14),
                  Expanded(child: Text(context.t(key), style: const TextStyle(fontSize: 16, height: 1.5, color: Pal.ink))),
                ]),
              ),
          ]),
        ),
      );

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
        child: Text(text, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Pal.ink)),
      );
}

/// A small sheet of paper.
class Sheet extends StatelessWidget {
  final Bio bio;
  final Desk? desk;
  const Sheet({super.key, required this.bio, this.desk});

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: Paper.size.aspectRatio,
        child: DecoratedBox(
          decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 14, offset: Offset(0, 6))]),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: FittedBox(child: RepaintBoundary(child: ExcludeSemantics(child: Paper(bio: bio, photo: desk?.photo(bio))))),
          ),
        ),
      );
}

class _Top extends StatelessWidget {
  final VoidCallback onMake;
  const _Top({required this.onMake});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(34)),
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Pal.green, Pal.deep], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
          child: CustomPaint(
            painter: const _Rose(),
            child: Padding(
              padding: EdgeInsetsDirectional.fromSTEB(22, MediaQuery.paddingOf(context).top + 6, 8, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(context.t('app'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 27, height: 1.6, fontWeight: FontWeight.w800, color: Colors.white))),
                  IconButton(
                    key: const Key('settings'),
                    tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                    onPressed: () => showKitSettings(context, about: context.t('about')),
                    icon: const Icon(Icons.settings_rounded, color: Pal.gold),
                  ),
                ]),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 60),
                  child: Text(context.t('line'), style: const TextStyle(fontSize: 17, height: 1.55, color: Color(0xFFD6E7E0))),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  key: const Key('make'),
                  style: FilledButton.styleFrom(backgroundColor: Pal.gold, foregroundColor: Pal.deep, minimumSize: const Size(220, 56)),
                  onPressed: onMake,
                  icon: const Icon(Icons.edit_note_rounded, size: 28),
                  label: Text(context.t('make')),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// Half a wheel of petals behind the title.
class _Rose extends CustomPainter {
  const _Rose();
  static final _pen = () {
    final p = Pen(randFor(8));
    mandala(p, 170, false, false);
    return p;
  }();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(size.width * .86, size.height * .62);
    final paint = Paint()..color = Colors.white.withValues(alpha: .1);
    for (final s in _pen.stages) {
      for (final m in s.marks) {
        if (m.gap) continue;
        canvas.drawPath(m.path, paint..style = m.width == 0 ? PaintingStyle.fill : PaintingStyle.stroke..strokeWidth = m.width);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Rose oldDelegate) => false;
}

class _BioCard extends StatelessWidget {
  final Desk desk;
  final Bio bio;
  final VoidCallback onEdit, onPage;
  const _BioCard({super.key, required this.desk, required this.bio, required this.onEdit, required this.onPage});

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPage,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 6, 14),
            child: Row(children: [
              SizedBox(height: 132, child: Sheet(bio: bio, desk: desk)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(bio['name'].isEmpty ? context.t('untitled') : bio['name'], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, height: 1.4, fontWeight: FontWeight.w800, color: Pal.ink))),
                    PopupMenuButton<String>(
                      onSelected: (v) => v == 'copy' ? desk.copy(bio) : _delete(context),
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'copy', child: Text(context.t('copy'))),
                        PopupMenuItem(value: 'delete', child: Text(context.t('delete'))),
                      ],
                    ),
                  ]),
                  Wrap(spacing: 8, runSpacing: 2, children: [
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: Pal.green, foregroundColor: Colors.white, minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 16)),
                      onPressed: onPage,
                      child: Text(context.t('page'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: Pal.green, minimumSize: const Size(0, 44)),
                      onPressed: onEdit,
                      child: Text(context.t('edit'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      );

  Future<void> _delete(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        content: Text(context.t('deleteAsk'), style: const TextStyle(fontSize: 17)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(context.t('cancel'))),
          TextButton(key: const Key('delete-yes'), onPressed: () => Navigator.pop(dialog, true), child: Text(context.t('delete'), style: const TextStyle(color: Color(0xFFB3261E)))),
        ],
      ),
    );
    if (yes ?? false) desk.delete(bio);
  }
}
