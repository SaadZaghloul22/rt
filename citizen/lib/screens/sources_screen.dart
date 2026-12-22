import 'package:flutter/material.dart';

import '../kit/kit.dart';
import 'civics_screen.dart';
import 'common.dart';

const bamfPage = 'https://www.bamf.de/DE/Themen/Integration/ZugewanderteTeilnehmende/Einbuergerung/einbuergerung-node.html';
const bamfTestCentre = 'https://www.bamf.de/DE/Themen/Integration/ZugewanderteTeilnehmende/OnlineTestcenter/online-testcenter-node.html';
const uscisQuestions = 'https://www.uscis.gov/sites/default/files/document/questions-and-answers/2025-Civics-Test-128-Questions-and-Answers.pdf';

/// Where the questions come from, and what this app is not.
class SourcesScreen extends StatelessWidget {
  final String stand;
  const SourcesScreen({super.key, required this.stand});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Pal.paper,
        appBar: bar('المصادر وتنبيه مهم'),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 28), children: [
          Sheet(
            color: Pal.goldBack,
            child: _text('هذا تطبيق خاص للتدريب. لا يمثل أي جهة حكومية في ألمانيا أو أمريكا، وليس تابعًا لها، ولا يقدم طلبات الجنسية ولا يحجز مواعيد الامتحان.', bold: true),
          ),
          const SizedBox(height: 14),
          _title('ألمانيا'),
          Sheet(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _text('نصوص الأسئلة من الكتيب الرسمي للمكتب الاتحادي للهجرة واللاجئين (BAMF)، نسخة $stand. الترجمة العربية والشرح من عمل التطبيق وليست رسمية.'),
              _text('الأسئلة التي تعتمد على صورة غير موجودة هنا: 11 سؤالًا من الأسئلة العامة (أرقامها 21 و55 و70 و130 و176 و181 و187 و209 و216 و226 و235)، وسؤالان من كل ولاية: الشعار وموقع الولاية على الخريطة. تدرّب عليها في الموقع الرسمي المجاني.'),
              _link('مركز الاختبار المجاني في موقع BAMF', bamfTestCentre),
              _link('صفحة امتحان الجنسية في موقع BAMF', bamfPage),
            ]),
          ),
          const SizedBox(height: 14),
          _title('أمريكا'),
          Sheet(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _text('الأسئلة والإجابات من قائمة USCIS الرسمية، نسخة 2025 (128 سؤالًا)، وهي لمن قدّم طلب N-400 في 20 أكتوبر 2025 أو بعده. من قدّم قبل ذلك يُختبر من نسخة 2008.'),
              _text('الموظف يسأل حتى 20 سؤالًا، والنجاح بـ 12 إجابة صحيحة. لمن عمره 65 سنة أو أكثر ومعه الإقامة الدائمة منذ 20 سنة قائمة قصيرة من 20 سؤالًا (بجانبها نجمة)، يُسأل منها 10 وينجح بـ 6.'),
              _text('الترجمة العربية من عمل التطبيق وليست رسمية.'),
              _link('قائمة الأسئلة الرسمية (PDF)', uscisQuestions),
              _link('الأسماء والتحديثات الأخيرة في موقع USCIS', uscisUpdates),
            ]),
          ),
        ]),
      );

  Widget _title(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Pal.ink)));

  Widget _text(String t, {bool bold = false}) =>
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: TextStyle(fontSize: 15.5, height: 1.7, fontWeight: bold ? FontWeight.w700 : FontWeight.w500, color: Pal.ink)));

  Widget _link(String t, String url) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(onPressed: () => openUrl(url), icon: const Icon(Icons.open_in_new_rounded, size: 19), label: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
      );
}
