/// Text decoration engine: Arabic kashida/diacritic styles, Unicode letter
/// styles for Latin text and decorative frames. Pure functions, no I/O.
class Zk {
  Zk._();

  static final _arabic = RegExp('[ء-ي]');
  static bool isArabicLetter(String ch) => _arabic.hasMatch(ch);

  /// Letters that never join the following letter.
  static const _nonJoining = {'ا', 'أ', 'إ', 'آ', 'ٱ', 'د', 'ذ', 'ر', 'ز', 'و', 'ؤ', 'ة', 'ى', 'ء'};

  static List<String> chars(String s) => s.runes.map(String.fromCharCode).toList();

  /// Inserts [joint] (usually a tatweel with marks) between joining Arabic letters.
  static String stretch(String text, String joint, {int every = 1}) {
    final c = chars(text);
    final b = StringBuffer();
    var n = 0;
    for (var i = 0; i < c.length; i++) {
      b.write(c[i]);
      final next = i + 1 < c.length ? c[i + 1] : '';
      if (isArabicLetter(c[i]) && !_nonJoining.contains(c[i]) && isArabicLetter(next)) {
        n++;
        if (n % every == 0) b.write(joint);
      }
    }
    return b.toString();
  }

  /// Puts [mark] (a diacritic or combining sign) after every Arabic letter.
  static String marks(String text, String mark) {
    final b = StringBuffer();
    for (final ch in chars(text)) {
      b.write(ch);
      if (isArabicLetter(ch)) b.write(mark);
    }
    return b.toString();
  }

  /// Arabic styles: (id, transform). Frames are applied separately.
  static final arabicStyles = <(String, String Function(String))>[
    ('plain', (t) => t),
    ('tatweel', (t) => stretch(t, 'ـ')),
    ('tatweel2', (t) => stretch(t, 'ـــ')),
    ('kasra', (t) => stretch(t, 'ـِـ')),
    ('dagger', (t) => stretch(t, 'ـٰـ')),
    ('shadda', (t) => stretch(t, 'ـّـ')),
    ('sukun', (t) => stretch(t, 'ـْـ')),
    ('tanween', (t) => stretch(t, 'ـًـ')),
    ('wave', (t) => stretch(t, 'ـ͜͡ـ')),
    ('wave2', (t) => stretch(t, 'ـ۪ٜـ')),
    ('dots', (t) => stretch(t, 'ـ๋ـ')),
    ('hamza', (t) => stretch(t, 'ـٰٓـ')),
    ('slash', (t) => marks(t, '̷')),
    ('under', (t) => marks(t, '̲')),
    ('heart', (t) => stretch(t, 'ـ♡ـ', every: 2)),
    ('star', (t) => stretch(t, 'ـ★ـ', every: 2)),
    ('mixed', (t) => marks(stretch(t, 'ـ'), 'ٰ')),
    ('mixed2', (t) => stretch(marks(t, 'ّ'), 'ـ')),
  ];

  // ---------------------------------------------------------------- Latin

  static const _upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const _lower = 'abcdefghijklmnopqrstuvwxyz';
  static const _digits = '0123456789';

  /// Maps Latin letters by Unicode block offsets; [holes] fixes letters that
  /// live elsewhere in Unicode (e.g. script ℬ, double-struck ℝ).
  static String Function(String) _offset(int upper, int lower, {int? digits, Map<String, String> holes = const {}}) =>
      (String t) {
        final b = StringBuffer();
        for (final ch in chars(t)) {
          final h = holes[ch];
          if (h != null) {
            b.write(h);
            continue;
          }
          final u = _upper.indexOf(ch);
          final l = _lower.indexOf(ch);
          final d = _digits.indexOf(ch);
          if (u >= 0 && ch.length == 1) {
            b.writeCharCode(upper + u);
          } else if (l >= 0 && ch.length == 1) {
            b.writeCharCode(lower + l);
          } else if (d >= 0 && digits != null && ch.length == 1) {
            b.writeCharCode(digits + d);
          } else {
            b.write(ch);
          }
        }
        return b.toString();
      };

  static String Function(String) _table(String from, String to) {
    final f = chars(from);
    final t = chars(to);
    final map = {for (var i = 0; i < f.length && i < t.length; i++) f[i]: t[i]};
    return (s) => chars(s).map((c) => map[c] ?? c).join();
  }

  static String _combine(String t, String mark) {
    final b = StringBuffer();
    for (final ch in chars(t)) {
      b.write(ch);
      if (ch.trim().isNotEmpty) b.write(mark);
    }
    return b.toString();
  }

  static String _upsideDown(String t) {
    final f = _table(
      'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,!?',
      'ɐqɔpǝɟƃɥᴉɾʞlɯuodbɹsʇnʌʍxʎz∀ꓭƆꓷƎℲ⅁HIſꓘ˥WNOԀῸꓤS⊥∩ΛMX⅄Z0ƖᄅƐㄣϛ9ㄥ86˙\'¡¿',
    );
    return chars(f(t)).reversed.join();
  }

  static final latinStyles = <(String, String Function(String))>[
    ('bold', _offset(0x1D400, 0x1D41A, digits: 0x1D7CE)),
    ('italic', _offset(0x1D434, 0x1D44E, holes: const {'h': 'ℎ'})),
    ('bold_italic', _offset(0x1D468, 0x1D482)),
    ('script', _offset(0x1D49C, 0x1D4B6, holes: const {
      'B': 'ℬ', 'E': 'ℰ', 'F': 'ℱ', 'H': 'ℋ', 'I': 'ℐ', 'L': 'ℒ', 'M': 'ℳ', 'R': 'ℛ', 'e': 'ℯ', 'g': 'ℊ', 'o': 'ℴ', //
    })),
    ('bold_script', _offset(0x1D4D0, 0x1D4EA)),
    ('fraktur', _offset(0x1D504, 0x1D51E, holes: const {'C': 'ℭ', 'H': 'ℌ', 'I': 'ℑ', 'R': 'ℜ', 'Z': 'ℨ'})),
    ('bold_fraktur', _offset(0x1D56C, 0x1D586)),
    ('double', _offset(0x1D538, 0x1D552, digits: 0x1D7D8, holes: const {
      'C': 'ℂ', 'H': 'ℍ', 'N': 'ℕ', 'P': 'ℙ', 'Q': 'ℚ', 'R': 'ℝ', 'Z': 'ℤ', //
    })),
    ('sans_bold', _offset(0x1D5D4, 0x1D5EE, digits: 0x1D7EC)),
    ('sans_italic', _offset(0x1D608, 0x1D622)),
    ('sans_bold_italic', _offset(0x1D63C, 0x1D656)),
    ('mono', _offset(0x1D670, 0x1D68A, digits: 0x1D7F6)),
    ('circled', _offset(0x24B6, 0x24D0, holes: const {
      '0': '⓪', '1': '①', '2': '②', '3': '③', '4': '④', '5': '⑤', '6': '⑥', '7': '⑦', '8': '⑧', '9': '⑨', //
    })),
    ('circled_dark', _offset(0x1F150, 0x1F150)),
    ('squared', _offset(0x1F130, 0x1F130)),
    ('squared_dark', _offset(0x1F170, 0x1F170)),
    ('wide', _offset(0xFF21, 0xFF41, digits: 0xFF10)),
    ('small_caps', _table('abcdefghijklmnopqrstuvwxyz', 'ᴀʙᴄᴅᴇꜰɢʜɪᴊᴋʟᴍɴᴏᴘǫʀꜱᴛᴜᴠᴡxʏᴢ')),
    ('tiny', _table('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789',
        'ᵃᵇᶜᵈᵉᶠᵍʰⁱʲᵏˡᵐⁿᵒᵖqʳˢᵗᵘᵛʷˣʸᶻᴬᴮᶜᴰᴱᶠᴳᴴᴵᴶᴷᴸᴹᴺᴼᴾQᴿˢᵀᵁⱽᵂˣʸᶻ⁰¹²³⁴⁵⁶⁷⁸⁹')),
    ('upside', _upsideDown),
    ('strike', (t) => _combine(t, '̶')),
    ('underline', (t) => _combine(t, '̲')),
    ('slashed', (t) => _combine(t, '̸')),
    ('wavy', (t) => _combine(t, '̰')),
    ('dotted', (t) => _combine(t, '̤')),
  ];

  /// Applies a Latin style to Latin characters only (Arabic stays as typed).
  static String latin(String text, String Function(String) style) {
    final b = StringBuffer();
    final run = StringBuffer();
    void flush() {
      if (run.isNotEmpty) {
        b.write(style(run.toString()));
        run.clear();
      }
    }

    for (final ch in chars(text)) {
      if (isArabicLetter(ch)) {
        flush();
        b.write(ch);
      } else {
        run.write(ch);
      }
    }
    flush();
    return b.toString();
  }

  // ---------------------------------------------------------------- frames

  static const frames = <(String, String)>[
    ('꧁', '꧂'),
    ('꧁༒', '༒꧂'),
    ('꧁☆', '☆꧂'),
    ('◥꧁', '꧂◤'),
    ('『', '』'),
    ('「', '」'),
    ('【', '】'),
    ('《', '》'),
    ('〖', '〗'),
    ('★彡', '彡★'),
    ('༺', '༻'),
    ('☾', '☽'),
    ('⊰', '⊱'),
    ('ʚ', 'ɞ'),
    ('✿', '✿'),
    ('❀', '❀'),
    ('♡', '♡'),
    ('ღ', 'ღ'),
    ('✦', '✦'),
    ('⋆', '⋆'),
    ('↫', '↬'),
    ('⚡', '⚡'),
    ('🔥', '🔥'),
    ('👑', '👑'),
    ('🦋', '🦋'),
    ('𓆩', '𓆪'),
    ('┊', '┊'),
    ('ˏˋ', 'ˎˊ'),
    ('ꨄ', 'ꨄ'),
    ('࿐', ''),
  ];

  static String frame(String text, (String, String) f) {
    final (l, r) = f;
    if (r.isEmpty) return '$text $l';
    return '$l $text $r';
  }

  /// All decorations for [text]: Arabic styles framed in turn, or Latin styles.
  static List<String> generate(String text, {int max = 120}) {
    final t = text.trim();
    if (t.isEmpty) return const [];
    final out = <String>{};
    final hasArabic = _arabic.hasMatch(t);
    final hasLatin = RegExp('[A-Za-z0-9]').hasMatch(t);
    if (hasArabic) {
      for (var i = 0; i < arabicStyles.length; i++) {
        final base = arabicStyles[i].$2(t);
        out.add(base);
        out.add(frame(base, frames[i % frames.length]));
        out.add(frame(base, frames[(i * 7 + 3) % frames.length]));
      }
    }
    if (hasLatin) {
      for (var i = 0; i < latinStyles.length; i++) {
        final base = latin(t, latinStyles[i].$2);
        out.add(base);
        out.add(frame(base, frames[(i * 5 + 1) % frames.length]));
      }
    }
    out.remove(t);
    return out.take(max).toList();
  }

  // ------------------------------------------------------------ game names

  /// Hangul filler: shows as blank in most games, used for "invisible" names.
  static const invisible = '\u3164';

  static const gameTemplates = <String>[
    '꧁{n}꧂',
    '亗{n}亗',
    '乂{n}乂',
    '×͜×{n}',
    '『{n}』',
    '☬{n}☬',
    'ༀ{n}࿐',
    '么{n}么',
    '彡{n}彡',
    '{n}ツ',
    '⚡{n}⚡',
    '♛{n}♛',
    'ᴳᵒᵈ{n}',
    'ᴷᴵᴺᴳ{n}',
    'ᴾᴿᴼ×{n}',
    'ᵛᶦᵖ{n}',
    '•{n}•',
    '✗{n}✗',
    '★{n}★',
    '{n}亗',
    'ꔪ{n}ꔪ',
    '☠{n}☠',
    '⚔{n}⚔',
    '𓆩{n}𓆪',
  ];

  static const tagTemplates = <String>['『{t}』{n}', '{t}×{n}', '{t}乂{n}', '【{t}】{n}', '{t}亗{n}', 'ᵀᴬᴳ{n}'];

  /// Gamer-style names for [name], with an optional clan [tag]. Latin names also get
  /// a small-caps and a bold variant.
  static List<String> gameNames(String name, {String tag = ''}) {
    final n = name.trim();
    if (n.isEmpty) return const [];
    final t = tag.trim();
    final names = <String>[n];
    if (RegExp('[A-Za-z]').hasMatch(n)) {
      names.add(latin(n, latinStyles.firstWhere((s) => s.$1 == 'small_caps').$2));
      names.add(latin(n, latinStyles.firstWhere((s) => s.$1 == 'bold').$2));
    } else if (_arabic.hasMatch(n)) {
      names.add(stretch(n, 'ـ'));
    }
    final out = <String>{};
    if (t.isNotEmpty) {
      for (final tpl in tagTemplates.where((x) => x.contains('{t}'))) {
        out.add(tpl.replaceAll('{t}', t).replaceAll('{n}', names.first));
      }
    }
    for (var i = 0; i < gameTemplates.length; i++) {
      out.add(gameTemplates[i].replaceAll('{n}', names[i % names.length]));
    }
    for (final v in names.skip(1)) {
      out.add(gameTemplates[(v.length * 3) % gameTemplates.length].replaceAll('{n}', v));
    }
    return out.toList();
  }

  /// Visible length as games count it (user-perceived characters, roughly).
  static int visibleLength(String s) => chars(s).where((c) => !RegExp(r'[̀-ًͯ-ٰٟۖ-ۭ]').hasMatch(c)).length;
}

/// Ready symbols to copy, grouped.
const symbolGroups = <String, List<String>>{
  'hearts': ['♡', '♥', '❤', '❥', '❣', 'ღ', '💗', '💖', '💕', '💞', '❦', '❧', 'ꨄ', '໒꒱', '♡⃝', '💘'],
  'stars': ['★', '☆', '✦', '✧', '✩', '✪', '✫', '✬', '✭', '✮', '✯', '✰', '⋆', '✵', '✶', '✷', '✸', '✹', '❂', '⁂', '彡', '🌟', '⭐', '✨'],
  'frames': ['꧁', '꧂', '༺', '༻', '『', '』', '「', '」', '【', '】', '《', '》', '〖', '〗', '⊰', '⊱', 'ʚ', 'ɞ', '𓆩', '𓆪', '◥', '◤', '◢', '◣'],
  'flowers': ['✿', '❀', '❁', '✾', '❃', '❋', '✽', '❊', '🌸', '🌹', '🌷', '🌺', '🌼', '💐', '🥀', '☘'],
  'arrows': ['➳', '➵', '➸', '➺', '➻', '➼', '➽', '↫', '↬', '⇝', '⇜', '⟿', '⤳', '↯', '➶', '➹'],
  'crowns': ['♔', '♕', '♚', '♛', '👑', '⚜', '♰', '♱', '☩', '⚔', '🗡', '🛡', '☬', '☫', '࿇', '࿐'],
  'arabic': ['ـ', '۝', '۞', '۩', '۵', '۶', '۷', '۸', '﷽', 'ﷻ', 'ﷺ', '۪', '۫', 'ٰ', 'ٌ', 'ّ'],
  'misc': ['☾', '☽', '☯', '☮', '♪', '♫', '☂', '☃', '⚡', '☠', '⌖', '⌘', '♾', '∞', '✓', '✗', '⊹', '˚', '｡', '゜'],
};
