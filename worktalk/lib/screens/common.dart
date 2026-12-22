import 'package:flutter/material.dart';

import '../data/phrases.dart';
import '../data/respell.dart';
import '../data/words.dart';
import '../services/voice.dart';
import 'show_screen.dart';

class Pal {
  static const orange = Color(0xFFE4572E);
  static const deep = Color(0xFFA63A1B);
  static const sun = Color(0xFFFFC857);
  static const teal = Color(0xFF17697A);
  static const mist = Color(0xFFE3F1F3);
  static const ground = Color(0xFFFFF6EE);
  static const ink = Color(0xFF3A1B0E);
}

bool rtlOf(String lang) => lang == 'ar' || lang == 'ur';

/// Text in the other person's language, whatever way the page runs.
class Foreign extends StatelessWidget {
  final String text, lang;
  final TextStyle style;
  final TextAlign align;
  final int? lines;
  const Foreign(this.text, this.lang, {super.key, required this.style, this.align = TextAlign.start, this.lines});

  @override
  Widget build(BuildContext context) => Text(
        text,
        textDirection: rtlOf(lang) ? TextDirection.rtl : TextDirection.ltr,
        textAlign: align == TextAlign.start ? (Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left) : align,
        maxLines: lines,
        overflow: lines == null ? null : TextOverflow.ellipsis,
        style: style,
      );
}

/// How to read the other person's words with my own letters; null when there is nothing useful to add.
String? guide(Talk talk, Phrase p) {
  if (talk.theirs == 'ar') {
    final latin = p.latin(speakerWoman: talk.meWoman, listenerWoman: talk.themWoman);
    return talk.mine == 'bn' || talk.mine == 'hi' ? '${fromLatin(latin, talk.mine)}\n$latin' : latin;
  }
  return talk.mine == 'ar' ? toArabic(talk.their(p), talk.theirs) : null;
}

void tell(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

Future<void> speak(BuildContext context, Voice voice, String text, String lang, {bool slow = false}) async {
  final sorry = context.t('noVoice');
  final messenger = ScaffoldMessenger.of(context);
  if (await voice.say(text, lang, slow: slow)) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(sorry), behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 6)));
}

class Picture extends StatelessWidget {
  final String emoji;
  final double size;
  final Color color;
  const Picture(this.emoji, {super.key, this.size = 52, this.color = const Color(0xFFFFE7D6)});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: Text(emoji, style: TextStyle(fontSize: size * .5, height: 1.2), textScaler: TextScaler.noScaling),
        ),
      );
}

/// One phrase in a list: mine, theirs, voice and today's list.
class PhraseTile extends StatelessWidget {
  final Talk talk;
  final Voice voice;
  final Phrase phrase;
  const PhraseTile({super.key, required this.talk, required this.voice, required this.phrase});

  @override
  Widget build(BuildContext context) {
    final listed = talk.today.containsKey(phrase.id);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('phrase-${phrase.id}'),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShowScreen(talk: talk, voice: voice, phrase: phrase))),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 2, 10),
            child: Row(children: [
              Picture(phrase.picture),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(talk.my(phrase), style: const TextStyle(fontSize: 16.5, height: 1.45, fontWeight: FontWeight.w700, color: Pal.ink)),
                  Foreign(talk.their(phrase), talk.theirs, style: const TextStyle(fontSize: 16, height: 1.45, fontWeight: FontWeight.w600, color: Pal.teal)),
                ]),
              ),
              Column(children: [
                IconButton(
                  key: Key('say-${phrase.id}'),
                  tooltip: context.t('speak'),
                  onPressed: () => speak(context, voice, talk.their(phrase), talk.theirs),
                  icon: const Icon(Icons.volume_up_rounded, color: Pal.orange),
                ),
                IconButton(
                  key: Key('add-${phrase.id}'),
                  tooltip: context.t('today'),
                  onPressed: () {
                    talk.toggleToday(phrase);
                    if (!listed) tell(context, context.t('added'));
                  },
                  icon: Icon(listed ? Icons.playlist_add_check_circle_rounded : Icons.add_circle_outline_rounded, color: listed ? Pal.teal : const Color(0xFFB08B78)),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

AppBar bar(BuildContext context, String title, {List<Widget>? actions}) => AppBar(
      backgroundColor: Pal.orange,
      foregroundColor: Colors.white,
      titleTextStyle: const TextStyle(fontFamily: 'Cairo', fontFamilyFallback: ['ShotDevanagari', 'ShotBengali', 'ShotEmoji'], fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white),
      title: Text(title),
      actions: actions,
    );
