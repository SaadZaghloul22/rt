import 'dart:math';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';

import '../art/henna.dart';
import '../art/painter.dart';
import '../data/look.dart';
import '../data/words.dart';
import '../kit/kit.dart';
import 'common.dart';
import 'home_screen.dart';
import 'steps_screen.dart';
import 'try_screen.dart';

class DesignScreen extends StatefulWidget {
  final Look look;
  final Shelf shelf;
  const DesignScreen({super.key, required this.look, required this.shelf});

  @override
  State<DesignScreen> createState() => _DesignScreenState();
}

class _DesignScreenState extends State<DesignScreen> {
  late Look _look = widget.look;
  final _dice = Random();
  bool _busy = false;

  void _set(Look look) => setState(() => _look = look);

  Future<void> _picture(Future<void> Function(BuildContext context) then) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await then(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share([Ground ground = Ground.skin]) => _picture((context) async {
        final text = '${context.t('shareText')}\n${Kit.of(context).storeUrl}';
        final png = await renderPicture(_look, context.t('app'), ground: ground);
        await sharePng(png, text, file: 'henna.png');
      });

  Future<void> _save() => _picture((context) async {
        final ok = context.t('savedOk'), fail = context.t('saveFail');
        final png = await renderPicture(_look, context.t('app'));
        var saved = true;
        try {
          await Gal.putImageBytes(png, name: 'henna_${_look.style}_${_look.seed}');
        } catch (e) {
          debugPrint('save: $e');
          saved = false;
        }
        if (context.mounted) say(context, saved ? ok : fail);
      });

  @override
  Widget build(BuildContext context) {
    final kept = widget.shelf.has(_look);
    final short = MediaQuery.sizeOf(context).height < 640;
    return Scaffold(
      backgroundColor: _look.body == 'motif' ? skins[_look.skin] : Pal.cream,
      appBar: AppBar(
        backgroundColor: Pal.wine,
        foregroundColor: Pal.pale,
        titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['ShotDevanagari', 'ShotBengali'], fontSize: 19, fontWeight: FontWeight.w800, color: Pal.pale),
        title: Text('${context.t(_look.style)} · ${context.t(_look.body)}'),
        actions: [
          IconButton(
            key: const Key('heart'),
            tooltip: context.t('heart'),
            onPressed: () => setState(() => widget.shelf.toggle(_look)),
            icon: Icon(kept ? Icons.favorite_rounded : Icons.favorite_border_rounded),
          ),
          IconButton(key: const Key('share'), tooltip: context.t('share'), onPressed: _busy ? null : _share, icon: const Icon(Icons.share_rounded)),
          PopupMenuButton<String>(
            key: const Key('more'),
            onSelected: (v) => v == 'save' ? _save() : _share(Ground.paper),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'save', child: Text(context.t('save'))),
              PopupMenuItem(value: 'sheet', child: Text(context.t('sheet'))),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: InteractiveViewer(
            maxScale: 5,
            child: SizedBox.expand(
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: RepaintBoundary(child: CustomPaint(key: const Key('canvas'), painter: HennaPainter(_look), isComplex: true)),
              ),
            ),
          ),
        ),
        Material(
          color: Colors.white,
          elevation: 10,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * (short ? .5 : .46)),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(0, 14, 0, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('new'),
                        style: FilledButton.styleFrom(backgroundColor: Pal.wine, foregroundColor: Pal.pale, padding: const EdgeInsets.symmetric(horizontal: 12)),
                        onPressed: () => _set(_look.copyWith(seed: _dice.nextInt(900000) + 1000000)),
                        icon: const Icon(Icons.auto_awesome_rounded),
                        label: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('new'))),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filled(
                      key: const Key('try'),
                      tooltip: context.t('try'),
                      style: IconButton.styleFrom(backgroundColor: Pal.gold, foregroundColor: Pal.dark, minimumSize: const Size(56, 52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TryScreen(look: _look))),
                      icon: const Icon(Icons.add_a_photo_rounded),
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: OutlinedButton.icon(
                    key: const Key('steps'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Pal.wine,
                      minimumSize: const Size.fromHeight(50),
                      side: const BorderSide(color: Pal.wine, width: 1.4),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StepsScreen(look: _look))),
                    icon: const Icon(Icons.gesture_rounded),
                    label: Text(context.t('steps'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                  ),
                ),
                const SizedBox(height: 12),
                Choices(group: 'pick', ids: styles, chosen: _look.style, onPick: (s) => _set(_look.copyWith(style: s))),
                const SizedBox(height: 8),
                Choices(group: 'place', ids: bodyChoices, chosen: _look.body, onPick: (b) => _set(_look.copyWith(body: b))),
                const SizedBox(height: 8),
                ListTile(
                  key: const Key('edit-name'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  visualDensity: VisualDensity.compact,
                  leading: const Icon(Icons.edit_rounded, color: Pal.gold),
                  title: Text(_look.name.isEmpty ? context.t('noName') : _look.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(context.t('nameShort')),
                  onTap: () async {
                    final name = await askName(context, _look.name);
                    if (name == null) return;
                    widget.shelf.choose(name: name);
                    _set(_look.copyWith(name: name.trim()));
                  },
                ),
                _colors('ink', inks, _look.ink, (i) {
                  widget.shelf.choose(ink: i);
                  _set(_look.copyWith(ink: i));
                }),
                _colors('skin', skins, _look.skin, (i) {
                  widget.shelf.choose(skin: i);
                  _set(_look.copyWith(skin: i));
                }),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _colors(String group, List<Color> colors, int chosen, ValueChanged<int> onPick) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 2, spacing: 12, children: [
          Text(context.t(group), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
          Swatches(group: group, colors: colors, chosen: chosen, onPick: onPick),
        ]),
      );
}
