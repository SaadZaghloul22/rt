import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game/events.dart';
import '../game/goods.dart';
import '../game/kiosk.dart';
import '../kit/sound.dart';
import '../widgets/scene.dart';
import 'report.dart';

/// Behind the counter while the kiosk is open.
class DayScreen extends StatefulWidget {
  final Kiosk kiosk;
  const DayScreen({super.key, required this.kiosk});

  @override
  State<DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends State<DayScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _paused = false;
  Kiosk get k => widget.kiosk;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    k.start();
    k.addListener(_heard);
    _ticker = createTicker(_tick)..start();
    WidgetsBinding.instance.addPostFrameCallback((_) => _heard());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _paused = true;
    if (state == AppLifecycleState.resumed) _paused = false;
  }

  void _tick(Duration t) {
    final dt = (t - _last).inMicroseconds / 1e6;
    _last = t;
    if (_paused || !k.open || dt > .5) return;
    k.tick(dt);
    if (mounted) setState(() {});
  }

  void _heard() {
    for (final s in k.sounds) {
      Sfx.play(s, volume: s == 'item' ? .6 : .9);
    }
    if (k.sounds.contains('wrong')) HapticFeedback.mediumImpact();
    k.sounds.clear();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    k.removeListener(_heard);
    _ticker.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (!k.open) {
      Navigator.of(context).pop();
      return;
    }
    _paused = true;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تقفل الكشك دلوقتي؟'),
        content: const Text('اليوم ده هيبدأ من أوله المرة الجاية.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('كمّل اليوم')),
          TextButton(key: const Key('leave-yes'), onPressed: () => Navigator.pop(context, true), child: const Text('اقفل')),
        ],
      ),
    );
    _paused = false;
    if (sure == true && mounted) {
      k.abandon();
      Navigator.of(context).pop();
    }
  }

  /// Day one explains itself.
  String? get _hint {
    if (k.day != 1 || k.now == null) return null;
    switch (k.step) {
      case Step.order:
        if (k.missing) return 'الصنف خلص: دوس «مفيش عندي».';
        return k.tray.isEmpty ? 'دوس على الحاجة في الرف عشان تتحط على الكاونتر.' : 'خلصت الطلب؟ دوس «اتفضل».';
      case Step.change:
        return 'الباقي = اللي دفعه ناقص تمن الطلب. دوس على الفلوس، وبعدين «إدّيله الباقي».';
      case Step.answer:
        return switch (k.now!.kind) {
          Kind.haggle => 'بيفاصل! تقبل فالناس تحبك، أو تثبّت السعر وممكن يمشي.',
          Kind.later => 'النوتة: ياخد دلوقتي ويدفع بعدين. في ناس بتسدد وناس بتنسى.',
          _ => null,
        };
      case Step.bye:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !k.open,
        onPopInvokedWithResult: (done, _) {
          if (!done) _leave();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFEBD7B2),
          body: SafeArea(child: k.open ? _open() : DayReport(kiosk: k, onDone: () => Navigator.of(context).pop())),
        ),
      );

  Widget _open() {
    final hint = _hint;
    return LayoutBuilder(builder: (context, box) {
      final scene = (box.maxHeight * .4).clamp(190.0, 420.0);
      return Column(children: [
        _TopBar(kiosk: k, onLeave: _leave),
        SizedBox(
          height: scene,
          child: GestureDetector(
            onTap: k.hurry,
            child: Stack(fit: StackFit.expand, children: [
              WindowScene(kiosk: k),
              PositionedDirectional(top: 40, start: 10, width: box.maxWidth * .6, bottom: 4, child: SingleChildScrollView(child: Bubble(kiosk: k))),
              if (k.step == Step.order || k.step == Step.change)
                if (k.day > 1) PositionedDirectional(bottom: 8, end: 12, child: _Patience(k.patience)),
            ]),
          ),
        ),
        _Counter(kiosk: k),
        if (hint != null)
          Container(
            width: double.infinity,
            color: honey,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Text(hint, key: const Key('hint'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: ink, height: 1.4)),
          ),
        Expanded(
          child: switch (k.step) {
            Step.change => _Drawer(kiosk: k),
            Step.answer => _Answers(kiosk: k),
            _ => _Shelves(kiosk: k),
          },
        ),
      ]);
    });
  }
}

class _TopBar extends StatelessWidget {
  final Kiosk kiosk;
  final VoidCallback onLeave;
  const _TopBar({required this.kiosk, required this.onLeave});

  @override
  Widget build(BuildContext context) => Container(
        color: woodDark,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        height: 46,
        child: Row(children: [
          IconButton(key: const Key('leave'), onPressed: onLeave, icon: const Icon(Icons.close_rounded, color: cream), tooltip: 'اقفل الكشك'),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(children: [
                Text('يوم ${kiosk.day}', style: const TextStyle(color: cream, fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(width: 12),
                Stars(kiosk.stars, size: 17),
                const SizedBox(width: 12),
                Text('زبون ${(kiosk.gone + 1).clamp(1, kiosk.visits)} من ${kiosk.visits}', style: const TextStyle(color: Color(0xFFE7D3AE), fontSize: 14)),
                const SizedBox(width: 12),
                Text('${kiosk.money} ج', key: const Key('money'), style: const TextStyle(color: honey, fontWeight: FontWeight.w800, fontSize: 19)),
              ]),
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: Sfx.muted,
            builder: (context, muted, _) => IconButton(
              tooltip: muted ? 'شغّل الصوت' : 'اقفل الصوت',
              onPressed: () {
                Sfx.muted.value = !muted;
                kiosk.prefs.setBool('muted', !muted);
              },
              icon: Icon(muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: cream),
            ),
          ),
        ]),
      );
}

class _Patience extends StatelessWidget {
  final double value;
  const _Patience(this.value);

  @override
  Widget build(BuildContext context) {
    final c = value > .5 ? const Color(0xFF2E9E6B) : (value > .25 ? honey : brick);
    return Semantics(
      label: 'صبر الزبون',
      child: Container(
        width: 92,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(value > .25 ? Icons.sentiment_satisfied_rounded : Icons.sentiment_very_dissatisfied_rounded, size: 18, color: c),
          const SizedBox(width: 4),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(value: value, minHeight: 10, color: c, backgroundColor: const Color(0xFFE9E0CF)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The wooden counter: what was put on it so far, or the bill.
class _Counter extends StatelessWidget {
  final Kiosk kiosk;
  const _Counter({required this.kiosk});

  @override
  Widget build(BuildContext context) {
    final k = kiosk;
    Widget child;
    if (k.step == Step.change) {
      child = Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _Figure('الطلب', '${k.total}'),
        const Icon(Icons.payments_rounded, color: cream, size: 26),
        _Figure('دفع', '${k.paid}'),
      ]);
    } else if (k.tray.isEmpty) {
      child = Center(
        child: Text(
          k.step == Step.order ? 'الكاونتر فاضي' : '',
          style: const TextStyle(color: Color(0xCCFBF1DE), fontSize: 15, fontWeight: FontWeight.w600),
        ),
      );
    } else {
      child = ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        children: [
          for (final e in k.tray.entries)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: InkWell(
                key: Key('tray-${e.key}'),
                onTap: () => k.take(e.key),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    Image.asset('assets/art/g_${e.key}.png', width: 42),
                    const SizedBox(width: 4),
                    Text('${e.value}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                    if (k.step == Step.order) const Padding(padding: EdgeInsetsDirectional.only(start: 4), child: Icon(Icons.remove_circle_outline_rounded, size: 19, color: cream)),
                  ]),
                ),
              ),
            ),
        ],
      );
    }
    return Container(
      height: 60,
      decoration: const BoxDecoration(color: wood, border: Border(top: BorderSide(color: Color(0xFFC08A4E), width: 5), bottom: BorderSide(color: woodDark, width: 4))),
      child: child,
    );
  }
}

class _Figure extends StatelessWidget {
  final String title;
  final String value;
  const _Figure(this.title, this.value);

  @override
  Widget build(BuildContext context) => FittedBox(
        child: Row(children: [
          Text('$title  ', style: const TextStyle(color: Color(0xFFF3DDB8), fontSize: 16, fontWeight: FontWeight.w600)),
          Text('$value ج', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, height: 1.2)),
        ]),
      );
}

class _Shelves extends StatelessWidget {
  final Kiosk kiosk;
  const _Shelves({required this.kiosk});

  @override
  Widget build(BuildContext context) {
    final k = kiosk, list = k.openGoods, on = k.step == Step.order;
    return Column(children: [
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final cols = (box.maxWidth / 84).floor().clamp(4, 7);
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisExtent: 94 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.25), crossAxisSpacing: 6, mainAxisSpacing: 6),
            itemCount: list.length,
            itemBuilder: (context, i) => GoodTile(key: Key('good-${list[i].id}'), good: list[i], left: k.free(list[i].id), onTap: on ? () => k.put(list[i].id) : null),
          );
        }),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
        child: Row(children: [
          Expanded(flex: 2, child: BigButton('مفيش عندي', key: const Key('sorry'), color: const Color(0xFF8A6A4B), onPressed: on && k.missing ? k.sorry : null)),
          const SizedBox(width: 10),
          Expanded(flex: 3, child: BigButton('اتفضل', key: const Key('serve'), icon: Icons.check_rounded, onPressed: on && k.tray.isNotEmpty ? k.serve : null)),
        ]),
      ),
    ]);
  }
}

class GoodTile extends StatelessWidget {
  final Good good;
  final int left;
  final VoidCallback? onTap;
  const GoodTile({super.key, required this.good, required this.left, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: left > 0 ? cream : const Color(0xFFDCC9A6),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: left > 0 ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(3, 4, 3, 3),
            child: Column(children: [
              Expanded(child: Opacity(opacity: left > 0 ? 1 : .35, child: Image.asset(good.picture))),
              FittedBox(child: Text(good.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: ink, height: 1.3))),
              FittedBox(
                child: Text(left > 0 ? '${good.sell} ج • $left' : 'خلص', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: left > 2 ? const Color(0xFF7B5B3C) : brick, height: 1.3)),
              ),
            ]),
          ),
        ),
      );
}

/// Counting the change out of the drawer.
class _Drawer extends StatelessWidget {
  final Kiosk kiosk;
  const _Drawer({required this.kiosk});

  @override
  Widget build(BuildContext context) {
    final k = kiosk;
    return Column(children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Column(children: [
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 74),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: cream, borderRadius: BorderRadius.circular(16)),
              child: k.given.isEmpty
                  ? const Center(child: Text('دوس على الفلوس تحت عشان تعد الباقي', style: TextStyle(fontSize: 14.5, color: Color(0xFF7B5B3C))))
                  : Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, runSpacing: 6, children: [
                      for (final (i, n) in k.given.indexed) GestureDetector(key: Key('given-$i'), onTap: () => k.dropNote(i), child: NoteView(n, width: 54)),
                      Text('= ${k.givenSum} ج', key: const Key('given'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: ink)),
                    ]),
            ),
            const SizedBox(height: 12),
            Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
              for (final n in notes)
                Semantics(
                  button: true,
                  label: '$n جنيه',
                  child: InkWell(key: Key('note-$n'), borderRadius: BorderRadius.circular(8), onTap: () => k.addNote(n), child: Padding(padding: const EdgeInsets.all(3), child: NoteView(n, width: 92))),
                ),
            ]),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
        child: BigButton('إدّيله الباقي', key: const Key('give'), icon: Icons.check_rounded, onPressed: k.given.isEmpty ? null : k.giveChange),
      ),
    ]);
  }
}

class _Answers extends StatelessWidget {
  final Kiosk kiosk;
  const _Answers({required this.kiosk});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(children: [
          for (final (i, Choice c) in kiosk.choices.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SizedBox(
                width: double.infinity,
                child: BigButton(
                  c.label,
                  key: Key('answer-$i'),
                  height: 58,
                  color: const [leaf, Color(0xFFB5762A), brick][kiosk.choices.length == 2 && i == 1 ? 2 : i],
                  onPressed: c.possible?.call(kiosk) ?? true ? () => kiosk.answer(c) : null,
                ),
              ),
            ),
        ]),
      );
}
