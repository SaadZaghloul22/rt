import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/beads.dart';
import '../data/pattern.dart';
import '../data/words.dart';
import '../services/convert.dart';
import '../widgets/grid.dart';
import 'edit_screen.dart';
import 'home_screen.dart';

const _tints = [0xD3302F, 0xF07F2E, 0xFBCB3C, 0x3E9A46, 0x2AA6A0, 0x2F7BC1, 0x7E57A8, 0xF08CA6, 0x2B2A2E, 0xF7F7F2];

/// A name in beads, in any alphabet.
class WordScreen extends StatefulWidget {
  final Box box;
  const WordScreen({super.key, required this.box});

  @override
  State<WordScreen> createState() => _WordScreenState();
}

class _WordScreenState extends State<WordScreen> {
  final _text = TextEditingController();
  int _ink = 7;
  int? _border = 9;
  int _tall = 18;
  Pattern? _pattern;
  int _turn = 0;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    final turn = ++_turn;
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _pattern = null);
      return;
    }
    TextPainter lay(double size) => TextPainter(
          text: TextSpan(text: text, style: TextStyle(fontFamily: 'Cairo', fontFamilyFallback: const ['ShotJapanese'], fontSize: size, height: 1.7, letterSpacing: RegExp('[A-Za-z0-9]').hasMatch(text) ? size * .06 : 0, fontWeight: FontWeight.w800, color: Colors.black)),
          textDirection: ui.TextDirection.ltr,
          maxLines: 1,
        )..layout();
    ui.Picture draw(double size) {
      final recorder = ui.PictureRecorder();
      final t = lay(size);
      t.paint(Canvas(recorder), Offset.zero);
      t.dispose();
      return recorder.endRecording();
    }

    Size measure(double size) {
      final t = lay(size);
      final s = t.size;
      t.dispose();
      return s;
    }

    final brand = widget.box.brand;
    final p = await lettering(draw, measure, brand, tall: _tall, ink: brand.nearestRgb(_tints[_ink]), border: _border == null ? null : brand.nearestRgb(_tints[_border!]));
    p.title = text;
    if (mounted && turn == _turn) setState(() => _pattern = p);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Pal.ground,
        appBar: AppBar(
          backgroundColor: Pal.blue,
          foregroundColor: Colors.white,
          titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['ShotJapanese'], fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white),
          title: Text(context.t('word')),
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            height: 210,
            padding: const EdgeInsets.all(14),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: boardColor, borderRadius: BorderRadius.circular(20)),
            child: _pattern == null ? const Icon(Icons.text_fields_rounded, size: 72, color: Color(0xFFC3CBDC)) : PatternView(key: const Key('word-view'), pattern: _pattern!, brand: widget.box.brand),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('word-input'),
            controller: _text,
            maxLength: 12,
            autofocus: true,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
            decoration: InputDecoration(labelText: context.t('text'), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
            onChanged: (_) => _make(),
          ),
          _row('letters', _ink, (i) => _ink = i ?? _ink, false),
          _row('border', _border, (i) => _border = i, true),
          const SizedBox(height: 10),
          Text(context.tn('height', _tall), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Pal.deep)),
          Slider(
            value: _tall.toDouble(),
            min: 12,
            max: 29,
            divisions: 17,
            onChanged: (v) {
              _tall = v.round();
              setState(() {});
              _make();
            },
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('word-make'),
            style: FilledButton.styleFrom(backgroundColor: Pal.coral, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(54)),
            onPressed: _pattern == null
                ? null
                : () {
                    widget.box.save(_pattern!);
                    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => EditScreen(box: widget.box, pattern: _pattern!)));
                  },
            icon: const Icon(Icons.grid_on_rounded),
            label: Text(context.t('make')),
          ),
        ]),
      );

  Widget _row(String key, int? chosen, void Function(int?) set, bool none) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(context.t(key), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: Pal.deep)),
          const SizedBox(height: 4),
          Wrap(spacing: 4, runSpacing: 4, children: [
            if (none) _dot(Key('$key-none'), null, chosen == null, () => set(null)),
            for (var i = 0; i < _tints.length; i++) _dot(Key('$key-$i'), Color(0xFF000000 | _tints[i]), chosen == i, () => set(i)),
          ]),
        ]),
      );

  Widget _dot(Key key, Color? color, bool on, VoidCallback pick) => InkResponse(
        key: key,
        radius: 24,
        onTap: () {
          setState(pick);
          _make();
        },
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color ?? Colors.white, shape: BoxShape.circle, border: Border.all(color: on ? Pal.coral : const Color(0x33000000), width: on ? 4 : 1)),
            child: color == null ? const Icon(Icons.block_rounded, color: Color(0xFF9AA3B8)) : null,
          ),
        ),
      );
}
