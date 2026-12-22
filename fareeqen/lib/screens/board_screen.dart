import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../game/game.dart';
import '../kit/kit.dart';
import '../services/store_prompts.dart';
import '../widgets/stage.dart';
import 'question_screen.dart';

class BoardScreen extends StatefulWidget {
  final Game game;
  const BoardScreen({super.key, required this.game});

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  Game get game => widget.game;

  Future<void> _open(Cell cell) async {
    game.open(cell);
    // A dialog route, not a page: the ad counter counts pages left, so no ad can come between questions.
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => QuestionScreen(game: game, cell: cell),
      transitionBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    );
    if (!mounted) return;
    setState(() {});
    if (game.over) await StorePrompts.success();
  }

  Future<void> _askLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('نقفل اللعبة؟'),
        content: const Text('النقط هتضيع لو خرجتوا دلوقتي.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('نكمّل')),
          TextButton(key: const Key('leave'), onPressed: () => Navigator.of(c).pop(true), child: const Text('اخرج')),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: game,
        builder: (context, _) => PopScope(
          canPop: game.over || game.left == game.cells.length,
          onPopInvokedWithResult: (did, _) {
            if (!did) _askLeave();
          },
          child: Scaffold(
            body: Stage(
              lit: game.over ? null : game.turn,
              child: SafeArea(child: game.over ? _Podium(game: game) : _board()),
            ),
          ),
        ),
      );

  Widget _board() => Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 6), child: ScoreBar(game: game)),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 16), children: [
            for (final row in game.board)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  decoration: BoxDecoration(color: Tones.paper, borderRadius: BorderRadius.circular(20)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(row.first.category.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Tones.ink)),
                    const SizedBox(height: 8),
                    Row(children: [
                      for (final (i, cell) in row.indexed) ...[
                        if (i > 0) const SizedBox(width: 10),
                        Expanded(child: _CellButton(game: game, cell: cell, onTap: () => _open(cell))),
                      ],
                    ]),
                  ]),
                ),
              ),
          ]),
        ),
      ]);
}

/// Both teams with their points; the one whose turn it is stands out.
class ScoreBar extends StatelessWidget {
  final Game game;
  const ScoreBar({super.key, required this.game});

  @override
  Widget build(BuildContext context) => Row(children: [
        for (var i = 0; i < 2; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: game.turn == i ? game.teams[i].color : game.teams[i].color.withValues(alpha: .28),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(game.teams[i].name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: game.turn == i ? Tones.ink : Colors.white)),
                Text('${game.teams[i].score}',
                    key: Key('score-$i'),
                    style: TextStyle(fontSize: 30, height: 1.2, fontWeight: FontWeight.w800, color: game.turn == i ? Tones.ink : Colors.white)),
                Text(game.turn == i ? 'دوركم تختاروا' : 'استنوا دوركم',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: game.turn == i ? Tones.ink : Colors.white70)),
              ]),
            ),
          ),
        ],
      ]);
}

class _CellButton extends StatelessWidget {
  final Game game;
  final Cell cell;
  final VoidCallback onTap;
  const _CellButton({required this.game, required this.cell, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final won = cell.wonBy;
    final bg = !cell.done
        ? cell.category.color
        : won == null
            ? const Color(0xFFE6DDCD)
            : game.teams[won].color.withValues(alpha: .35);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('cell-${cell.category.id}-${cell.question.level}'),
        borderRadius: BorderRadius.circular(14),
        onTap: cell.done ? null : onTap,
        child: SizedBox(
          height: 54,
          child: Center(
            child: cell.done
                ? Icon(won == null ? Icons.remove_rounded : Icons.check_rounded, color: Tones.ink.withValues(alpha: .7))
                : Text('${cell.question.points}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ),
      ),
    );
  }
}

class _Podium extends StatefulWidget {
  final Game game;
  const _Podium({required this.game});

  @override
  State<_Podium> createState() => _PodiumState();
}

class _PodiumState extends State<_Podium> {
  final _card = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final w = g.winner;
    final title = w == null ? 'تعادل!' : 'فريق ${w.name} كسب!';
    final top = g.teams.map((t) => t.score).reduce((a, b) => a > b ? a : b);
    return ListView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 20), children: [
      RepaintBoundary(
        key: _card,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 0),
          decoration: BoxDecoration(color: Tones.night, borderRadius: BorderRadius.circular(26)),
          child: Column(children: [
            const Icon(Icons.emoji_events_rounded, size: 84, color: Tones.gold),
            Text(title,
                key: const Key('winner'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 32, height: 1.4, fontWeight: FontWeight.w800, color: Colors.white)),
            const SizedBox(height: 18),
            SizedBox(
              height: 230,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final (i, t) in g.teams.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      height: 110 + (top == 0 ? 0 : 120 * t.score / top),
                      padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
                      decoration: BoxDecoration(color: t.color, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
                      child: Column(children: [
                        FittedBox(child: Text(t.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Tones.ink))),
                        Text('${t.score}', style: const TextStyle(fontSize: 38, height: 1.2, fontWeight: FontWeight.w800, color: Tones.ink)),
                      ]),
                    ),
                  ),
                ],
              ]),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 18),
      FilledButton(
        key: const Key('new-game'),
        style: FilledButton.styleFrom(backgroundColor: Tones.gold, foregroundColor: Tones.ink),
        onPressed: () {
          // The end of a game is the only place where a full-screen ad may appear.
          Ads.onBreak();
          Navigator.of(context).pop();
        },
        child: const Text('لعبة جديدة'),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        key: const Key('share'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          foregroundColor: Colors.white,
          side: const BorderSide(color: Colors.white54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w700),
        ),
        onPressed: () => shareCard(_card, '$title\n${Kit.of(context).shareLine}\n${Kit.of(context).storeUrl}', file: 'fareeqen.png'),
        icon: const Icon(Icons.share_rounded),
        label: const Text('ابعت النتيجة في الجروب'),
      ),
    ]);
  }
}
