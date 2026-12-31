import 'dart:math';

import '../core/say.dart';
import 'lamps.dart';

/// One question: name the lamp, or decide what to do when it lights up on the road.
class ExamQuestion {
  final Lamp lamp;
  final bool askAction;
  final List<String> options;
  const ExamQuestion(this.lamp, this.askAction, this.options);

  String get prompt => askAction ? say('نوّرت وإنت ماشي. تعمل إيه؟', 'أضاءت وأنت تقود. ماذا تفعل؟') : say('اللمبة دي بتاعة إيه؟', 'ما معنى هذه اللمبة؟');
  String get answer => askAction ? lamp.urgency.label : lamp.name;
}

List<ExamQuestion> makeExam(Random rnd, {int length = 10}) {
  final picked = ([...lamps]..shuffle(rnd)).take(length).toList();
  return [
    for (final (i, lamp) in picked.indexed)
      if (i.isOdd)
        ExamQuestion(lamp, true, [for (final u in Urgency.values) u.label])
      else
        ExamQuestion(
          lamp,
          false,
          ([lamp.name, ...(lamps.where((l) => l.id != lamp.id).map((l) => l.name).toList()..shuffle(rnd)).take(3)])..shuffle(rnd),
        ),
  ];
}
