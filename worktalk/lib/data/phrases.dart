import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'words.dart';

const _order = ['ar', 'latin', 'bn', 'hi', 'ur', 'id', 'fil', 'en'];

class Phrase {
  final String id, topic, picture;
  final Map<String, String> _text;
  const Phrase(this.id, this.topic, this.picture, this._text);

  /// The phrase in a language. Arabic changes a little with who speaks and who listens.
  String say(String lang, {bool speakerWoman = false, bool listenerWoman = false}) =>
      _text[lang]!.replaceAllMapped(RegExp(r'\{([^}]*)\}'), (m) => listenerWoman ? m[1]! : '').replaceAllMapped(RegExp(r'\[([^\]]*)\]'), (m) => speakerWoman ? m[1]! : '');

  String latin({bool speakerWoman = false, bool listenerWoman = false}) => say('latin', speakerWoman: speakerWoman, listenerWoman: listenerWoman);

  bool has(String query, Iterable<String> langs) => langs.any((l) => plain(say(l)).contains(query));
}

class Topic {
  final String id, picture;
  final List<Phrase> phrases = [];
  Topic(this.id, this.picture);
}

/// Spelling variants people type without thinking: hamzas, ta marbuta, vowels, capitals.
String plain(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll('ی', 'ي')
    .replaceAll('ک', 'ك')
    .replaceAll(RegExp("['’]"), '')
    .trim();

List<Topic> parseTopics(String text) {
  final out = <Topic>[];
  for (final line in text.split('\n')) {
    if (line.isEmpty || line.startsWith(';')) continue;
    if (line.startsWith('# ')) {
      final p = line.substring(2).split('|');
      out.add(Topic(p[0], p[1]));
    } else {
      final p = line.split('|');
      out.last.phrases.add(Phrase(p[0], out.last.id, p[1], {for (var i = 0; i < _order.length; i++) _order[i]: p[i + 2]}));
    }
  }
  return out;
}

Future<List<Topic>> loadTopics() async => parseTopics(await rootBundle.loadString('assets/data/phrases.txt', cache: false));

/// Who is talking to whom, the favourites and today's list.
class Talk extends ChangeNotifier {
  final SharedPreferences _prefs;
  final List<Topic> topics;
  late final Map<String, Phrase> _byId = {for (final t in topics) for (final p in t.phrases) p.id: p};
  String mine, theirs;
  bool meWoman, themWoman;
  bool ready;
  final List<String> saved;

  /// Today's tasks in order; true when done.
  final Map<String, bool> today = {};

  Talk(this._prefs, this.topics, {String fallback = 'ar'})
      : mine = _prefs.getString('mine') ?? fallback,
        theirs = _prefs.getString('theirs') ?? (fallback == 'ar' ? 'bn' : 'ar'),
        meWoman = _prefs.getBool('meWoman') ?? false,
        themWoman = _prefs.getBool('themWoman') ?? false,
        ready = _prefs.getBool('ready') ?? false,
        saved = [...?_prefs.getStringList('saved')] {
    if (!spoken.contains(mine)) mine = 'ar';
    if (!spoken.contains(theirs) || theirs == mine) theirs = mine == 'ar' ? 'bn' : 'ar';
    saved.removeWhere((id) => !_byId.containsKey(id));
    for (final s in _prefs.getStringList('today') ?? const <String>[]) {
      final id = s.startsWith('+') ? s.substring(1) : s;
      if (_byId.containsKey(id)) today[id] = s.startsWith('+');
    }
  }

  Phrase operator [](String id) => _byId[id]!;
  Iterable<Phrase> get all => _byId.values;

  void choose({String? mine, String? theirs, bool? meWoman, bool? themWoman, bool? ready}) {
    final oldMine = this.mine;
    this.mine = mine ?? this.mine;
    this.theirs = theirs ?? this.theirs;
    // Picking the other side's language swaps the two.
    if (this.mine == this.theirs) {
      if (mine != null) {
        this.theirs = oldMine == this.mine ? (this.mine == 'ar' ? 'bn' : 'ar') : oldMine;
      } else {
        this.mine = this.theirs == 'ar' ? 'bn' : 'ar';
      }
    }
    this.meWoman = meWoman ?? this.meWoman;
    this.themWoman = themWoman ?? this.themWoman;
    this.ready = ready ?? this.ready;
    _prefs
      ..setString('mine', this.mine)
      ..setString('theirs', this.theirs)
      ..setBool('meWoman', this.meWoman)
      ..setBool('themWoman', this.themWoman)
      ..setBool('ready', this.ready);
    notifyListeners();
  }

  /// Hands the phone's point of view to the other person.
  void swap() {
    final m = mine, w = meWoman;
    mine = theirs;
    theirs = m;
    choose(meWoman: themWoman, themWoman: w);
  }

  /// What I say, as I read it.
  String my(Phrase p) => p.say(mine, speakerWoman: meWoman, listenerWoman: themWoman);

  /// What I say, as the other person reads and hears it.
  String their(Phrase p) => p.say(theirs, speakerWoman: meWoman, listenerWoman: themWoman);

  /// An answer from the other side: they speak, I listen.
  String myAnswer(Phrase p) => p.say(mine, speakerWoman: themWoman, listenerWoman: meWoman);
  String theirAnswer(Phrase p) => p.say(theirs, speakerWoman: themWoman, listenerWoman: meWoman);

  void toggleSaved(Phrase p) {
    if (!saved.remove(p.id)) saved.insert(0, p.id);
    _prefs.setStringList('saved', saved);
    notifyListeners();
  }

  void toggleToday(Phrase p) {
    if (today.containsKey(p.id)) {
      today.remove(p.id);
    } else {
      today[p.id] = false;
    }
    _keepToday();
  }

  void tick(String id, bool done) {
    today[id] = done;
    _keepToday();
  }

  void clearToday() {
    today.clear();
    _keepToday();
  }

  void _keepToday() {
    _prefs.setStringList('today', [for (final e in today.entries) '${e.value ? '+' : ''}${e.key}']);
    notifyListeners();
  }

  /// The list as a message: every line in both languages.
  String get message => [
        for (final id in today.keys) '${this[id].picture} ${their(this[id])}\n${my(this[id])}',
      ].join('\n\n');

  List<Phrase> find(String text) {
    final q = plain(text);
    return q.isEmpty ? const [] : [for (final p in all) if (p.has(q, [mine, theirs])) p];
  }
}
