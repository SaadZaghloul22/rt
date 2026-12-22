import 'dart:math';

import 'package:flutter/material.dart';

import '../data/bank.dart';
import '../data/glossary.dart';
import '../data/study.dart';
import '../kit/kit.dart';
import '../services/voice.dart';
import 'civics_screen.dart';
import 'common.dart';
import 'exam_screen.dart';
import 'practice_screen.dart';
import 'sources_screen.dart';
import 'words_screen.dart';

const _icons = {
  'state': Icons.account_balance_rounded, 'votes': Icons.how_to_vote_rounded, 'rights': Icons.balance_rounded, 'history': Icons.menu_book_rounded, //
  'ddr': Icons.fence_rounded, 'europe': Icons.public_rounded, 'life': Icons.family_restroom_rounded, 'land': Icons.location_on_rounded,
  'a': Icons.account_balance_rounded, 'h': Icons.menu_book_rounded, 's': Icons.flag_rounded,
};

class HomeScreen extends StatelessWidget {
  final Study study;
  final Voice voice;
  const HomeScreen({super.key, required this.study, required this.voice});

  void _go(BuildContext context, Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  void _practice(BuildContext context, String title, List<Question> questions) => _go(context, PracticeScreen(study: study, voice: voice, title: title, questions: questions));
  void _cards(BuildContext context, String title, List<Civic> questions) => _go(context, CivicsScreen(study: study, voice: voice, title: title, questions: questions));

  Future<void> _land(BuildContext context) async {
    final code = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: Text('في أي ولاية تسكن؟ في الامتحان 3 أسئلة عن ولايتك.', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, height: 1.5, fontWeight: FontWeight.w800, color: Pal.ink)),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final e in study.bank.states.entries)
                ListTile(
                  key: Key('land-${e.key}'),
                  title: Text(e.value.$2, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700)),
                  subtitle: Text(e.value.$1, style: const TextStyle(fontSize: 14)),
                  trailing: study.land == e.key ? const Icon(Icons.check_circle_rounded, color: Pal.green) : null,
                  onTap: () => Navigator.pop(c, e.key),
                ),
            ]),
          ),
        ]),
      ),
    );
    if (code != null) study.choose(land: code);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: study,
        builder: (context, _) => Scaffold(
          backgroundColor: Pal.paper,
          body: ListView(padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom), children: [
            _top(context),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: RateCard()),
            ...study.german ? _germany(context) : _america(context),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextButton(
                key: const Key('sources'),
                onPressed: () => _go(context, SourcesScreen(stand: study.bank.stand)),
                child: const Text('تطبيق خاص للتدريب، غير تابع لأي جهة حكومية.\nالمصادر الرسمية للأسئلة', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.7, fontWeight: FontWeight.w600, color: Pal.arabic, decoration: TextDecoration.underline)),
              ),
            ),
          ]),
        ),
      );

  Widget _top(BuildContext context) {
    final (known, all) = study.progress(study.german ? 'de' : 'us');
    final started = known > 0 || (study.german ? study.germanMistakes : study.usMistakes).isNotEmpty;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      child: ColoredBox(
        color: Pal.navy,
        child: CustomPaint(
          painter: const Guilloche(),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(18, MediaQuery.paddingOf(context).top + 6, 18, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Expanded(child: Text('امتحان الجنسية', style: TextStyle(fontSize: 26, height: 1.5, fontWeight: FontWeight.w800, color: Colors.white))),
                IconButton(
                  key: const Key('settings'),
                  tooltip: 'الإعدادات',
                  onPressed: () => showKitSettings(context, about: 'أسئلة امتحان الجنسية في ألمانيا وأمريكا بترجمة عربية وشرح. تطبيق خاص غير تابع لأي جهة حكومية.'),
                  icon: const Icon(Icons.settings_rounded, color: Colors.white),
                ),
              ]),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: Pal.deep, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [_side(true, 'ألمانيا'), const SizedBox(width: 4), _side(false, 'أمريكا')]),
              ),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '$known', style: const TextStyle(fontSize: 40, height: 1.2, color: Pal.gold)),
                        TextSpan(text: '  من $all'),
                      ]),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(study.german ? 'سؤالًا تعرف إجابته' : 'سؤالًا تعرف إجابته بالإنجليزية', style: const TextStyle(fontSize: 15, height: 1.5, color: Color(0xFFC9D3E3))),
                  ]),
                ),
                SizedBox(
                  width: 74,
                  height: 74,
                  child: Stack(fit: StackFit.expand, children: [
                    CircularProgressIndicator(value: all == 0 ? 0 : known / all, strokeWidth: 8, strokeCap: StrokeCap.round, color: Pal.gold, backgroundColor: const Color(0xFF2A4167)),
                    Center(child: Text('${all == 0 ? 0 : known * 100 ~/ all}%', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white))),
                  ]),
                ),
              ]),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('start'),
                style: filled(Pal.gold, Pal.deep),
                onPressed: () => study.german ? _practice(context, 'تدريب', study.germanQueue('de').take(20).toList()) : _cards(context, 'بطاقات', study.usQueue('us').take(20).toList()),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(started ? 'أكمل التدريب' : 'ابدأ التدريب'),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _side(bool german, String name) {
    final on = study.german == german;
    return Expanded(
      child: Material(
        color: on ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          key: Key(german ? 'germany' : 'america'),
          borderRadius: BorderRadius.circular(13),
          onTap: () => study.choose(german: german),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flag(german),
              const SizedBox(width: 10),
              Text(name, style: TextStyle(fontSize: 17, height: 1.4, fontWeight: FontWeight.w800, color: on ? Pal.navy : Colors.white)),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _germany(BuildContext context) {
    final wrong = study.germanMistakes, last = study.lastRun(true), land = study.land;
    return [
      _pair(
        _tile(
          const Key('exam'),
          Icons.assignment_turned_in_rounded,
          'امتحان تجريبي',
          last == null ? '33 سؤالًا في 60 دقيقة' : 'آخر نتيجة: ${last.right} من ${last.asked}',
          () async {
            if (study.land == null) await _land(context);
            if (study.land != null && context.mounted) _go(context, ExamScreen(study: study, voice: voice));
          },
        ),
        _tile(const Key('mistakes'), Icons.replay_rounded, 'أخطائي', wrong.isEmpty ? 'لا توجد أخطاء محفوظة' : 'أسئلة محفوظة: ${wrong.length}', wrong.isEmpty ? null : () => _practice(context, 'أخطائي', wrong)),
      ),
      _stamps(['land', ...germanTopics]),
      _heading('تدرّب حسب الموضوع'),
      _topic(context, 'land', land == null ? 'أسئلة ولايتي' : 'أسئلة ${study.bank.states[land]!.$2}', () => land == null ? _land(context) : _practice(context, study.bank.states[land]!.$2, study.germanQueue('land')),
          trailing: land == null ? null : TextButton(key: const Key('land'), onPressed: () => _land(context), child: const Text('غيّر', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)))),
      for (final t in germanTopics) _topic(context, t, topicNames[t]!, () => _practice(context, topicNames[t]!, study.germanQueue(t))),
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Sheet(
          key: const Key('words'),
          color: Pal.goldBack,
          onTap: () => _go(context, WordsScreen(voice: voice)),
          child: Row(children: [
            const Icon(Icons.translate_rounded, color: Color(0xFFA97B16)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('كلمات الامتحان', style: TextStyle(fontSize: 16.5, height: 1.5, fontWeight: FontWeight.w800, color: Pal.ink)),
                Text('${glossary.length} كلمة ألمانية تتكرر في الأسئلة، بالصوت', style: const TextStyle(fontSize: 14, height: 1.5, color: Pal.soft)),
              ]),
            ),
          ]),
        ),
      ),
    ];
  }

  List<Widget> _america(BuildContext context) {
    final wrong = study.usMistakes, last = study.lastRun(false);
    return [
      _pair(
        _tile(const Key('exam'), Icons.record_voice_over_rounded, 'مقابلة تجريبية', last == null ? 'حتى ${study.interviewSize} سؤالًا، والنجاح بـ ${study.interviewPass}' : 'آخر نتيجة: ${last.right} من ${last.asked}',
            () => _go(context, CivicsScreen(study: study, voice: voice, title: 'مقابلة تجريبية', questions: study.interview(Random()), interview: true))),
        _tile(const Key('mistakes'), Icons.replay_rounded, 'للمراجعة', wrong.isEmpty ? 'لا توجد أسئلة محفوظة' : 'أسئلة محفوظة: ${wrong.length}', wrong.isEmpty ? null : () => _cards(context, 'للمراجعة', wrong)),
      ),
      _stamps(usGroups),
      _heading('تدرّب حسب الموضوع'),
      for (final t in usGroups) _topic(context, t, topicNames[t]!, () => _cards(context, topicNames[t]!, study.usQueue(t))),
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            key: const Key('senior'),
            activeTrackColor: Pal.arabic,
            secondary: const Icon(Icons.star_rounded, color: Pal.gold, size: 28),
            title: const Text('القائمة القصيرة (20 سؤالًا)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Pal.ink)),
            subtitle: const Text('لمن عمره 65 سنة أو أكثر ومعه الإقامة الدائمة منذ 20 سنة', style: TextStyle(fontSize: 13.5, height: 1.5)),
            value: study.senior,
            onChanged: (v) => study.choose(senior: v),
          ),
        ),
      ),
    ];
  }

  Widget _heading(String t) => Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 10), child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Pal.ink)));

  Widget _pair(Widget a, Widget b) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
        child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)])),
      );

  Widget _tile(Key key, IconData icon, String title, String note, VoidCallback? onTap) => Opacity(
        opacity: onTap == null ? .55 : 1,
        child: Sheet(
          key: key,
          padding: const EdgeInsets.all(14),
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 30, color: Pal.arabic),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontSize: 16.5, height: 1.4, fontWeight: FontWeight.w800, color: Pal.ink)),
            Text(note, style: const TextStyle(fontSize: 13.5, height: 1.5, color: Pal.soft)),
          ]),
        ),
      );

  /// The passport page: one stamp for every finished topic.
  Widget _stamps(List<String> topics) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: ColoredBox(
            color: Colors.white,
            child: CustomPaint(
              painter: const Guilloche(color: Color(0x1F1F6584)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                child: Column(children: [
                  const Text('جوازك: ختم لكل موضوع تجيب عن كل أسئلته صح', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w700, color: Pal.soft)),
                  const SizedBox(height: 12),
                  Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 12, children: [
                    for (final (i, t) in topics.indexed)
                      Stamp(stampNames[t]!, day: study.stamps[t], color: const [Pal.green, Pal.red, Pal.arabic, Color(0xFF7A4B9A)][i % 4], angle: const [-.14, .08, -.05, .12][i % 4], size: 70, round: i % 3 == 1),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _topic(BuildContext context, String topic, String name, VoidCallback onTap, {Widget? trailing}) {
    final (known, all) = study.progress(topic);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      child: Sheet(
        key: Key('topic-$topic'),
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12),
        onTap: onTap,
        child: Row(children: [
          Icon(_icons[topic], color: Pal.navy, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(name, style: const TextStyle(fontSize: 16.5, height: 1.45, fontWeight: FontWeight.w800, color: Pal.ink)),
              const SizedBox(height: 6),
              if (all == 0)
                const Text('اختر ولايتك أولًا', style: TextStyle(fontSize: 13.5, height: 1.4, color: Pal.soft))
              else
                ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: known / all, minHeight: 7, color: Pal.green, backgroundColor: const Color(0xFFE3E7EE))),
            ]),
          ),
          const SizedBox(width: 12),
          ?trailing,
          if (all > 0) Text('$known/$all', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Pal.soft)),
        ]),
      ),
    );
  }
}
