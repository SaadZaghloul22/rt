import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/game.dart';
import '../widgets/stage.dart';

class QuestionScreen extends StatefulWidget {
  static const seconds = 45;
  final Game game;
  final Cell cell;
  const QuestionScreen({super.key, required this.game, required this.cell});

  @override
  State<QuestionScreen> createState() => _QuestionScreenState();
}

class _QuestionScreenState extends State<QuestionScreen> {
  int _left = QuestionScreen.seconds;
  bool _shown = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      setState(() => _left--);
      if (_left <= 0) {
        t.cancel();
        HapticFeedback.vibrate();
      } else if (_left <= 5) {
        HapticFeedback.selectionClick();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _show() {
    _timer?.cancel();
    setState(() => _shown = true);
  }

  void _close(int? winner) {
    HapticFeedback.lightImpact();
    widget.game.close(widget.cell, winner);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final q = widget.cell.question;
    final challenge = q.answer == null;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Stage(
          lit: game.turn,
          child: SafeArea(
            child: ListenableBuilder(
              listenable: game,
              builder: (context, _) => Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(widget.cell.category.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white)),
                        Text('السؤال لـ ${game.current.name}، بـ ${game.worth(widget.cell, game.turn)} نقطة',
                            key: const Key('worth'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: game.current.color)),
                      ]),
                    ),
                    CountdownRing(left: _left, total: QuestionScreen.seconds),
                  ]),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(18),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(20, 34, 20, 34),
                        decoration: BoxDecoration(color: Tones.paper, borderRadius: BorderRadius.circular(26)),
                        child: Column(children: [
                          Text(q.text,
                              key: const Key('question'),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: q.text.length > 48 ? 25 : 30, height: 1.55, fontWeight: FontWeight.w800, color: Tones.ink)),
                          if (_shown && !challenge) ...[
                            Container(margin: const EdgeInsets.symmetric(vertical: 18), height: 3, width: 70, color: widget.cell.category.color),
                            Text(q.answer!,
                                key: const Key('answer'),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 28, height: 1.5, fontWeight: FontWeight.w800, color: Color.lerp(widget.cell.category.color, Tones.ink, .25))),
                          ],
                          if (_left <= 0 && !_shown)
                            const Padding(
                              padding: EdgeInsets.only(top: 16),
                              child: Text('الوقت خلص! الفرصة للفريق التاني.',
                                  textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFFB3372C))),
                            ),
                        ]),
                      ),
                    ),
                  ),
                ),
                Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 16), child: _shown || challenge ? _judge(challenge) : _ask()),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _ask() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.game.current.doubleLeft && !widget.game.doubled)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton.icon(
              key: const Key('double'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(64, 50),
                foregroundColor: Tones.gold,
                side: const BorderSide(color: Tones.gold, width: 2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w800),
              ),
              onPressed: widget.game.useDouble,
              icon: const Icon(Icons.bolt_rounded),
              label: const Text('واثقين؟ دبّلوا النقط (مرة واحدة)'),
            ),
          ),
        FilledButton(
          key: const Key('show'),
          style: FilledButton.styleFrom(backgroundColor: Tones.gold, foregroundColor: Tones.ink, minimumSize: const Size(64, 58)),
          onPressed: _show,
          child: const Text('ورّينا الإجابة'),
        ),
      ]);

  Widget _judge(bool challenge) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(challenge ? 'القعدة تحكم: مين نجح؟' : 'مين جاوب صح؟',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
        Row(children: [
          for (var i = 0; i < 2; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                key: Key('to-$i'),
                style: FilledButton.styleFrom(backgroundColor: widget.game.teams[i].color, foregroundColor: Tones.ink, minimumSize: const Size(64, 60)),
                onPressed: () => _close(i),
                child: FittedBox(child: Text(widget.game.teams[i].name)),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 6),
        TextButton(
          key: const Key('to-none'),
          onPressed: () => _close(null),
          child: const Text('ولا حد', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white)),
        ),
      ]);
}
