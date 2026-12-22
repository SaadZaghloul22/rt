import 'package:flutter/material.dart';

import '../data/phrases.dart';
import '../data/words.dart';
import '../services/voice.dart';
import 'common.dart';

/// One phrase filling the screen: made to be held up and shown.
class ShowScreen extends StatefulWidget {
  final Talk talk;
  final Voice voice;
  final Phrase phrase;
  const ShowScreen({super.key, required this.talk, required this.voice, required this.phrase});

  @override
  State<ShowScreen> createState() => _ShowScreenState();
}

class _ShowScreenState extends State<ShowScreen> {
  Talk get talk => widget.talk;
  Phrase get p => widget.phrase;
  Phrase? _answer;

  @override
  void dispose() {
    widget.voice.stop();
    super.dispose();
  }

  void _say({bool slow = false}) => speak(context, widget.voice, talk.their(p), talk.theirs, slow: slow);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: talk,
        builder: (context, _) {
          final help = guide(talk, p);
          final saved = talk.saved.contains(p.id), listed = talk.today.containsKey(p.id);
          final answers = talk.topics.firstWhere((t) => t.id == 'answers').phrases;
          return Scaffold(
            backgroundColor: Pal.ground,
            appBar: bar(context, context.t('c_${p.topic}'), actions: [
              IconButton(
                key: const Key('save'),
                tooltip: context.t('saved'),
                onPressed: () => talk.toggleSaved(p),
                icon: Icon(saved ? Icons.star_rounded : Icons.star_border_rounded),
              ),
              IconButton(
                key: const Key('list'),
                tooltip: context.t('today'),
                onPressed: () {
                  talk.toggleToday(p);
                  if (!listed) tell(context, context.t('added'));
                },
                icon: Icon(listed ? Icons.playlist_add_check_rounded : Icons.playlist_add_rounded),
              ),
            ]),
            body: ListView(padding: EdgeInsets.fromLTRB(18, 18, 18, 24 + MediaQuery.paddingOf(context).bottom), children: [
              Center(child: Picture(p.picture, size: 116)),
              const SizedBox(height: 14),
              Text(talk.my(p), textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, height: 1.5, fontWeight: FontWeight.w700, color: Pal.ink)),
              const SizedBox(height: 14),
              Material(
                color: Pal.teal,
                borderRadius: BorderRadius.circular(28),
                child: InkWell(
                  key: const Key('theirs'),
                  borderRadius: BorderRadius.circular(28),
                  onTap: _say,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Column(children: [
                      Foreign(talk.their(p), talk.theirs, align: TextAlign.center, style: const TextStyle(fontSize: 31, height: 1.45, fontWeight: FontWeight.w800, color: Colors.white)),
                      if (help != null) ...[
                        const SizedBox(height: 14),
                        Text(context.t('say'), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: Pal.sun)),
                        Text(help, textAlign: TextAlign.center, textDirection: talk.mine == 'ar' ? TextDirection.rtl : TextDirection.ltr, style: const TextStyle(fontSize: 18, height: 1.5, color: Color(0xFFD5EDF1))),
                      ],
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    key: const Key('speak'),
                    style: FilledButton.styleFrom(backgroundColor: Pal.orange, foregroundColor: Colors.white, minimumSize: const Size(0, 56), padding: const EdgeInsets.symmetric(horizontal: 10)),
                    onPressed: _say,
                    icon: const Icon(Icons.volume_up_rounded, size: 28),
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('speak'))),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    key: const Key('slow'),
                    style: OutlinedButton.styleFrom(foregroundColor: Pal.deep, side: const BorderSide(color: Pal.orange, width: 1.4), minimumSize: const Size(0, 56), padding: const EdgeInsets.symmetric(horizontal: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    onPressed: () => _say(slow: true),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(context.t('slow'), style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800))),
                  ),
                ),
              ]),
              const SizedBox(height: 24),
              Text(context.t('answer'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Pal.ink)),
              Text(context.t('answerHint'), style: const TextStyle(fontSize: 14.5, height: 1.5, color: Color(0xFF7A5545))),
              const SizedBox(height: 10),
              if (_answer != null)
                Container(
                  key: const Key('answer'),
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: BoxDecoration(color: Pal.sun, borderRadius: BorderRadius.circular(22)),
                  child: Row(children: [
                    Text(_answer!.picture, style: const TextStyle(fontSize: 34)),
                    const SizedBox(width: 14),
                    Expanded(child: Text(talk.myAnswer(_answer!), style: const TextStyle(fontSize: 25, height: 1.4, fontWeight: FontWeight.w800, color: Pal.ink))),
                  ]),
                ),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in answers)
                  ActionChip(
                    key: Key('a-${a.id}'),
                    backgroundColor: a.id == _answer?.id ? Pal.mist : Colors.white,
                    side: const BorderSide(color: Color(0xFFBFDCE1)),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                    label: Text('${a.picture}  ${talk.theirAnswer(a)}', textDirection: rtlOf(talk.theirs) ? TextDirection.rtl : TextDirection.ltr, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Pal.teal)),
                    onPressed: () {
                      setState(() => _answer = a);
                      speak(context, widget.voice, talk.myAnswer(a), talk.mine);
                    },
                  ),
              ]),
            ]),
          );
        },
      );
}
