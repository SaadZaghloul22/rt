import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/game.dart';
import '../kit/kit.dart';
import '../widgets/stage.dart';
import 'board_screen.dart';

class SetupScreen extends StatefulWidget {
  final List<Category> categories;
  final SharedPreferences prefs;
  final Random? random;
  const SetupScreen({super.key, required this.categories, required this.prefs, this.random});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  static const _defaults = ['الأسود', 'النمور'];
  late final _names = [
    for (var i = 0; i < 2; i++) TextEditingController(text: widget.prefs.getString('team_$i') ?? _defaults[i]),
  ];
  late final Set<String> _chosen = {'amthal', 'geo', 'alghaz', 'tahadi'};

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  void _toggle(Category c) => setState(() {
        if (_chosen.contains(c.id)) {
          _chosen.remove(c.id);
        } else if (_chosen.length < Game.maxCategories) {
          _chosen.add(c.id);
        } else {
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(const SnackBar(content: Text('أقصى عدد 6 فئات في اللعبة الواحدة'), behavior: SnackBarBehavior.floating));
        }
      });

  void _surprise() => setState(() {
        final ids = widget.categories.map((c) => c.id).toList()..shuffle(widget.random);
        _chosen
          ..clear()
          ..addAll(ids.take(4));
      });

  Future<void> _start() async {
    FocusScope.of(context).unfocus();
    final names = <String>[];
    for (var i = 0; i < 2; i++) {
      final typed = _names[i].text.trim();
      names.add(typed.isEmpty ? _defaults[i] : typed);
      await widget.prefs.setString('team_$i', names[i]);
    }
    if (names[0] == names[1]) names[1] = '${names[1]} 2';
    if (!mounted) return;
    final game = Game(
      teams: [Team(names[0], Tones.teamA), Team(names[1], Tones.teamB)],
      categories: widget.categories.where((c) => _chosen.contains(c.id)).toList(),
      picker: QuestionPicker(widget.prefs, widget.random),
    );
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BoardScreen(game: game)));
    game.dispose();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final enough = _chosen.length >= Game.minCategories;
    return Scaffold(
      body: Stage(
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(18, 6, 18, 12), children: [
                Row(children: [
                  const Expanded(
                    child: Text('فريقين', style: TextStyle(fontSize: 38, height: 1.3, fontWeight: FontWeight.w800, color: Tones.gold)),
                  ),
                  IconButton(
                    key: const Key('settings'),
                    tooltip: 'الإعدادات',
                    onPressed: () => showKitSettings(
                      context,
                      about: '${widget.categories.fold(0, (n, c) => n + c.questions.length)} سؤال وتحدي في ${widget.categories.length} فئة.',
                    ),
                    icon: const Icon(Icons.settings_rounded, color: Colors.white),
                  ),
                ]),
                const Text('موبايل واحد في النص، والقعدة نصين.', style: TextStyle(fontSize: 16, color: Colors.white)),
                const SizedBox(height: 18),
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(child: _TeamField(key: const Key('team-0'), controller: _names[0], color: Tones.teamA, label: 'الفريق الأول')),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('ضد', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                  Expanded(child: _TeamField(key: const Key('team-1'), controller: _names[1], color: Tones.teamB, label: 'الفريق التاني')),
                ]),
                const SizedBox(height: 22),
                Row(children: [
                  Expanded(
                    child: Text('اختاروا الفئات (${_chosen.length} من ${Game.maxCategories})',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                  TextButton.icon(
                    key: const Key('surprise'),
                    onPressed: _surprise,
                    icon: const Icon(Icons.shuffle_rounded, color: Tones.gold),
                    label: const Text('اختارلنا', style: TextStyle(color: Tones.gold, fontWeight: FontWeight.w800)),
                  ),
                ]),
                const SizedBox(height: 8),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final c in widget.categories) _CategoryChip(category: c, on: _chosen.contains(c.id), onTap: () => _toggle(c)),
                ]),
                const RateCard(title: 'القعدة حلوة؟'),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('start'),
                  style: FilledButton.styleFrom(backgroundColor: Tones.gold, foregroundColor: Tones.ink, minimumSize: const Size(64, 58)),
                  onPressed: enough ? _start : null,
                  child: Text(enough ? 'يلا نبدأ' : 'اختاروا 3 فئات على الأقل'),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _TeamField extends StatelessWidget {
  final TextEditingController controller;
  final Color color;
  final String label;
  const _TeamField({super.key, required this.controller, required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Tones.ink)),
          TextField(
            controller: controller,
            maxLength: 14,
            textInputAction: TextInputAction.done,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Tones.ink),
            cursorColor: Tones.ink,
            decoration: const InputDecoration(
              isDense: true,
              counterText: '',
              contentPadding: EdgeInsets.symmetric(vertical: 4),
              border: InputBorder.none,
              enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0x6622162E), width: 1.5)),
              focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Tones.ink, width: 2)),
            ),
          ),
        ]),
      );
}

class _CategoryChip extends StatelessWidget {
  final Category category;
  final bool on;
  final VoidCallback onTap;
  const _CategoryChip({required this.category, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? Tones.paper : const Color(0x26FFFFFF),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: InkWell(
            key: Key('cat-${category.id}'),
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(on ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded, size: 20, color: on ? category.color : Colors.white),
                const SizedBox(width: 8),
                Text(category.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: on ? Tones.ink : Colors.white)),
              ]),
            ),
          ),
        ),
      );
}
