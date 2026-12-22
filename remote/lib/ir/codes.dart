import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// One infrared signal: carrier frequency and on/off durations in microseconds.
class Signal {
  final int freq;
  final Int32List pattern;
  const Signal(this.freq, this.pattern);
}

/// A remote with fixed buttons: button name -> signal numbers. Two numbers mean the protocol
/// flips a bit between presses, so they are sent in turn.
typedef Buttons = Map<String, List<int>>;

/// An air conditioner sends its whole state with every press.
class AcCode {
  final String id;
  final int off;
  final List<int> on;

  /// Used to turn the unit on when its protocol only has a "flip the power" bit.
  final List<int> start;

  /// Coldest setting the unit has: colder ones repeat its signal.
  final int minTemp;

  /// Modes the unit has; the letters of the others repeat the signal of one of these.
  final Set<String> modes;
  const AcCode(this.id, this.off, this.on, this.start, this.minTemp, this.modes);

  bool get flips => !identical(on, start);
}

/// Everything in assets/data, built by tool/build_codes.py.
class Codes {
  final ByteData _raw;
  final int count;
  final int _base;

  /// Category -> brand -> its remotes.
  final Map<String, Map<String, List<Buttons>>> remotes;

  /// Category -> remotes to try for a brand that is not listed, most widely shared code first.
  final Map<String, List<(String, int)>> common;
  final Map<String, AcCode> ac;
  final Map<String, int> _stateAt;

  Codes._(this._raw, this.count, this.remotes, this.common, this.ac, this._stateAt) : _base = 4 + 4 * count;

  static Future<Codes> load(AssetBundle bundle) async {
    final signals = await bundle.load('assets/data/signals.gz');
    final codes = await bundle.load('assets/data/codes.gz');
    Uint8List open(ByteData d) =>
        Uint8List.fromList(gzip.decode(d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes)));
    return Codes.parse(open(signals), jsonDecode(utf8.decode(open(codes))) as Map<String, dynamic>);
  }

  factory Codes.parse(Uint8List signals, Map<String, dynamic> json) {
    final raw = ByteData.sublistView(signals);
    List<int> ints(Object? v) => (v! as List).cast<int>();
    final remotes = {
      for (final cat in const ['tv', 'box', 'fan', 'projector', 'audio'])
        cat: {
          for (final brand in (json[cat] as Map<String, dynamic>).entries)
            brand.key: [
              for (final set in brand.value as List)
                {for (final b in (set as Map<String, dynamic>).entries) b.key: ints(b.value)}
            ]
        }
    };
    final common = {
      for (final cat in (json['common'] as Map<String, dynamic>).entries)
        cat.key: [for (final r in cat.value as List) ((r as List)[0] as String, r[1] as int)]
    };
    final states = (json['states'] as List).cast<String>();
    final at = {for (final (i, s) in states.indexed) s: i};
    final ac = <String, AcCode>{};
    for (final e in (json['ac'] as Map<String, dynamic>).entries) {
      final v = e.value as Map<String, dynamic>;
      final on = ints(v['on']);
      var min = 16;
      while (min < 20 && on[at['C${min}0']!] == on[at['C${min + 1}0']!]) {
        min++;
      }
      final modes = <String>{}, seen = <int>{};
      for (final m in const ['C', 'D', 'A', 'F', 'H']) {
        if (seen.add(on[at['${m}240']!])) modes.add(m);
      }
      ac[e.key] = AcCode(e.key, v['off'] as int, on, v['start'] == null ? on : ints(v['start']), min, modes);
    }
    return Codes._(raw, raw.getUint32(0, Endian.little), remotes, common, ac, at);
  }

  Signal signal(int i) {
    var p = _base + _raw.getUint32(4 + 4 * i, Endian.little);
    final freq = _raw.getUint16(p, Endian.little) * 10;
    final kinds = _raw.getUint8(p + 2), length = _raw.getUint16(p + 3, Endian.little);
    p += 5;
    final table = [
      for (var k = 0; k < kinds; k++)
        _raw.getUint16(p + 3 * k, Endian.little) | _raw.getUint8(p + 3 * k + 2) << 16
    ];
    p += 3 * kinds;
    final out = Int32List(length);
    for (var k = 0; k < length; k++) {
      final b = _raw.getUint8(p + (k >> 1));
      out[k] = table[k.isEven ? b & 15 : b >> 4];
    }
    return Signal(freq, out);
  }

  /// [state] is `<mode letter><temperature><fan 0-3>`, e.g. C240.
  int acSignal(AcCode code, String state, {required bool starting}) =>
      (starting ? code.start : code.on)[_stateAt[state]!];
}
