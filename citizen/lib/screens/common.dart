import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/voice.dart';

class Pal {
  static const navy = Color(0xFF12284B);
  static const deep = Color(0xFF0B1930);
  static const gold = Color(0xFFDDB95F);
  static const paper = Color(0xFFF3F1EA);
  static const ink = Color(0xFF16243B);
  static const soft = Color(0xFF5C6B82);
  static const arabic = Color(0xFF1F6584);
  static const green = Color(0xFF1C7A57);
  static const greenBack = Color(0xFFE2F3EB);
  static const red = Color(0xFFB4382F);
  static const redBack = Color(0xFFFBE7E4);
  static const goldBack = Color(0xFFFBF1D8);
}

/// German or English text on an Arabic page: runs left to right.
class Foreign extends StatelessWidget {
  final String text;
  final TextStyle style;
  const Foreign(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) => Text(text, textDirection: TextDirection.ltr, textAlign: TextAlign.left, style: style);
}

void tell(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

Future<void> speak(BuildContext context, Voice voice, String text, {required bool german, bool slow = false}) async {
  final messenger = ScaffoldMessenger.of(context);
  if (await voice.say(text, german: german, slow: slow)) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text('صوت اللغة ${german ? 'الألمانية' : 'الإنجليزية'} غير مثبت على هاتفك. ثبّته من إعدادات الهاتف: تحويل النص إلى كلام.'),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 6),
    ));
}

AppBar bar(String title, {List<Widget>? actions, PreferredSizeWidget? bottom}) => AppBar(
      backgroundColor: Pal.navy,
      foregroundColor: Colors.white,
      titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
      title: Text(title),
      actions: actions,
      bottom: bottom,
    );

/// A thin line under the bar that shows how far the round is.
class RoundLine extends StatelessWidget implements PreferredSizeWidget {
  final double value;
  const RoundLine(this.value, {super.key});

  @override
  Size get preferredSize => const Size.fromHeight(5);

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(value: value.clamp(0, 1), minHeight: 5, color: Pal.gold, backgroundColor: Pal.deep);
}

/// The fine crossing lines of a passport page.
class Guilloche extends CustomPainter {
  final Color color;
  const Guilloche({this.color = const Color(0x26DDB95F)});

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = color;
    const lines = 22;
    for (var k = 0; k < lines; k++) {
      final path = Path(), turn = k / lines * math.pi * 2;
      for (var x = 0.0; x <= size.width; x += 5) {
        final u = x / size.width;
        final swell = .30 + .16 * math.sin(u * math.pi * 3 + .6);
        final y = size.height * (.52 + swell * math.sin(u * math.pi * 5 + turn) + .10 * math.sin(u * math.pi * 11 - turn));
        x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(Guilloche old) => old.color != color;
}

/// The flags of the two countries, plain enough for a small button.
class FlagPainter extends CustomPainter {
  final bool german;
  const FlagPainter(this.german);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5)));
    final p = Paint();
    if (german) {
      const c = [Color(0xFF16181C), Color(0xFFD23A2E), Color(0xFFF2C14B)];
      for (var i = 0; i < 3; i++) {
        canvas.drawRect(Rect.fromLTWH(0, size.height / 3 * i, size.width, size.height / 3 + 1), p..color = c[i]);
      }
      return;
    }
    final h = size.height / 13;
    for (var i = 0; i < 13; i++) {
      canvas.drawRect(Rect.fromLTWH(0, h * i, size.width, h + .5), p..color = i.isEven ? const Color(0xFFC03A36) : Colors.white);
    }
    final box = Size(size.width * .42, h * 7);
    canvas.drawRect(Offset.zero & box, p..color = const Color(0xFF2B3F73));
    p.color = Colors.white;
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 4; c++) {
        canvas.drawCircle(Offset(box.width * (c + .5) / 4, box.height * (r + .5) / 3), h * .42, p);
      }
    }
  }

  @override
  bool shouldRepaint(FlagPainter old) => old.german != german;
}

class Flag extends StatelessWidget {
  final bool german;
  const Flag(this.german, {super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(30, 20), painter: FlagPainter(german));
}

/// A border stamp: earned when every question of a topic was answered right.
class Stamp extends StatelessWidget {
  final String title;
  final String? day;
  final Color color;
  final double angle, size;
  final bool round;
  const Stamp(this.title, {super.key, this.day, this.color = Pal.green, this.angle = -.12, this.size = 78, this.round = false});

  @override
  Widget build(BuildContext context) {
    final earned = day != null;
    final c = earned ? color : const Color(0xFFB9BFCA);
    return Transform.rotate(
      angle: earned ? angle : 0,
      child: CustomPaint(
        painter: _StampBorder(c, round, earned),
        child: SizedBox(
          width: size,
          height: round ? size : size * .74,
          child: Padding(
            padding: EdgeInsets.all(size * (round ? .17 : .11)),
            child: FittedBox(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w800, color: c)),
                Text(day ?? '· · ·', textDirection: TextDirection.ltr, style: TextStyle(fontSize: 10.5, height: 1.3, fontWeight: FontWeight.w700, color: c)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _StampBorder extends CustomPainter {
  final Color color;
  final bool round, earned;
  const _StampBorder(this.color, this.round, this.earned);

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(2);
    final corner = Radius.circular(round ? size.width / 2 : 9);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = earned ? 2.6 : 1.3
      ..color = color;
    if (!earned) {
      final path = Path()..addRRect(RRect.fromRectAndRadius(r, corner));
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 8) {
          canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), p);
        }
      }
      return;
    }
    canvas.drawRRect(RRect.fromRectAndRadius(r, corner), p);
    canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(4.5), Radius.circular(round ? size.width / 2 : 6)), p..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_StampBorder old) => old.color != color || old.earned != earned || old.round != round;
}

/// White rounded panel.
class Sheet extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color? border;
  final VoidCallback? onTap;
  const Sheet({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color = Colors.white, this.border, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: border == null ? BorderSide.none : BorderSide(color: border!, width: 1.6)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      );
}

const bigButton = Size.fromHeight(54);
const bigText = TextStyle(fontFamily: 'Cairo', fontSize: 17, fontWeight: FontWeight.w800);

ButtonStyle filled([Color back = Pal.navy, Color front = Colors.white]) => FilledButton.styleFrom(
      backgroundColor: back,
      foregroundColor: front,
      minimumSize: bigButton,
      textStyle: bigText,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );

ButtonStyle outlined([Color front = Pal.navy]) => OutlinedButton.styleFrom(
      foregroundColor: front,
      minimumSize: bigButton,
      textStyle: bigText,
      side: BorderSide(color: front, width: 1.6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );

/// The buttons under a question, clear of the system bar.
class Foot extends StatelessWidget {
  final Widget child;
  const Foot({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        elevation: 10,
        shadowColor: const Color(0x55000000),
        child: SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: child)),
      );
}
