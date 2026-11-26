import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../data/currencies.dart';
import '../l10n/strings.dart';
import '../state/app_state.dart';

/// Pill showing a currency; tap opens the picker.
class CurrencyButton extends StatelessWidget {
  const CurrencyButton({super.key, required this.code, required this.onPicked, this.label});
  final String code;
  final ValueChanged<String> onPicked;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final lang = context.select<AppState, String>((s) => s.lang);
    final c = curOf(code);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          final v = await pickCurrency(context, code);
          if (v != null) onPicked(v);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(children: [
            Text(c.flag, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (label != null) Text(label!, style: TextStyle(fontSize: 11, color: scheme.onSurface.withValues(alpha: .6))),
                Text(c.code, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                Text(c.name(lang), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
              ]),
            ),
            const Icon(Icons.expand_more),
          ]),
        ),
      ),
    );
  }
}

Future<String?> pickCurrency(BuildContext context, String current) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _Picker(current: current),
    );

class _Picker extends StatefulWidget {
  const _Picker({required this.current});
  final String current;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final lang = s.lang;
    final all = s.codes;
    final fav = s.favorites.where(all.contains).toList();
    bool match(String code) {
      if (q.isEmpty) return true;
      final c = curOf(code);
      final ql = q.toLowerCase();
      return code.toLowerCase().contains(ql) || c.ar.contains(q) || c.en.toLowerCase().contains(ql);
    }

    final list = [
      ...fav.where(match),
      ...all.where((c) => !fav.contains(c) && match(c)),
    ];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .82,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            key: const Key('cur-search'),
            decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: context.t('search')),
            onChanged: (v) => setState(() => q = v.trim()),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final c = curOf(list[i]);
              return ListTile(
                key: Key('cur-${c.code}'),
                leading: Text(c.flag, style: const TextStyle(fontSize: 26)),
                title: Text(c.name(lang), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(c.code),
                trailing: c.code == widget.current
                    ? Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary)
                    : (s.isFavorite(c.code) ? const Icon(Icons.star, color: AppColors.teal, size: 18) : null),
                onTap: () => Navigator.pop(context, c.code),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Simple line chart, left (old) to right (new).
class LineChart extends StatelessWidget {
  const LineChart(this.values, {super.key, this.height = 160});
  final List<double> values;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _LinePainter(values, Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.outlineVariant),
        ),
      );
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.v, this.color, this.grid);
  final List<double> v;
  final Color color;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (v.length < 2) return;
    final lo = v.reduce(math.min), hi = v.reduce(math.max);
    final span = (hi - lo).abs() < 1e-12 ? 1.0 : hi - lo;
    const pad = 10.0;
    Offset p(int i) => Offset(i / (v.length - 1) * size.width, pad + (1 - (v[i] - lo) / span) * (size.height - 2 * pad));
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var k = 0; k <= 3; k++) {
      final y = pad + k / 3 * (size.height - 2 * pad);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
    }
    final path = Path()..moveTo(p(0).dx, p(0).dy);
    for (var i = 1; i < v.length; i++) {
      path.lineTo(p(i).dx, p(i).dy);
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: .25), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size));
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(p(v.length - 1), 4.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.v != v || o.color != color;
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.bad.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.wifi_off, size: 18, color: AppColors.bad),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );
}
