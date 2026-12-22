import 'package:flutter/material.dart';

import '../data/glossary.dart';
import '../services/voice.dart';
import 'common.dart';

/// The words that decide the answer, to learn by themselves.
class WordsScreen extends StatefulWidget {
  final Voice voice;
  const WordsScreen({super.key, required this.voice});

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  String _find = '';

  @override
  void dispose() {
    widget.voice.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _find.trim().toLowerCase();
    final list = [for (final w in glossary) if (q.isEmpty || w.german.toLowerCase().contains(q) || w.arabic.contains(q)) w];
    return Scaffold(
      backgroundColor: Pal.paper,
      appBar: bar('كلمات الامتحان'),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
          child: TextField(
            key: const Key('find'),
            onChanged: (t) => setState(() => _find = t),
            decoration: InputDecoration(
              hintText: 'ابحث بالألمانية أو العربية',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('لا توجد كلمة بهذا الشكل', style: TextStyle(fontSize: 16, color: Pal.soft)))
              : ListView.separated(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => Sheet(
                    key: Key('word-$i'),
                    padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 16, 6),
                    onTap: () => speak(context, widget.voice, list[i].german, german: true, slow: true),
                    child: Row(textDirection: TextDirection.ltr, children: [
                      const Padding(padding: EdgeInsets.all(10), child: Icon(Icons.volume_up_rounded, color: Pal.arabic, size: 22)),
                      Expanded(
                        flex: 6,
                        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Foreign(list[i].german, style: const TextStyle(fontSize: 16.5, height: 1.5, fontWeight: FontWeight.w700, color: Pal.ink))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(flex: 5, child: Text(list[i].arabic, textAlign: TextAlign.right, style: const TextStyle(fontSize: 16, height: 1.5, fontWeight: FontWeight.w600, color: Pal.arabic))),
                    ]),
                  ),
                ),
        ),
      ]),
    );
  }
}
