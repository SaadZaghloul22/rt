import 'dart:convert';
import 'dart:io';

import 'package:alam/bridge.dart';
import 'package:alam/services/flag_hour.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final html = File('assets/game.html').readAsStringSync();

  test('invite links give the team, anything else does not', () {
    expect(teamOf(Uri.parse('$site/?g=cd35ny')), 'cd35ny');
    expect(teamOf(Uri.parse('$site/?c=eg')), 'eg');
    expect(teamOf(Uri.parse('$site/')), isNull);
    expect(teamOf(null), isNull);
    expect(teamOf(Uri.parse('https://example.com/?c=eg')), isNull);
    expect(teamOf(Uri.parse("$site/?g=');alert(1)//")), isNull);
    expect(baseUrl('eg'), '$site/?c=eg');
    expect(baseUrl('cd35ny'), '$site/?g=cd35ny');
    expect(baseUrl(null), '$site/');
  });

  test('requests from the page', () {
    final r = PageRequest.parse(jsonEncode({'share': 'x', 'img': base64Encode([1, 2, 3])}))!;
    expect(r.share, 'x');
    expect(r.file, [1, 2, 3]);
    expect(r.mime, 'image/jpeg');
    final v = PageRequest.parse(jsonEncode({'share': 'x', 'file': base64Encode([4, 5]), 'name': 'dont-drop-it.webm', 'mime': 'video/webm'}))!;
    expect([v.name, v.mime], ['dont-drop-it.webm', 'video/webm']);
    expect(v.file, [4, 5]);
    expect(PageRequest.parse(jsonEncode({'share': 'x', 'file': 'AAAA', 'name': '../x.sh', 'mime': 'text/html'}))!.name, 'dont-drop-it.mp4');
    expect(PageRequest.parse('{"win":1}')!.win, isTrue);
    expect(PageRequest.parse('nonsense'), isNull);
    expect(PageRequest.parse('[]'), isNull);
    expect(PageRequest.parse('{"share":"x","img":"%%"}'), isNull);
  });

  test('the daily reminder', () {
    final r = PageRequest.parse(jsonEncode({'remind': {'on': 1, 'ask': 1, 'h': 20, 'm': 30, 'title': 'a', 'body': 'b'}}))!.remind!;
    expect([r.on, r.ask, r.hour, r.minute, r.title], [true, true, 20, 30, 'a']);
    expect(PageRequest.parse('{"remind":{"on":0}}')!.remind!.on, isFalse);
    expect(PageRequest.parse('{"remind":{"on":1,"h":99,"m":0,"title":"a","body":"b"}}')!.remind, isNull);
    expect(FlagHour.next(DateTime(2026, 12, 31, 21, 30), 20, 0), DateTime(2027, 1, 1, 20));
    expect(FlagHour.next(DateTime(2026, 12, 31, 10), 20, 0), DateTime(2026, 12, 31, 20));
  });

  test('the page carries everything it needs', () {
    expect(html.contains('fonts.googleapis.com'), isFalse);
    expect(RegExp(r'src="https?://').hasMatch(html), isFalse);
    expect(html.contains('flags.webp'), isFalse);
    expect(html.contains('data:image/webp;base64,'), isTrue);
    expect('</head>'.allMatches(html).length, 1);
    expect(withInsets(html, 30.4, 12).contains('--t:30px;--b:12px'), isTrue);
  });

  test('no ads and no advertising id', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest.contains('gms.ads'), isFalse);
    expect(File('pubspec.yaml').readAsStringSync().contains('google_mobile_ads'), isFalse);
  });
}
