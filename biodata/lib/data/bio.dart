import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'words.dart';

/// The lines of the page in printing order.
const sections = <String, List<String>>{
  'personal': ['name', 'dob', 'height', 'marital', 'blood', 'nationality', 'city', 'languages'],
  'deen': ['sect', 'prayer', 'quran', 'islamic'],
  'study': ['education', 'institute', 'job', 'company', 'income'],
  'family': ['father', 'fatherJob', 'mother', 'motherJob', 'brothers', 'sisters', 'biradri', 'home'],
  'about': [],
  'partner': [],
  'contact': ['guardian', 'phone', 'address'],
};

/// Sections that are one free text.
const freeText = {'about', 'partner'};

class Line {
  final String label, value;
  const Line(this.label, this.value);
}

/// One person's biodata.
class Bio {
  final String id;
  String lang;
  int design;
  bool bismillah;
  final Map<String, String> values;

  /// Lines the user added, by section.
  final Map<String, List<Line>> extra;

  Bio({required this.id, required this.lang, this.design = 0, this.bismillah = true, Map<String, String>? values, Map<String, List<Line>>? extra})
      : values = values ?? {},
        extra = extra ?? {};

  String operator [](String key) => (values[key] ?? '').trim();

  DateTime? get born => DateTime.tryParse(this['dob']);

  int? age([DateTime? now]) {
    final b = born;
    if (b == null) return null;
    final n = now ?? DateTime.now();
    return n.year - b.year - (n.month < b.month || (n.month == b.month && n.day < b.day) ? 1 : 0);
  }

  /// How a value is printed.
  String shown(String key, [DateTime? now]) {
    if (key != 'dob') return this[key];
    final b = born;
    if (b == null) return '';
    String two(int n) => n < 10 ? '0$n' : '$n';
    return '${two(b.day)}-${two(b.month)}-${b.year} (${labels[lang]!['years']!.replaceAll('{n}', '${age(now)}')})';
  }

  /// The filled lines of a section; the name is printed as the heading of the page.
  List<Line> linesOf(String section) => [
        for (final f in sections[section]!)
          if (f != 'name' && shown(f).isNotEmpty) Line(labels[lang]![f]!, shown(f)),
        for (final l in extra[section] ?? const <Line>[])
          if (l.value.trim().isNotEmpty) l,
      ];

  Map<String, Object> toJson() => {
        'id': id,
        'lang': lang,
        'design': design,
        'bismillah': bismillah,
        'values': values,
        'extra': {
          for (final e in extra.entries) e.key: [for (final l in e.value) [l.label, l.value]],
        },
      };

  static Bio? read(Object? j) {
    if (j is! Map || j['id'] is! String) return null;
    final lang = j['lang'];
    return Bio(
      id: j['id'] as String,
      lang: lang is String && spoken.contains(lang) ? lang : 'en',
      design: j['design'] is int ? j['design'] as int : 0,
      bismillah: j['bismillah'] != false,
      values: {
        if (j['values'] is Map)
          for (final e in (j['values'] as Map).entries) '${e.key}': '${e.value}',
      },
      extra: {
        if (j['extra'] is Map)
          for (final e in (j['extra'] as Map).entries)
            '${e.key}': [
              if (e.value is List)
                for (final l in e.value as List)
                  if (l is List && l.length == 2) Line('${l[0]}', '${l[1]}'),
            ],
      },
    );
  }
}

/// Everything the user wrote, kept on the phone only.
class Desk extends ChangeNotifier {
  final SharedPreferences _prefs;
  final List<Bio> bios = [];
  final Map<String, Uint8List> _photos = {};

  Desk(this._prefs) {
    for (final s in _prefs.getStringList('bios') ?? const <String>[]) {
      try {
        final bio = Bio.read(jsonDecode(s));
        if (bio != null) bios.add(bio);
      } catch (_) {
        // A damaged entry is skipped, the rest stay.
      }
    }
  }

  Uint8List? photo(Bio bio) {
    final known = _photos[bio.id];
    if (known != null) return known;
    final saved = _prefs.getString('photo_${bio.id}');
    if (saved == null) return null;
    try {
      return _photos[bio.id] = base64Decode(saved);
    } catch (_) {
      return null;
    }
  }

  void setPhoto(Bio bio, Uint8List? bytes) {
    if (bytes == null) {
      _photos.remove(bio.id);
      _prefs.remove('photo_${bio.id}');
    } else {
      _photos[bio.id] = bytes;
      _prefs.setString('photo_${bio.id}', base64Encode(bytes));
    }
    notifyListeners();
  }

  Bio create(String lang) {
    final bio = Bio(id: DateTime.now().microsecondsSinceEpoch.toString(), lang: lang);
    bios.insert(0, bio);
    save();
    return bio;
  }

  void copy(Bio bio) {
    final twin = Bio.read({...bio.toJson(), 'id': DateTime.now().microsecondsSinceEpoch.toString()})!;
    bios.insert(0, twin);
    final p = photo(bio);
    if (p != null) setPhoto(twin, p);
    save();
  }

  void delete(Bio bio) {
    bios.remove(bio);
    setPhoto(bio, null);
    save();
  }

  void save() {
    _prefs.setStringList('bios', [for (final b in bios) jsonEncode(b.toJson())]);
    notifyListeners();
  }
}

/// Made-up people for the examples on the first screen.
Bio sample(String lang, {int design = 0}) => Bio(id: 'sample', lang: lang, design: design, values: {'dob': '1999-03-14', ..._samples[lang]!});

const _samples = <String, Map<String, String>>{
  'en': {
    'name': 'Ayesha Rahman',
    'height': '5\'4" (163 cm)',
    'marital': 'Never married',
    'blood': 'B+',
    'city': 'Lahore',
    'languages': 'Urdu, English, Punjabi',
    'sect': 'Sunni, Hanafi',
    'prayer': 'Five times a day',
    'quran': 'Reads with tajweed',
    'education': 'MSc Chemistry',
    'institute': 'University of the Punjab',
    'job': 'School teacher',
    'company': 'City Grammar School',
    'father': 'Abdul Rahman',
    'fatherJob': 'Retired engineer',
    'mother': 'Saima Rahman',
    'motherJob': 'Homemaker',
    'brothers': '1, software engineer',
    'sisters': '2, both married',
    'home': 'Faisalabad',
    'about': 'Calm and family-minded. I enjoy teaching, reading and cooking for the people I love.',
    'partner': 'A kind, practising man with a steady job who values both families.',
    'guardian': 'Abdul Rahman (father)',
    'phone': '0300 0000000',
  },
  'ur': {
    'name': 'عائشہ رحمان',
    'height': '5\'4" (163 cm)',
    'marital': 'غیر شادی شدہ',
    'blood': 'B+',
    'city': 'لاہور',
    'languages': 'اردو، انگریزی، پنجابی',
    'sect': 'سنی حنفی',
    'prayer': 'پانچ وقت پابندی سے',
    'quran': 'تجوید کے ساتھ',
    'education': 'ایم ایس سی کیمسٹری',
    'institute': 'پنجاب یونیورسٹی',
    'job': 'استانی',
    'father': 'عبدالرحمان',
    'fatherJob': 'ریٹائرڈ انجینئر',
    'mother': 'صائمہ رحمان',
    'motherJob': 'گھریلو خاتون',
    'brothers': 'ایک، سافٹ ویئر انجینئر',
    'sisters': 'دو، دونوں شادی شدہ',
    'home': 'فیصل آباد',
    'about': 'سنجیدہ مزاج اور گھر سے محبت کرنے والی۔ پڑھانا اور مطالعہ پسند ہے۔',
    'partner': 'دیندار، بااخلاق اور برسرِ روزگار رشتہ درکار ہے۔',
    'guardian': 'عبدالرحمان (والد)',
    'phone': '0300 0000000',
  },
  'bn': {
    'name': 'আয়েশা রহমান',
    'height': '5\'3" (160 cm)',
    'marital': 'অবিবাহিত',
    'blood': 'B+',
    'city': 'ঢাকা',
    'languages': 'বাংলা, ইংরেজি',
    'sect': 'হানাফি',
    'prayer': 'পাঁচ ওয়াক্ত',
    'quran': 'তাজবিদসহ পড়তে পারি',
    'education': 'এমএসসি, রসায়ন',
    'institute': 'ঢাকা বিশ্ববিদ্যালয়',
    'job': 'স্কুল শিক্ষিকা',
    'father': 'আব্দুর রহমান',
    'fatherJob': 'অবসরপ্রাপ্ত প্রকৌশলী',
    'mother': 'সালমা রহমান',
    'motherJob': 'গৃহিণী',
    'brothers': '১ জন, চাকরিজীবী',
    'sisters': '২ জন, বিবাহিত',
    'home': 'কুমিল্লা',
    'about': 'শান্ত স্বভাবের এবং পরিবারকেন্দ্রিক। পড়াতে ও বই পড়তে ভালোবাসি।',
    'partner': 'দ্বীনদার, দায়িত্বশীল ও কর্মজীবী পাত্র।',
    'guardian': 'আব্দুর রহমান (পিতা)',
    'phone': '01700 000000',
  },
  'hi': {
    'name': 'आयशा रहमान',
    'height': '5\'3" (160 cm)',
    'marital': 'अविवाहित',
    'blood': 'B+',
    'city': 'लखनऊ',
    'languages': 'हिंदी, उर्दू, अंग्रेज़ी',
    'sect': 'सुन्नी हनफ़ी',
    'prayer': 'पाँचों वक़्त',
    'quran': 'तजवीद के साथ',
    'education': 'एमएससी केमिस्ट्री',
    'institute': 'लखनऊ विश्वविद्यालय',
    'job': 'स्कूल टीचर',
    'father': 'अब्दुल रहमान',
    'fatherJob': 'रिटायर्ड इंजीनियर',
    'mother': 'सायमा रहमान',
    'motherJob': 'गृहिणी',
    'brothers': '1, सॉफ़्टवेयर इंजीनियर',
    'sisters': '2, दोनों विवाहित',
    'home': 'कानपुर',
    'about': 'शांत स्वभाव और परिवार से लगाव। पढ़ाना और किताबें पढ़ना पसंद है।',
    'partner': 'दीनदार, नेक और नौकरीपेशा रिश्ता चाहिए।',
    'guardian': 'अब्दुल रहमान (वालिद)',
    'phone': '90000 00000',
  },
  'id': {
    'name': 'Aisyah Rahmawati',
    'height': '160 cm',
    'marital': 'Belum menikah',
    'blood': 'B',
    'city': 'Bandung',
    'languages': 'Indonesia, Sunda, Inggris',
    'sect': "Syafi'i",
    'prayer': 'Lima waktu',
    'quran': 'Lancar dengan tajwid',
    'islamic': 'Kajian pekanan',
    'education': 'S1 Kimia',
    'institute': 'Universitas Padjadjaran',
    'job': 'Guru SMP',
    'father': 'Abdul Rahman',
    'fatherJob': 'Pensiunan insinyur',
    'mother': 'Salma',
    'motherJob': 'Ibu rumah tangga',
    'brothers': '1, bekerja',
    'sisters': '2, sudah menikah',
    'home': 'Garut',
    'about': 'Tenang dan dekat dengan keluarga. Suka mengajar, membaca, dan memasak.',
    'partner': 'Laki-laki yang menjaga ibadah, bertanggung jawab, dan memiliki pekerjaan tetap.',
    'guardian': 'Abdul Rahman (ayah)',
    'phone': '0812 0000 0000',
  },
  'ar': {
    'name': 'عائشة عبد الرحمن',
    'height': '163 سم',
    'marital': 'لم يسبق لي الزواج',
    'blood': 'B+',
    'city': 'الرياض',
    'languages': 'العربية، الإنجليزية',
    'prayer': 'محافظة على الصلوات الخمس',
    'quran': 'أقرأ بالتجويد',
    'education': 'بكالوريوس كيمياء',
    'institute': 'جامعة الملك سعود',
    'job': 'معلمة',
    'father': 'عبد الرحمن أحمد',
    'fatherJob': 'مهندس متقاعد',
    'mother': 'سلمى خالد',
    'motherJob': 'ربة منزل',
    'brothers': 'واحد، مهندس',
    'sisters': 'اثنتان، متزوجتان',
    'home': 'الأحساء',
    'about': 'هادئة ومحبة للأسرة، أحب التعليم والقراءة.',
    'partner': 'رجل ملتزم وحسن الخلق وله عمل ثابت.',
    'guardian': 'عبد الرحمن أحمد (الأب)',
    'phone': '0500000000',
  },
};
