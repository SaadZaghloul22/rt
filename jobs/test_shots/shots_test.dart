// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ai_jobs/data/cv.dart';
import 'package:ai_jobs/data/job.dart';
import 'package:ai_jobs/main.dart';
import 'package:ai_jobs/screens/job_detail_screen.dart';
import 'package:ai_jobs/services/ai_service.dart';
import 'package:ai_jobs/services/career_ai.dart';
import 'package:ai_jobs/services/jobs_service.dart';
import 'package:ai_jobs/services/world_jobs.dart';
import 'package:ai_jobs/screens/jobs_screen.dart' show JobCard;
import 'package:ai_jobs/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders store screens. The AI answers and remote jobs are fetched LIVE first
/// (CI has internet) — this doubles as a check that the key-less services work
/// from a fresh machine — then replayed into the UI.
Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['400Regular', '600SemiBold', '700Bold', '800ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo_$w.ttf'));
  }
  await cairo.load();
  await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  for (final p in ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf', '/usr/share/fonts/noto/NotoColorEmoji.ttf']) {
    final f = File(p);
    if (f.existsSync()) {
      await (FontLoader('NotoColorEmoji')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
      break;
    }
  }
}

/// Records raw answers from the live backend by task, falling back to canned text.
class Recorder implements AiBackend {
  final AiBackend live;
  final Map<String, String> answers = {};
  final List<String> log = [];
  Recorder(this.live);
  static String task(String prompt) {
    for (final k in ['best job titles', 'Compare this CV', 'Prepare a candidate', 'CV summary', 'cover letter', 'Suggest 10']) {
      if (prompt.contains(k)) return k;
    }
    return 'other';
  }

  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) async {
    final t = task(messages.last['content']!);
    final sw = Stopwatch()..start();
    try {
      final a = await live.complete(messages, json: json);
      log.add('LIVE OK  $t  ${sw.elapsedMilliseconds}ms  ${a.length} chars');
      answers[t] = a;
      return a;
    } catch (e) {
      log.add('LIVE FAIL $t  ${sw.elapsedMilliseconds}ms  $e');
      rethrow;
    }
  }
}

class Replay implements AiBackend {
  final Map<String, String> answers;
  Replay(this.answers);
  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) async =>
      answers[Recorder.task(messages.last['content']!)] ?? '';
}

class FixedJobs extends JobsService {
  final List<Job> jobs;
  FixedJobs(this.jobs);
  @override
  Future<List<Job>> search(String keyword) async => jobs;
}

/// Live index with employers' names swapped for neutral ones: store pictures must not
/// borrow real company names. Titles, places and counts stay as published.
class NeutralNames extends http.BaseClient {
  final http.Client _in = http.Client();
  static const _names = ['شركة تجارية', 'مجموعة مقاولات', 'شركة تقنية', 'مستشفى خاص', 'شركة لوجستية', 'مجموعة فنادق', 'شركة طاقة', 'شركة استشارات'];
  static const _first = ['Senior Accountant', 'Accountant', 'Sales', 'Civil Engineer', 'Nurse', 'HR', 'Driver', 'Mechanical Engineer'];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final r = await _in.send(request);
    if (r.statusCode != 200 || !request.url.path.contains('/api/v1/c/')) return r;
    final d = jsonDecode(utf8.decode(await r.stream.toBytes())) as Map;
    final jobs = (d['jobs'] as List).cast<Map>();
    final top = <Map>[];
    for (final k in _first) {
      for (final j in jobs) {
        final t = '${j['t']}';
        if (!top.contains(j) && t.length < 34 && RegExp('\\b${RegExp.escape(k)}\\b').hasMatch(t)) {
          top.add(j);
          break;
        }
      }
    }
    final all = [...top, ...jobs.where((j) => !top.contains(j))];
    final now = DateTime.now();
    for (final (i, j) in all.indexed) {
      j['c'] = _names[i % _names.length];
      if (i < top.length) j['p'] = now.subtract(Duration(days: i ~/ 3)).toIso8601String().substring(0, 10);
    }
    d['jobs'] = all;
    final body = utf8.encode(jsonEncode(d));
    return http.StreamedResponse(Stream.value(body), 200, headers: {'content-type': 'application/json; charset=utf-8'});
  }
}

class ShotWorld extends WorldJobsService {
  ShotWorld() : super(client: NeutralNames());
  @override
  Future<String> description(Job j) async => 'We are looking for an experienced professional to join our team.\n\n'
      'Responsibilities\n- Prepare monthly reports and financial statements\n- Manage VAT returns\n- Work closely with other departments\n\n'
      'Requirements\n- 3+ years of experience\n- SAP and advanced Excel\n- Good Arabic and English';
}

Cv sample(String lang) => lang == 'ar'
    ? Cv(
        lang: 'ar',
        name: 'أحمد السيد',
        title: 'محاسب أول',
        email: 'ahmed.elsayed@email.com',
        phone: '+966 55 123 4567',
        location: 'الرياض، السعودية',
        experience: [
          Experience(role: 'محاسب أول', company: 'شركة النخبة للتجارة', start: '2021', bullets: [
            'إعداد القوائم المالية الشهرية وفق المعايير الدولية IFRS',
            'إدارة إقرارات ضريبة القيمة المضافة والتعامل مع هيئة الزكاة',
            'تطوير تقارير التكاليف على Excel وتقليل وقت الإقفال الشهري',
          ]),
          Experience(role: 'محاسب', company: 'مؤسسة الأفق', start: '2018', end: '2021', bullets: [
            'تسوية الحسابات البنكية ومتابعة الذمم المدينة والدائنة',
            'إدخال القيود اليومية على نظام SAP',
          ]),
        ],
        education: [Education(degree: 'بكالوريوس تجارة - محاسبة', school: 'جامعة القاهرة', year: '2017')],
        skills: ['IFRS', 'SAP', 'Excel متقدم', 'ضريبة القيمة المضافة', 'التحليل المالي'],
        languages: ['العربية (اللغة الأم)', 'الإنجليزية (جيد جداً)'],
      )
    : Cv(
        lang: 'en',
        name: 'Ahmed Elsayed',
        title: 'Senior Accountant',
        email: 'ahmed.elsayed@email.com',
        phone: '+966 55 123 4567',
        location: 'Riyadh, Saudi Arabia',
        experience: [
          Experience(role: 'Senior Accountant', company: 'Elite Trading Co.', start: '2021', bullets: [
            'Prepare monthly financial statements under IFRS',
            'Manage VAT returns and liaise with ZATCA',
            'Built Excel cost reports that shortened the monthly close',
          ]),
          Experience(role: 'Accountant', company: 'Horizon Est.', start: '2018', end: '2021', bullets: [
            'Reconciled bank accounts and tracked receivables and payables',
            'Posted daily journal entries in SAP',
          ]),
        ],
        education: [Education(degree: 'BCom, Accounting', school: 'Cairo University', year: '2017')],
        skills: ['IFRS', 'SAP', 'Advanced Excel', 'VAT', 'Financial analysis'],
        languages: ['Arabic (native)', 'English (very good)'],
      );

const cannedPlan = {
  'ar': '{"titles_ar":["محاسب أول","محاسب عام","محاسب مالي","مراجع حسابات","محاسب تكاليف","رئيس حسابات"],'
      '"titles_en":["Senior Accountant","General Accountant","Financial Accountant","Internal Auditor","Cost Accountant","Chief Accountant"],'
      '"keywords":["IFRS","VAT","SAP","Financial reporting","Reconciliation","ZATCA"],'
      '"tips":["فعّل ملفك على لينكدإن واكتب المسمى بالإنجليزي كما في الإعلانات","سجّل في منصة جدارات ومنصة قوى للوظائف المحلية","اذكر خبرتك في الزكاة وضريبة القيمة المضافة لأنها مطلوبة بكثرة","تابع مكاتب التوظيف الكبرى في الرياض وجدة"]}',
  'en': '{"titles_ar":["محاسب أول","محاسب عام","محاسب مالي","مراجع حسابات","محاسب تكاليف","رئيس حسابات"],'
      '"titles_en":["Senior Accountant","General Accountant","Financial Accountant","Internal Auditor","Cost Accountant","Chief Accountant"],'
      '"keywords":["IFRS","VAT","SAP","Financial reporting","Reconciliation","ZATCA"],'
      '"tips":["Keep your LinkedIn title in the English wording employers use","Register on Jadarat and Qiwa for local roles","Highlight Zakat and VAT experience: it is in high demand","Follow the large recruitment agencies in Riyadh and Jeddah"]}',
};

void main() {
  const size = Size(412, 915);
  const ratio = 2.625;
  final shotKey = GlobalKey();

  Future<void> settle(WidgetTester t, [int ms = 800]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await settle(t, 500);
    await t.runAsync(() async {
      final ro = shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await ro.toImage(pixelRatio: ratio);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('screenshots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('screenshots', (tester) async {
    HttpOverrides.global = null;
    await initializeDateFormatting('ar');
    await initializeDateFormatting('en');
    await loadFonts();
    tester.view.physicalSize = size * ratio;
    tester.view.devicePixelRatio = ratio;
    addTearDown(tester.view.reset);

    // Live remote jobs.
    var jobs = <Job>[];
    await tester.runAsync(() async {
      try {
        jobs = await JobsService().search('accountant');
        if (jobs.length < 4) jobs = [...jobs, ...await JobsService().search('')];
      } catch (e) {
        debugPrint('LIVE JOBS FAIL $e');
      }
    });
    debugPrint('LIVE JOBS ${jobs.length}');

    // Live world index from jobs.maelumatii.com: the shots also check it end to end.
    // Loaded here (real async); the screens then read it from memory.
    final world = ShotWorld();
    await tester.runAsync(() async {
      final meta = await world.loadMeta();
      final sa = await world.country('SA');
      final desc = await world.description(sa.first);
      debugPrint('WORLD ${meta.total} jobs, ${meta.countries.length} countries; SA ${sa.length}; first desc ${desc.length} chars');
      expect(sa, isNotEmpty);
      expect(desc, isNotEmpty);
    });
    if (jobs.isEmpty) {
      jobs = [
        Job(id: '1', title: 'Senior Accountant', company: 'Finly', location: 'EMEA', url: 'https://jobicy.com', source: 'Jobicy', sourceUrl: 'https://jobicy.com', posted: DateTime.now(), salary: '50k–70k USD', description: 'We are hiring a senior accountant to own month-end close, IFRS reporting and VAT.'),
        Job(id: '2', title: 'Accounts Payable Specialist', company: 'Cloudway', location: 'Remote', url: 'https://remoteok.com', source: 'Remote OK', sourceUrl: 'https://remoteok.com', posted: DateTime.now().subtract(const Duration(days: 2))),
      ];
    }

    for (final lang in ['ar', 'en']) {
      final rec = Recorder(PollinationsBackend(minGap: const Duration(seconds: 4)));
      final live = CareerAi(rec);
      final cv = sample(lang);
      final job = jobs.first;
      await tester.runAsync(() async {
        Future<void> tryIt(Future<Object?> Function() f) async {
          try {
            await f();
          } catch (_) {}
        }

        await tryIt(() => live.searchPlan(cv.title, 'Saudi Arabia', lang, cv: cv));
        await tryIt(() => live.summary(cv));
        await tryIt(() => live.match(cv, CareerAi.jobText(job), lang));
        await tryIt(() => live.interview(cv.title, lang));
      });
      for (final l in rec.log) {
        debugPrint('[$lang] $l');
      }
      rec.answers.forEach((k, v) => debugPrint('[$lang] ANSWER $k: ${v.length > 600 ? v.substring(0, 600) : v}'));
      final answers = {
        'best job titles': cannedPlan[lang]!,
        'CV summary': lang == 'ar'
            ? 'محاسب أول بخبرة تزيد عن 6 سنوات في إعداد القوائم المالية وفق IFRS وإدارة ضريبة القيمة المضافة في السوق السعودي. متمكن من SAP وExcel المتقدم، وأسهمت تقاريري في تسريع الإقفال الشهري.'
            : 'Senior accountant with 6+ years in IFRS financial reporting and VAT compliance in the Saudi market. Skilled in SAP and advanced Excel, with reports that shortened the monthly close.',
        'Compare this CV': lang == 'ar'
            ? '{"score":78,"strengths":["خبرة مباشرة في IFRS","إتقان SAP وExcel"],"gaps":["لا توجد شهادة مهنية مثل SOCPA أو CMA"],"advice":"أبرز إنجازاتك بالأرقام وأضف أي دورات مهنية."}'
            : '{"score":78,"strengths":["Direct IFRS experience","Strong SAP and Excel"],"gaps":["No professional certificate such as SOCPA or CMA"],"advice":"Quantify your achievements and add any professional courses."}',
        'Prepare a candidate': lang == 'ar'
            ? '{"items":[{"q":"حدثنا عن نفسك","a":"أنا محاسب أول بخبرة 6 سنوات..."},{"q":"كيف تتعامل مع ضغط الإقفال الشهري؟","a":"أخطط مبكراً وأوزع المهام..."}]}'
            : '{"items":[{"q":"Tell us about yourself","a":"I am a senior accountant with 6 years..."},{"q":"How do you handle month-end pressure?","a":"I plan early and split tasks..."}]}',
        ...rec.answers,
      };

      SharedPreferences.setMockInitialValues({'lang': lang, 'theme': 1, 'country': 'SA'});
      final app = AppState(await SharedPreferences.getInstance());
      await tester.pumpWidget(RepaintBoundary(
        key: shotKey,
        child: JobsRoot(app: app, ai: CareerAi(Replay(answers)), jobs: FixedJobs(jobs), world: world),
      ));
      await settle(tester, 1200);
      await shot(tester, '${lang}_00_empty');
      app.replaceCv(cv);
      await tester.enterText(find.byKey(const Key('target')), cv.title);
      await tester.tap(find.byKey(const Key('plan')));
      await settle(tester, 1500);
      await shot(tester, '${lang}_01_search');
      await tester.drag(find.byType(ListView).first, const Offset(0, -620));
      await settle(tester);
      await shot(tester, '${lang}_02_plan');

      final shell = tester.state<HomeShellState>(find.byType(HomeShell));
      shell.go(1);
      await settle(tester, 4000);
      expect(find.byType(JobCard), findsWidgets);
      await shot(tester, '${lang}_03_jobs');
      await tester.tap(find.byType(JobCard).first);
      await settle(tester, 4000);
      expect(find.byKey(const Key('job-desc')), findsOneWidget);
      await shot(tester, '${lang}_03b_job');
      await tester.tap(find.text(lang == 'ar' ? 'مدى توافقي' : 'My match'));
      await settle(tester, 1500);
      await tester.drag(find.byType(ListView).last, const Offset(0, -330));
      await settle(tester);
      await shot(tester, '${lang}_04_match');
      Navigator.of(tester.element(find.byType(JobDetailScreen))).pop();
      await settle(tester);

      shell.go(2);
      await settle(tester);
      app.cv.summary = '';
      await tester.tap(find.byKey(const Key('ai-summary')));
      await settle(tester, 1500);
      await shot(tester, '${lang}_05_cv');
      await tester.drag(find.byType(ListView).at(0), const Offset(0, -2600));
      await settle(tester);
      await shot(tester, '${lang}_06_cv_export');

      shell.go(3);
      await settle(tester);
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await settle(tester);
      await tester.tap(find.text(lang == 'ar' ? 'جهّز الأسئلة' : 'Prepare questions'));
      await settle(tester, 1500);
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await settle(tester);
      await shot(tester, '${lang}_07_interview');

      app.setTheme(2);
      shell.go(0);
      await settle(tester);
      await tester.drag(find.byType(ListView).first, const Offset(0, 2000));
      await settle(tester);
      await shot(tester, '${lang}_08_dark');
      await tester.pumpWidget(const SizedBox());
      await settle(tester);
    }
  }, timeout: const Timeout(Duration(minutes: 20)));
}
