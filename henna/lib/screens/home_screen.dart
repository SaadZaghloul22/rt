import 'package:flutter/material.dart';

import '../art/henna.dart';
import '../art/painter.dart';
import '../art/pen.dart';
import '../data/look.dart';
import '../data/words.dart';
import '../kit/kit.dart';
import '../services/store_prompts.dart';
import 'common.dart';
import 'design_screen.dart';
import 'steps_screen.dart';

class Pal {
  static const wine = Color(0xFF6E2418);
  static const dark = Color(0xFF4A150D);
  static const cream = Color(0xFFF7EFE2);
  static const gold = Color(0xFFD9A441);
  static const pale = Color(0xFFF3D9A6);
}

class HomeScreen extends StatefulWidget {
  final Shelf shelf;
  final int wall;
  const HomeScreen({super.key, required this.shelf, required this.wall});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  late int _from = widget.wall;
  final _scroll = ScrollController();

  Shelf get shelf => widget.shelf;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _refresh() {
    setState(() => _from += 100);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _open(Look look) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DesignScreen(look: look, shelf: shelf)));
    StorePrompts.success();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Pal.cream,
        body: ListenableBuilder(
          listenable: shelf,
          builder: (context, _) => Column(children: [
            _Header(shelf: shelf, tab: _tab),
            Expanded(
              child: switch (_tab) {
                0 => _designs(),
                1 => const _Lessons(),
                _ => _keptOnes(),
              },
            ),
          ]),
        ),
        floatingActionButton: _tab == 0
            ? FloatingActionButton.extended(
                key: const Key('fresh'),
                backgroundColor: Pal.wine,
                foregroundColor: Pal.pale,
                onPressed: _refresh,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: Text(context.t('fresh'), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          backgroundColor: Colors.white,
          indicatorColor: Pal.pale,
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            NavigationDestination(icon: const Icon(Icons.back_hand_outlined), selectedIcon: const Icon(Icons.back_hand_rounded), label: context.t('designs')),
            NavigationDestination(icon: const Icon(Icons.gesture_rounded), label: context.t('learn')),
            NavigationDestination(icon: const Icon(Icons.favorite_border_rounded), selectedIcon: const Icon(Icons.favorite_rounded), label: context.t('saved')),
          ],
        ),
      );

  Widget _designs() => CustomScrollView(
        key: const PageStorageKey('wall'),
        controller: _scroll,
        slivers: [
          SliverToBoxAdapter(
            child: Column(children: [
              const SizedBox(height: 12),
              Choices(group: 'style', ids: styleChoices, none: 'all', chosen: shelf.style, onPick: (s) => shelf.choose(style: s)),
              const SizedBox(height: 8),
              Choices(group: 'body', ids: bodyChoices, chosen: shelf.body, onPick: (b) => shelf.choose(body: b)),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: RateCard()),
            ]),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 90),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 230, childAspectRatio: 780 / 1290, crossAxisSpacing: 12, mainAxisSpacing: 12),
              itemCount: 600,
              itemBuilder: (_, i) => _tile(shelf.at(_from, i), Key('design-$i')),
            ),
          ),
        ],
      );

  Widget _keptOnes() => shelf.kept.isEmpty
      ? Center(
          child: Padding(
            padding: const EdgeInsets.all(36),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.favorite_border_rounded, size: 56, color: Pal.gold),
              const SizedBox(height: 14),
              Text(context.t('emptySaved'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, height: 1.6)),
            ]),
          ),
        )
      : GridView.builder(
          padding: const EdgeInsets.all(14),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 230, childAspectRatio: 780 / 1290, crossAxisSpacing: 12, mainAxisSpacing: 12),
          itemCount: shelf.kept.length,
          itemBuilder: (_, i) => _tile(shelf.kept[i], Key('kept-$i')),
        );

  Widget _tile(Look look, Key key) {
    final kept = shelf.has(look);
    return Material(
      key: key,
      color: look.body == 'motif' ? skins[look.skin] : Colors.white,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(look),
        child: Stack(fit: StackFit.expand, children: [
          Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: DesignThumb(look)),
          PositionedDirectional(
            top: 2,
            end: 2,
            child: IconButton(
              tooltip: context.t('heart'),
              onPressed: () => shelf.toggle(look),
              icon: Icon(kept ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: kept ? const Color(0xFFC2331F) : Pal.wine),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The wine-coloured top with a row of real henna work under it.
class _Header extends StatelessWidget {
  final Shelf shelf;
  final int tab;
  const _Header({required this.shelf, required this.tab});

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: [Pal.wine, Pal.dark], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: Column(children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 6, 6, 0),
            child: Row(children: [
              Expanded(
                child: Text(
                  tab == 0 ? context.t('app') : context.t(tab == 1 ? 'learn' : 'saved'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 26, height: 1.5, fontWeight: FontWeight.w800, color: Pal.pale),
                ),
              ),
              IconButton(
                key: const Key('settings'),
                tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                onPressed: () => showKitSettings(context, about: context.t('about')),
                icon: const Icon(Icons.settings_rounded, color: Pal.pale),
              ),
            ]),
          ),
          if (tab == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
              child: Material(
                color: Colors.white.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  key: const Key('name'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    final name = await askName(context, shelf.name);
                    if (name != null) shelf.choose(name: name);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Row(children: [
                      const Icon(Icons.edit_rounded, color: Pal.gold, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          shelf.name.isEmpty ? context.t('name') : shelf.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: shelf.name.isEmpty ? 16 : 19, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 26, width: double.infinity, child: CustomPaint(painter: _Trim())),
        ]),
      );
}

class _Trim extends CustomPainter {
  const _Trim();

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Pen(randFor(1))..stage('cuff');
    pen.move(size.width / 2, size.height);
    pen.zoom(.76, .76);
    pen.band(size.width / 2 / .76, 'petals');
    for (final m in pen.stages.first.marks) {
      canvas.drawPath(
        m.path,
        Paint()
          ..color = Pal.gold
          ..style = m.width == 0 ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = m.width,
      );
    }
  }

  @override
  bool shouldRepaint(_Trim oldDelegate) => false;
}

class _Lessons extends StatelessWidget {
  const _Lessons();

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Text(context.t('learnLine'), style: const TextStyle(fontSize: 16.5, height: 1.5))),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 230, mainAxisExtent: 214, crossAxisSpacing: 12, mainAxisSpacing: 12),
            itemCount: lessons.length,
            itemBuilder: (context, i) => Material(
              key: Key('lesson-${lessons[i]}'),
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StepsScreen.lesson(lessons[i]))),
                child: Column(children: [
                  Expanded(child: Padding(padding: const EdgeInsets.all(6), child: CustomPaint(size: Size.infinite, painter: LessonPainter(lesson(lessons[i]))))),
                  Container(
                    width: double.infinity,
                    color: const Color(0xFFFBF5EA),
                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
                    child: Text('${i + 1}. ${context.t('l_${lessons[i]}')}', textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
            ),
          ),
        ],
      );
}
