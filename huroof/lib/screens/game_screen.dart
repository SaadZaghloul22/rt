import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../game/data.dart';
import '../game/progress.dart';
import '../services/store_prompts.dart';
import '../widgets/backdrop.dart';
import '../widgets/board.dart';
import '../widgets/wheel.dart';
import '../ads/ads.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => GameScreenState();
}

class GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  late final AnimationController shake = AnimationController(duration: const Duration(milliseconds: 420), vsync: this);
  List<String> order = [];
  int _orderFor = -1;
  String typing = '';
  String? flash;
  String? note;
  Color noteColor = Colors.white;
  Timer? _noteTimer;
  bool showDone = false;

  @override
  void dispose() {
    _noteTimer?.cancel();
    shake.dispose();
    super.dispose();
  }

  void _syncOrder(Level l) {
    if (_orderFor == l.index) return;
    _orderFor = l.index;
    order = l.letters.split('');
  }

  void shuffle() {
    final r = Random();
    final before = order.join();
    for (var i = 0; i < 6 && order.join() == before; i++) {
      order.shuffle(r);
    }
    setState(() {});
  }

  void _say(String text, Color color) {
    _noteTimer?.cancel();
    setState(() {
      note = text;
      noteColor = color;
    });
    _noteTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => note = null);
    });
  }

  Future<void> onWord(String w) async {
    final p = context.read<Progress>();
    final r = p.submit(w);
    switch (r) {
      case Outcome.found:
        if (p.haptics) HapticFeedback.lightImpact();
        _flash(w);
        if (p.complete) _celebrate();
      case Outcome.again:
        _flash(w);
        _say('وجدتها من قبل', Colors.white);
      case Outcome.bonus:
        if (p.haptics) HapticFeedback.lightImpact();
        _say('كلمة إضافية! +${Progress.bonusReward}', Palette.gold);
      case Outcome.bonusAgain:
        _say('كلمة إضافية وجدتها من قبل', Colors.white);
      case Outcome.wrong:
      case Outcome.tooShort:
        if (p.haptics) HapticFeedback.mediumImpact();
        shake.forward(from: 0);
    }
  }

  void _flash(String w) {
    setState(() => flash = w);
    Future.delayed(const Duration(milliseconds: 260), () {
      if (mounted) setState(() => flash = null);
    });
  }

  Future<void> _celebrate() async {
    await Future.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    setState(() => showDone = true);
  }

  void hint() {
    final p = context.read<Progress>();
    if (p.coins < Progress.hintCost) {
      _say('تحتاج ${Progress.hintCost} نجمة للتلميح', Palette.bad);
      return;
    }
    final w = p.hint();
    if (w != null) {
      _flash(w);
      if (p.complete) _celebrate();
    }
  }

  Future<void> next() async {
    final p = context.read<Progress>();
    final wasLevel = p.level;
    await p.finishLevel();
    if (wasLevel + 1 >= 5) StorePrompts.success();
    if (!mounted) return;
    setState(() => showDone = false);
    if (p.finishedAll) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>();
    if (p.finishedAll) return const Scaffold(body: SizedBox.shrink());
    final l = p.current;
    _syncOrder(l);
    final ch = p.chapter;
    final words = [...l.words]..sort((a, b) => a.length != b.length ? a.length.compareTo(b.length) : l.words.indexOf(a).compareTo(l.words.indexOf(b)));
    if (p.complete && !showDone) {
      // Coming back to a finished level (for example after closing the app) shows the result again.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && p.complete && !showDone) setState(() => showDone = true);
      });
    }
    return Scaffold(
      body: Backdrop(
        chapter: ch,
        child: SafeArea(
          child: Stack(children: [
            Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 12, 0),
                child: Row(children: [
                  IconButton(
                    key: const Key('back'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(ch.name, style: TextStyle(color: Colors.white.withValues(alpha: .8), fontSize: 13, fontWeight: FontWeight.w600)),
                      Text('المستوى ${l.number}', key: const Key('level-title'), style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                    ]),
                  ),
                  CoinPill(p.coins),
                ]),
              ),
              Expanded(
                flex: 5,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Board(words: words, isFound: p.isFound, revealed: (w) => p.revealed[w] ?? const {}, flash: flash),
                ),
              ),
              SizedBox(
                height: 54,
                child: Center(child: _Preview(typing: typing, note: note, noteColor: noteColor, shake: shake)),
              ),
              Expanded(
                flex: 6,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    _RoundButton(
                      key: const Key('shuffle'),
                      icon: Icons.shuffle_rounded,
                      label: 'خلط',
                      onTap: shuffle,
                    ),
                    Expanded(
                      child: LetterWheel(
                        letters: order,
                        haptics: p.haptics,
                        onChanged: (s) => setState(() => typing = s),
                        onWord: onWord,
                      ),
                    ),
                    _RoundButton(
                      key: const Key('hint'),
                      icon: Icons.lightbulb_rounded,
                      label: '${Progress.hintCost}',
                      onTap: hint,
                      gold: true,
                    ),
                  ]),
                ),
              ),
            ]),
            if (showDone) Positioned.fill(child: _Done(level: l, chapter: ch, bonus: p.bonus.length, onNext: next)),
          ]),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  final String typing;
  final String? note;
  final Color noteColor;
  final AnimationController shake;
  const _Preview({required this.typing, required this.note, required this.noteColor, required this.shake});

  @override
  Widget build(BuildContext context) {
    if (typing.isEmpty && note != null) {
      return Text(note!, key: const Key('note'), style: TextStyle(color: noteColor, fontSize: 17, fontWeight: FontWeight.w800));
    }
    return AnimatedBuilder(
      animation: shake,
      builder: (context, child) => Transform.translate(offset: Offset(sin(shake.value * pi * 6) * 10 * (1 - shake.value), 0), child: child),
      child: typing.isEmpty
          ? const SizedBox.shrink()
          : Container(
              key: const Key('typing'),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              decoration: BoxDecoration(color: Palette.gold, borderRadius: BorderRadius.circular(14)),
              child: Text(typing, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, height: 1.3)),
            ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool gold;
  const _RoundButton({super.key, required this.icon, required this.label, required this.onTap, this.gold = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Material(
            color: gold ? Palette.gold : Colors.white.withValues(alpha: .22),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(width: 52, height: 52, child: Icon(icon, color: Colors.white, size: 26)),
            ),
          ),
          const SizedBox(height: 4),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
            if (gold) ...[
              const SizedBox(width: 3),
              const Icon(Icons.star_rounded, color: Palette.gold, size: 15),
            ],
          ]),
        ]),
      );
}

class _Done extends StatelessWidget {
  final Level level;
  final Chapter chapter;
  final int bonus;
  final VoidCallback onNext;
  const _Done({required this.level, required this.chapter, required this.bonus, required this.onNext});

  @override
  Widget build(BuildContext context) {
    final endOfChapter = level.number % GameData.perChapter == 0;
    final reward = Progress.levelReward + (endOfChapter ? Progress.chapterReward : 0);
    return ColoredBox(
      color: Colors.black.withValues(alpha: .55),
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: .7, end: 1),
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutBack,
          builder: (_, s, child) => Transform.scale(scale: s, child: child),
          child: Container(
            key: const Key('done'),
            margin: const EdgeInsets.all(32),
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
            decoration: BoxDecoration(color: Palette.cream, borderRadius: BorderRadius.circular(28)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.emoji_events_rounded, color: Palette.gold, size: 64),
              const SizedBox(height: 6),
              Text(endOfChapter ? 'أكملت مرحلة ${chapter.name}!' : 'أحسنت!',
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Palette.ink)),
              const SizedBox(height: 4),
              Text('أنهيت المستوى ${level.number}', style: TextStyle(fontSize: 15, color: Palette.ink.withValues(alpha: .7))),
              if (bonus > 0)
                Text('وكلمات إضافية: $bonus', style: TextStyle(fontSize: 14, color: Palette.ink.withValues(alpha: .7))),
              const SizedBox(height: 14),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text('+$reward', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Palette.goldDeep)),
                const SizedBox(width: 6),
                const Icon(Icons.star_rounded, color: Palette.gold, size: 30),
              ]),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('next'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Palette.ink,
                    minimumSize: const Size(64, 54),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  onPressed: () {
                    Ads.onBreak();
                    onNext();
                  },
                  child: const Text('المستوى التالي'),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
