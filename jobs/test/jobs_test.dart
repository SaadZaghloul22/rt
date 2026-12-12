import 'dart:io';
import 'dart:typed_data';

import 'dart:convert';

import 'package:ai_jobs/data/cv.dart';
import 'package:ai_jobs/data/terms.dart';
import 'package:ai_jobs/services/world_jobs.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ai_jobs/data/job.dart';
import 'package:ai_jobs/data/sites.dart';
import 'package:ai_jobs/main.dart';
import 'package:ai_jobs/services/ai_service.dart';
import 'package:ai_jobs/services/career_ai.dart';
import 'package:ai_jobs/services/jobs_service.dart';
import 'package:ai_jobs/services/job_alerts.dart';
import 'package:ai_jobs/services/pdf_cv.dart';
import 'package:ai_jobs/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeBackend implements AiBackend {
  final List<String> answers;
  final prompts = <String>[];
  FakeBackend(this.answers);
  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) async {
    prompts.add(messages.last['content']!);
    return answers.isEmpty ? '' : answers.removeAt(0);
  }
}

class FailingBackend implements AiBackend {
  @override
  Future<String> complete(List<Map<String, String>> messages, {bool json = false}) async => throw AiException(busy: true);
}

class FakeJobs extends JobsService {
  final List<Job> jobs;
  FakeJobs(this.jobs);
  @override
  Future<List<Job>> search(String keyword) async =>
      keyword.trim().isEmpty ? jobs : jobs.where((j) => JobsService.matches(j, keyword)).toList();
}

class FakeWorld extends WorldJobsService {
  final List<Job> jobs;
  FakeWorld(this.jobs);
  @override
  Future<WorldMeta> loadMeta({bool force = false}) async => const WorldMeta(total: 2, countries: {'SA': 2, 'AE': 1});
  @override
  Future<List<Job>> country(String cc, {bool force = false}) async => jobs;
  @override
  List<Job>? cached(String cc) => jobs;
  @override
  Future<String> description(Job j) async => 'Full description for ${j.title}';
}

Job wj(String id, String title, String company, {String cc = 'SA', String cat = 'other', String loc = 'Riyadh'}) => Job(
      id: '${Job.worldPrefix}$id',
      title: title,
      company: company,
      url: 'https://jobs.example/$id',
      source: 'gh',
      sourceUrl: '',
      location: loc,
      country: cc,
      category: cat,
      type: 'F',
      posted: DateTime.now(),
      hay: buildHay(title, company, loc, cat, cc),
    );

ByteData font(String name) => ByteData.sublistView(Uint8List.fromList(File('assets/fonts/$name').readAsBytesSync()));

Cv sampleCv({String lang = 'ar', int exp = 2}) => Cv(
      lang: lang,
      name: lang == 'ar' ? 'سعد زغلول' : 'Saad Zaghloul',
      title: lang == 'ar' ? 'محاسب أول' : 'Senior Accountant',
      email: 'saad@example.com',
      phone: '+966 55 000 0000',
      location: lang == 'ar' ? 'الرياض، السعودية' : 'Riyadh, Saudi Arabia',
      summary: lang == 'ar'
          ? 'محاسب بخبرة ست سنوات في إعداد القوائم المالية والتسويات البنكية وضريبة القيمة المضافة في شركات التجزئة.'
          : 'Accountant with six years of experience in financial statements, bank reconciliations and VAT in retail.',
      experience: [
        for (var i = 0; i < exp; i++)
          Experience(
            role: lang == 'ar' ? 'محاسب' : 'Accountant',
            company: 'Company $i',
            start: '${2015 + i}',
            end: i == exp - 1 ? '' : '${2016 + i}',
            bullets: [
              lang == 'ar' ? 'إعداد القوائم المالية الشهرية والربع سنوية' : 'Prepared monthly and quarterly financial statements',
              lang == 'ar' ? 'تسوية الحسابات البنكية وتقليل الفروقات' : 'Reconciled bank accounts and reduced variances',
              lang == 'ar' ? 'تقديم إقرارات ضريبة القيمة المضافة في موعدها' : 'Filed VAT returns on time',
            ],
          ),
      ],
      education: [Education(degree: lang == 'ar' ? 'بكالوريوس محاسبة' : 'BSc Accounting', school: 'Cairo University', year: '2014')],
      skills: ['Excel', 'SAP', 'IFRS', 'VAT'],
      languages: [lang == 'ar' ? 'العربية' : 'Arabic', lang == 'ar' ? 'الإنجليزية' : 'English'],
    );

void main() {
  group('extractJson', () {
    test('plain, fenced and wrapped', () {
      expect(extractJson('{"a":1}'), {'a': 1});
      expect(extractJson('Here you go:\n```json\n{"skills": ["Excel", "SAP"]}\n```'), {
        'skills': ['Excel', 'SAP']
      });
      expect(extractJson('Sure! {"score": 80, "note": "has } brace"} hope it helps'), {'score': 80, 'note': 'has } brace'});
      expect(extractJson('list: ["a", "b"] end'), ['a', 'b']);
      expect(extractJson('no json here'), isNull);
    });

    test('jsonStrings cleans bullets and markdown', () {
      expect(jsonStrings(['- **Excel**', '2) SAP', '  ', '• IFRS']), ['Excel', 'SAP', 'IFRS']);
      expect(jsonStrings('1. one\n2. two'), ['one', 'two']);
      expect(jsonStrings([
        {'q': 'x'}
      ]), ['x']);
    });
  });

  group('Cv', () {
    test('round trip and completeness', () {
      final cv = sampleCv();
      final back = Cv.fromJson(cv.toJson());
      expect(back.toJson(), cv.toJson());
      expect(cv.completeness, 100);
      expect(Cv().completeness, 0);
      expect(Cv().isEmpty, isTrue);
      expect(cv.toPlainText(), contains('Skills: Excel, SAP, IFRS, VAT'));
    });

    test('tolerates odd JSON from the model', () {
      final cv = Cv.fromJson({
        'lang': 'en',
        'name': 'A',
        'skills': 'Excel, SAP، IFRS',
        'experience': [
          {'role': 'R', 'bullets': 'one'},
          'junk'
        ],
        'education': null,
      });
      expect(cv.skills, ['Excel', 'SAP', 'IFRS']);
      expect(cv.experience.single.bullets, ['one']);
      expect(cv.education, isEmpty);
    });
  });

  group('job sites', () {
    final sa = countryByCode('SA');
    final ae = countryByCode('AE');
    String url(String id, String q, Country c) => jobSites.firstWhere((s) => s.id == id).build(q, c);
    test('links', () {
      expect(url('bayt', 'Senior Accountant', sa), 'https://www.bayt.com/en/saudi-arabia/jobs/senior-accountant-jobs/');
      expect(url('bayt', 'محاسب', ae), 'https://www.bayt.com/ar/uae/jobs/محاسب-jobs/');
      expect(url('naukrigulf', 'Civil Engineer', ae), 'https://www.naukrigulf.com/civil-engineer-jobs-in-uae');
      expect(url('indeed', 'sales rep', sa), 'https://sa.indeed.com/jobs?q=sales+rep');
      expect(url('linkedin', 'HR', ae), 'https://www.linkedin.com/jobs/search/?keywords=HR&location=United+Arab+Emirates');
      expect(jobSites.firstWhere((s) => s.id == 'jadarat').available(ae), isFalse);
      expect(jobSites.firstWhere((s) => s.id == 'indeed').available(countryByCode('JO')), isFalse);
    });
  });

  group('feeds', () {
    test('jobicy', () {
      final jobs = JobsService.parseJobicy({
        'jobs': [
          {
            'id': 7,
            'url': 'https://jobicy.com/jobs/7',
            'jobTitle': 'Senior Accountant &amp; Analyst',
            'companyName': 'Acme',
            'jobIndustry': ['Accounting &amp; Finance'],
            'jobType': ['full-time'],
            'jobGeo': 'EMEA',
            'jobLevel': 'Senior',
            'jobDescription': '<p>Hello<br>world</p><ul><li>One</li><li>Two</li></ul>',
            'pubDate': '2026-11-20 10:00:00',
            'annualSalaryMin': 50000,
            'annualSalaryMax': 70000,
            'salaryCurrency': 'USD',
          },
          {'id': 8},
        ]
      });
      expect(jobs, hasLength(1));
      final j = jobs.single;
      expect(j.title, 'Senior Accountant & Analyst');
      expect(j.tags, ['Accounting & Finance', 'Senior']);
      expect(j.salary, '50k–70k USD');
      expect(j.posted, DateTime(2026, 11, 20, 10));
      expect(j.plainDescription, 'Hello\nworld\n\n• One\n• Two');
    });

    test('remote ok skips the legal notice', () {
      final jobs = JobsService.parseRemoteOk([
        {'legal': 'API Terms'},
        {'id': '1', 'position': 'Designer', 'company': 'Co', 'url': 'https://remoteok.com/1', 'tags': ['design'], 'date': '2026-11-01T00:00:00+00:00'},
      ]);
      expect(jobs.single.title, 'Designer');
      expect(jobs.single.location, 'Remote');
      expect(jobs.single.source, 'Remote OK');
    });

    test('arbeitnow keeps remote only', () {
      final jobs = JobsService.parseArbeitnow({
        'data': [
          {'slug': 'a', 'title': 'Dev', 'company_name': 'X', 'remote': true, 'url': 'https://arbeitnow.com/a', 'created_at': 1763000000},
          {'slug': 'b', 'title': 'Dev', 'company_name': 'Y', 'remote': false, 'url': 'https://arbeitnow.com/b'},
        ]
      });
      expect(jobs.single.company, 'X');
      expect(jobs.single.posted, isNotNull);
    });

    test('matches every word', () {
      const j = Job(id: '1', title: 'Senior Accountant', company: 'Acme', url: 'u', source: 's', sourceUrl: 's', tags: ['Finance']);
      expect(JobsService.matches(j, 'senior accountant'), isTrue);
      expect(JobsService.matches(j, 'accountant finance'), isTrue);
      expect(JobsService.matches(j, 'accountant designer'), isFalse);
    });
  });

  group('career ai', () {
    test('search plan parses fenced JSON', () async {
      final ai = CareerAi(FakeBackend([
        '```json\n{"titles_ar":["محاسب","محاسب أول"],"titles_en":["Accountant","Senior Accountant"],"keywords":["IFRS"],"tips":["- حدّث ملفك"]}\n```'
      ]));
      final p = await ai.searchPlan('محاسب', 'Saudi Arabia', 'ar');
      expect(p.titlesAr, ['محاسب', 'محاسب أول']);
      expect(p.titlesEn.last, 'Senior Accountant');
      expect(p.tips, ['حدّث ملفك']);
    });

    test('match tolerates a string score', () async {
      final ai = CareerAi(FakeBackend(['{"score":"85%","strengths":["Excel"],"gaps":[],"advice":"**Apply**"}']));
      final m = await ai.match(sampleCv(), 'Accountant needed', 'ar');
      expect(m.score, 85);
      expect(m.advice, 'Apply');
    });

    test('translate keeps contacts and sets language', () async {
      final ai = CareerAi(FakeBackend([
        '{"lang":"ar","name":"Saad","title":"Accountant","email":"wrong@x","phone":"0","summary":"S","experience":[],"education":[],"skills":["Excel"],"languages":[]}'
      ]));
      final src = sampleCv(lang: 'ar');
      final t = await ai.translate(src, 'en');
      expect(t.lang, 'en');
      expect(t.email, src.email);
      expect(t.phone, src.phone);
      expect(t.title, 'Accountant');
    });

    test('interview needs items', () async {
      final ai = CareerAi(FakeBackend(['{"items":[{"q":"Why us?","a":"Because."},{"question":"Notice?","answer":"One month."}]}']));
      final qa = await ai.interview('Accountant', 'en');
      expect(qa.map((e) => e.q), ['Why us?', 'Notice?']);
      expect(() => CareerAi(FakeBackend(['nothing'])).interview('x', 'en'), throwsA(isA<AiException>()));
    });

    test('bullets fall back to lines', () async {
      final ai = CareerAi(FakeBackend(['- Led the close\n- Cut errors by [X%]']));
      final b = await ai.improveBullets(Experience(role: 'Accountant'), 'en', 'Accountant');
      expect(b, ['Led the close', 'Cut errors by [X%]']);
    });
  });

  group('pdf', () {
    for (final lang in ['ar', 'en']) {
      for (var t = 0; t < templateCount; t++) {
        test('$lang template $t, long CV spans pages', () async {
          final cv = sampleCv(lang: lang, exp: 14)..template = t;
          final bytes = await buildCvPdf(cv, regular: font('Cairo_400Regular.ttf'), bold: font('Cairo_700Bold.ttf'));
          expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
          expect(bytes.length, greaterThan(5000));
          File('build/test-cv-$lang-$t.pdf')
            ..createSync(recursive: true)
            ..writeAsBytesSync(bytes);
        });
      }
    }
    test('empty CV still renders', () async {
      final bytes = await buildCvPdf(Cv(), regular: font('Cairo_400Regular.ttf'), bold: font('Cairo_700Bold.ttf'));
      expect(bytes, isNotEmpty);
    });
  });

  group('world index', () {
    test('crc32 matches Python zlib.crc32', () {
      expect(crc32(utf8.encode('hello')), 907060870);
      expect(crc32(utf8.encode('fursa-gh-namaa-8866688002')), crc32(utf8.encode('fursa-gh-namaa-8866688002')));
    });

    test('parses a country file', () {
      final body = jsonEncode({
        'n': 3,
        'total': 2,
        'jobs': [
          {'i': 'gh-acme-1', 't': 'Senior Accountant', 'c': 'Acme', 'l': 'Riyadh', 'y': 'F', 'p': '2026-12-10', 'u': 'https://boards.greenhouse.io/acme/jobs/1', 'g': 'finance', 's': 'gh', 'b': 'acme', 'x': '1'},
          {'i': 'fursa-x', 't': 'مهندس مدني', 'c': 'شركة', 'l': 'جدة', 'p': '2026-12-11', 'u': 'https://jobs.maelumatii.com/jobs/x', 'a': 'https://apply.example/x', 'g': 'engineering', 's': 'fursa', 'd': 1, 'r': 1},
          {'i': 'bad', 't': '', 'u': 'https://x'},
        ]
      });
      final jobs = WorldJobsService.parseShard(body, 'SA');
      expect(jobs.length, 2);
      expect(jobs.first.id, 'w:gh-acme-1');
      expect(jobs.first.board, 'acme');
      expect(jobs.first.boardJobId, '1');
      expect(jobs.first.descIn, '');
      expect(jobs.last.descIn, 'SA');
      expect(jobs.last.remote, isTrue);
      expect(jobs.last.isSite, isTrue);
      expect(jobs.last.applyUrl, 'https://apply.example/x');
      expect(jobs.first.applyUrl, 'https://boards.greenhouse.io/acme/jobs/1');
      expect(jobs.first.hay, contains('saudi'));
      expect(jobs.first.hay, contains('السعوديه'));
    });

    test('Arabic queries find English ads; short words are whole words', () {
      final all = [
        wj('1', 'Senior Accountant', 'Acme', cat: 'finance'),
        wj('2', 'Registered Nurse', 'Clinic', cat: 'healthcare'),
        wj('3', 'Sales Manager', 'Shop', cat: 'sales'),
        wj('4', 'Three Point Lead', 'Co'),
        wj('5', 'HR Generalist', 'People', cat: 'hr', cc: 'AE', loc: 'Dubai'),
      ];
      List<String> ids(String q) => WorldJobsService.search(all, query: q).jobs.map((j) => j.id.substring(2)).toList();
      expect(ids('محاسب'), ['1']);
      expect(ids('ممرضة'), ['2']);
      expect(ids('مدير مبيعات'), ['3']);
      expect(ids('hr'), ['5']);
      expect(ids('Dubai hr'), ['5']);
      expect(ids('الإمارات'), ['5']);
      final near = WorldJobsService.search(all, query: 'Senior Accountant Cairo');
      expect(near.exact, isFalse);
      expect(near.jobs.first.id, 'w:1');
      expect(WorldJobsService.search(all, category: 'sales').jobs.single.id, 'w:3');
    });

    test('descriptions come from the bucket files', () async {
      final raw = 'fursa-x';
      final b = crc32(utf8.encode(raw)) % 3;
      final client = MockClient((r) async {
        if (r.url.path.endsWith('/c/SA.json')) {
          return http.Response.bytes(utf8.encode(jsonEncode({'n': 3, 'jobs': [{'i': raw, 't': 'T', 'u': 'https://jobs.maelumatii.com/jobs/x', 'd': 1}]})), 200);
        }
        if (r.url.path.endsWith('/d/SA/$b.json')) {
          return http.Response.bytes(utf8.encode(jsonEncode({raw: 'نص الوظيفة'})), 200);
        }
        return http.Response('no', 404);
      });
      final w = WorldJobsService(client: client);
      final jobs = await w.country('SA');
      expect(await w.description(jobs.single), 'نص الوظيفة');
    });

    test('meta lists countries', () {
      final m = WorldMeta.parse({'updated': '2026-12-12T01:56Z', 'total': 5, 'countries': {'US': 3, 'SA': 2, 'XX': 0}});
      expect(m.countries.keys, ['US', 'SA']);
      expect(m.updated, isNotNull);
    });
  });

  group('app', () {
    setUpAll(() async {
      await initializeDateFormatting('ar');
      await initializeDateFormatting('en');
    });

    Future<AppState> boot(WidgetTester tester, AiBackend backend, {Map<String, Object> prefs = const {}}) async {
      SharedPreferences.setMockInitialValues(prefs);
      final app = AppState(await SharedPreferences.getInstance());
      await tester.binding.setSurfaceSize(const Size(412, 915));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(JobsRoot(
        app: app,
        ai: CareerAi(backend),
        jobs: FakeJobs(const [
          Job(id: 'a', title: 'Senior Accountant', company: 'Acme', url: 'https://x', source: 'Jobicy', sourceUrl: 'https://jobicy.com'),
          Job(id: 'b', title: 'UX Designer', company: 'Studio', url: 'https://y', source: 'Remote OK', sourceUrl: 'https://remoteok.com'),
        ]),
        world: FakeWorld([
          wj('a', 'Senior Accountant', 'Acme', cat: 'finance'),
          wj('b', 'UX Designer', 'Studio', cat: 'design'),
        ]),
      ));
      await tester.pumpAndSettle();
      return app;
    }

    testWidgets('search plan shows titles; jobs tab filters and saves', (tester) async {
      final app = await boot(tester, FakeBackend([
        '{"titles_ar":["محاسب أول"],"titles_en":["Senior Accountant"],"keywords":["IFRS"],"tips":["نصيحة"]}'
      ]));
      await tester.enterText(find.byKey(const Key('target')), 'محاسب');
      await tester.tap(find.byKey(const Key('plan')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('محاسب أول'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('محاسب أول'), findsOneWidget);
      expect(app.plan?.titlesEn, ['Senior Accountant']);
      expect(app.target, 'محاسب');

      await tester.scrollUntilVisible(find.byKey(const Key('title-jobs')), 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byKey(const Key('title-jobs')));
      await tester.pumpAndSettle();
      expect(find.text('Senior Accountant'), findsWidgets);
      expect(find.text('UX Designer'), findsNothing);
      await tester.tap(find.byIcon(Icons.bookmark_border).last);
      await tester.pumpAndSettle();
      expect(app.saved.single.id, 'w:a');

      // Arabic search finds English ads
      await tester.enterText(find.byKey(const Key('jobs-q')), 'مصمم');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('UX Designer'), findsOneWidget);
      expect(find.text('Senior Accountant'), findsNothing);

      // details load inside the app; saved copy gets the description
      await tester.enterText(find.byKey(const Key('jobs-q')), '');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Senior Accountant').first);
      await tester.pumpAndSettle();
      expect(find.text('Full description for Senior Accountant'), findsOneWidget);
      expect(app.saved.single.description, 'Full description for Senior Accountant');
    });

    testWidgets('CV: AI summary, export button, language switch', (tester) async {
      final app = await boot(tester, FakeBackend(['ملخص مهني تجريبي من الذكاء الاصطناعي']));
      await tester.tap(find.byIcon(Icons.description_outlined));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('cv-title-0')), 'محاسب');
      await tester.tap(find.byKey(const Key('ai-summary')));
      await tester.pumpAndSettle();
      expect(app.cv.summary, 'ملخص مهني تجريبي من الذكاء الاصطناعي');
      expect(find.text('ملخص مهني تجريبي من الذكاء الاصطناعي'), findsOneWidget);
      await tester.scrollUntilVisible(find.byKey(const Key('export')), 300, scrollable: find.byType(Scrollable).first);
      expect(find.byKey(const Key('export')), findsOneWidget);

      await tester.tap(find.byIcon(Icons.more_horiz));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text('More'), findsWidgets);
    });

    testWidgets('AI failure shows a message, not a crash', (tester) async {
      await boot(tester, FailingBackend());
      await tester.enterText(find.byKey(const Key('target')), 'Accountant');
      await tester.tap(find.byKey(const Key('plan')));
      await tester.pumpAndSettle();
      expect(find.textContaining('مشغولة'), findsOneWidget);
    });
  });

  group('1.1', () {
    test('new jobs: first run only records, later runs report the new ones', () {
      final a = newJobs(['1', '2', '3'], const []);
      expect(a.fresh, isEmpty);
      expect(a.seen, ['1', '2', '3']);
      final b = newJobs(['4', '1', '2', '5'], a.seen);
      expect(b.fresh, ['4', '5']);
      expect(b.seen.take(2), ['4', '5']);
      expect(newJobs(['1'], b.seen).fresh, isEmpty);
      final many = newJobs([for (var i = 0; i < 1000; i++) 'x$i'], ['y']);
      expect(many.seen.length, 400);
    });

    test('alert switch stores the query and resets seen ids for a new one', () async {
      SharedPreferences.setMockInitialValues({'ja_seen': ['a'], 'ja_q': 'old'});
      final prefs = await SharedPreferences.getInstance();
      await setJobAlert(prefs, on: true, query: 'designer', country: 'AE');
      expect(prefs.getString(alertCountryKey), 'AE');
      expect(prefs.getBool('ja_on'), isTrue);
      expect(prefs.getString('ja_q'), 'designer');
      expect(prefs.getStringList('ja_seen'), isNull);
      await setJobAlert(prefs, on: false);
      expect(prefs.getBool('ja_on'), isFalse);
    });

    for (final lang in ['ar', 'en']) {
      test('cover letter PDF ($lang)', () async {
        final cv = sampleCv(lang: lang);
        final letter = lang == 'ar'
            ? 'السادة الكرام،\n\nأتقدم بطلب لوظيفة محاسب أول لديكم، ولدي خبرة ست سنوات في إعداد القوائم المالية.\n\nمع خالص التحية،\nسعد زغلول'
            : 'Dear Hiring Manager,\n\nI am applying for the Senior Accountant role with six years of experience.\n\nKind regards,\nSaad Zaghloul';
        final bytes = await buildLetterPdf(cv, letter,
            regular: font('Cairo_400Regular.ttf'), bold: font('Cairo_700Bold.ttf'), date: DateTime(2026, 12, 3));
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        File('build/test-letter-$lang.pdf')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes);
      });
    }
  });
}
