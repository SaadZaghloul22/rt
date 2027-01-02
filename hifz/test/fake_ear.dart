import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:hifz/ear/ear.dart';
import 'package:hifz/quran/quran.dart';

/// A pretend phone: words are drawn into the sound as steps of loudness, and "heard" back from it,
/// so the real listening, following and marking code runs in the tests.
class FakeEar implements Ear {
  FakeEar({this.permission = true, this.answer = MicAnswer.yes});
  bool permission;
  MicAnswer answer;
  bool broken = false, screenOn = false;
  int opened = 0, alerts = 0;
  final vocab = <String>[];
  StreamController<Float32List>? _mic;

  static const _word = 0.4, _gap = 0.1, _breath = 0.6;

  /// The sound of these words; '|' is a breath.
  Float32List voice(List<String> words) {
    final out = <double>[];
    void add(double v, double seconds) => out.addAll(List.filled((seconds * 16000).round(), v));
    add(0, .4);
    for (final w in words) {
      if (w == '|') {
        add(0, _breath);
        continue;
      }
      if (vocab.length == 1024) vocab.add(''); // this number means silence
      vocab.add('▁$w');
      add(.1 + (vocab.length - 1) * .0005, _word);
      add(0, _gap);
    }
    add(0, .3);
    return Float32List.fromList(out);
  }

  /// Sends the sound to whoever is listening, a quarter of a second at a time.
  Iterable<Float32List> pieces(Float32List all) sync* {
    for (var i = 0; i < all.length; i += 4000) {
      yield Float32List.fromList(all.sublist(i, math.min(i + 4000, all.length)));
    }
  }

  void send(Float32List piece) => _mic?.add(piece);
  void cut(Object error) => _mic?.addError(error);

  @override
  Future<void> open({bool renew = false}) async {
    if (broken) throw Exception('no engine');
    opened++;
  }

  @override
  Future<List<int>> hear(Float32List pcm) async {
    await busy?.future;
    return [
      for (var i = 640; i < pcm.length; i += 1280)
        if (pcm[i] < .05) 1024 else ((pcm[i] - .1) / .0005).round(),
    ];
  }

  Completer<void>? busy; // a slow phone: nothing is heard until this is completed

  @override
  Future<void> close() async {}
  @override
  Stream<Float32List> sound() => (_mic = StreamController<Float32List>()).stream;
  @override
  Future<bool> allowed() async => permission;
  @override
  Future<MicAnswer> ask() async {
    permission = answer == MicAnswer.yes;
    return answer;
  }

  @override
  Future<void> openSettings() async {}
  @override
  Future<void> awake(bool on) async => screenOn = on;
  @override
  Future<void> alert({required bool sound}) async => alerts++;
}

Quran readQuran() => Quran.parse(File('assets/data/quran.json').readAsStringSync());

/// How a reciter would say the words of a passage, with a breath after every fifth.
List<String> sayings(RangeText t, {Set<int> skip = const {}, Map<int, String> change = const {}, int? until}) => [
      for (var i = 0; i < (until ?? t.length); i++)
        if (!skip.contains(i)) ...[
          change[i] ?? t.passage.forms[i].last,
          if (i % 5 == 4) '|',
        ],
    ];
