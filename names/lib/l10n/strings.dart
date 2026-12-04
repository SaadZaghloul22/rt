import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

const Map<String, Map<String, String>> texts = {
  'ar': {
    'app': 'معاني الأسماء',
    'share_app': 'شارك التطبيق',
    'share_app_text': 'اعرف معنى أي اسم وأصله وهل ورد في القرآن:\n{url}',
    'tab_search': 'البحث',
    'tab_browse': 'الأسماء',
    'tab_suggest': 'اقترح لي',
    'tab_favorites': 'المفضلة',
    'hero_title': 'معاني الأسماء',
    'hero_sub': 'معنى الاسم وأصله وجذره، ومتى ورد في القرآن — لأسماء الأولاد والبنات.',
    'search_hint': 'اكتب الاسم بالعربي أو بالإنجليزي…',
    'recent': 'عمليات البحث الأخيرة',
    'clear': 'مسح',
    'name_of_day': 'اسم اليوم',
    'popular': 'أسماء يكثر البحث عنها',
    'results': '{n} نتيجة',
    'by_meaning': 'أسماء يحمل معناها «{q}»',
    'not_found': 'لم نجد «{q}» في قائمتنا المراجعة.',
    'ask_ai': 'اعرف معناه بالذكاء الاصطناعي',
    'ai_unknown': 'لم يتعرّف الذكاء الاصطناعي على هذا الاسم. تأكد من كتابته.',
    'ai_busy': 'الخدمة مشغولة الآن، حاول بعد لحظات.',
    'ai_offline': 'لا يوجد اتصال بالإنترنت.',
    'ai_failed': 'تعذّر الحصول على المعنى الآن.',
    'ai_badge': 'بالذكاء الاصطناعي',
    'ai_note': 'هذا المعنى كتبه الذكاء الاصطناعي ولم نراجعه بعد، وقد يحتمل الخطأ.',
    'loading': 'جارٍ تحميل الأسماء…',
    'load_error': 'تعذّر تحميل الأسماء. أعد فتح التطبيق.',
    'all': 'الكل',
    'boys': 'أولاد',
    'girls': 'بنات',
    'male': 'اسم ولد',
    'female': 'اسم بنت',
    'unisex': 'للجنسين',
    'quranic': 'ورد في القرآن',
    'quran_only': 'أسماء قرآنية',
    'meaning': 'المعنى',
    'meaning_en': 'المعنى بالإنجليزية',
    'origin': 'الأصل',
    'root': 'الجذر',
    'famous': 'من أشهر من تسمّى به',
    'english_spelling': 'يُكتب بالإنجليزية',
    'share': 'مشاركة',
    'share_card': 'مشاركة كبطاقة',
    'copy': 'نسخ',
    'copied': 'تم النسخ',
    'fav_add': 'أضف للمفضلة',
    'fav_remove': 'إزالة من المفضلة',
    'similar': 'أسماء قريبة',
    'letter_title': 'أسماء تبدأ بحرف {l}',
    'names_n': '{n} اسم',
    'no_names': 'لا توجد أسماء بهذا الاختيار.',
    'suggest_title': 'اقترح لي اسماً',
    'suggest_sub': 'اختر النوع والحرف الأول، واضغط لتظهر لك أسماء مقترحة بمعانيها.',
    'any_letter': 'أي حرف',
    'suggest_btn': 'اقترح',
    'another': 'غيره',
    'fav_title': 'قائمتك المفضلة',
    'fav_sub': 'احفظ الأسماء التي تعجبك لتقارن بينها وتشاركها مع العائلة.',
    'fav_empty': 'لم تُضف أسماء بعد. اضغط على القلب في صفحة أي اسم.',
    'share_list': 'مشاركة القائمة',
    'settings': 'الإعدادات',
    'language': 'اللغة',
    'theme': 'المظهر',
    'theme_system': 'تلقائي',
    'theme_light': 'فاتح',
    'theme_dark': 'داكن',
    'about': 'عن التطبيق',
    'about_body':
        'معاني الأسماء مأخوذة من دلالة الكلمة في معاجم العربية وأصلها اللغوي، وراجعناها قدر الإمكان. لا يتضمن التطبيق أحكاماً شرعية ولا صفات شخصية أو أبراجاً. إن لم تجد اسماً يمكنك معرفة معناه بالذكاء الاصطناعي، مع تنبيه بأنه غير مراجَع.',
    'privacy': 'سياسة الخصوصية',
    'rate': 'قيّم التطبيق',
    'report': 'إبلاغ عن خطأ',
    'report_subject': 'إبلاغ عن معنى اسم — معاني الأسماء',
    'report_done': 'شكراً. أرسل الرسالة من تطبيق البريد لتصلنا.',
    'version': 'الإصدار {v}',
    'update_ready': 'تم تنزيل تحديث جديد',
    'restart': 'إعادة التشغيل',
    'share_footer': 'من تطبيق معاني الأسماء',
    'o_arabic': 'عربي',
    'o_quranic': 'عربي قرآني',
    'o_persian': 'فارسي',
    'o_turkish': 'تركي',
    'o_hebrew': 'عبري',
    'o_aramaic': 'آرامي',
    'o_greek': 'يوناني',
    'o_latin': 'لاتيني',
    'o_english': 'إنجليزي',
    'o_kurdish': 'كردي',
    'o_amazigh': 'أمازيغي',
    'o_other': 'غير عربي',
  },
  'en': {
    'app': 'Name Meanings',
    'share_app': 'Share the app',
    'share_app_text': 'Find the meaning and origin of Arabic and Muslim names:\n{url}',
    'tab_search': 'Search',
    'tab_browse': 'Names',
    'tab_suggest': 'Suggest',
    'tab_favorites': 'Favourites',
    'hero_title': 'Arabic Name Meanings',
    'hero_sub': 'Meaning, origin and root of Arabic and Islamic names, and whether they appear in the Quran.',
    'search_hint': 'Type a name in Arabic or English…',
    'recent': 'Recent searches',
    'clear': 'Clear',
    'name_of_day': 'Name of the day',
    'popular': 'Popular searches',
    'results': '{n} results',
    'by_meaning': 'Names meaning «{q}»',
    'not_found': '«{q}» is not in our reviewed list.',
    'ask_ai': 'Find its meaning with AI',
    'ai_unknown': 'The AI does not recognise this name. Check the spelling.',
    'ai_busy': 'The service is busy, try again in a moment.',
    'ai_offline': 'No internet connection.',
    'ai_failed': 'Could not get the meaning right now.',
    'ai_badge': 'AI',
    'ai_note': 'This meaning was written by AI and has not been reviewed yet; it may contain mistakes.',
    'loading': 'Loading names…',
    'load_error': 'Could not load the names. Please reopen the app.',
    'all': 'All',
    'boys': 'Boys',
    'girls': 'Girls',
    'male': 'Boy\'s name',
    'female': 'Girl\'s name',
    'unisex': 'Boy or girl',
    'quranic': 'In the Quran',
    'quran_only': 'Quranic names',
    'meaning': 'Meaning',
    'meaning_en': 'Meaning',
    'origin': 'Origin',
    'root': 'Root',
    'famous': 'Famous bearer',
    'english_spelling': 'English spelling',
    'share': 'Share',
    'share_card': 'Share as card',
    'copy': 'Copy',
    'copied': 'Copied',
    'fav_add': 'Add to favourites',
    'fav_remove': 'Remove from favourites',
    'similar': 'Similar names',
    'letter_title': 'Names starting with {l}',
    'names_n': '{n} names',
    'no_names': 'No names for this choice.',
    'suggest_title': 'Suggest a name',
    'suggest_sub': 'Pick boy or girl and a first letter, then tap to see names with their meanings.',
    'any_letter': 'Any letter',
    'suggest_btn': 'Suggest',
    'another': 'Another',
    'fav_title': 'Your shortlist',
    'fav_sub': 'Save the names you like to compare them and share with family.',
    'fav_empty': 'No names yet. Tap the heart on any name.',
    'share_list': 'Share the list',
    'settings': 'Settings',
    'language': 'Language',
    'theme': 'Theme',
    'theme_system': 'System',
    'theme_light': 'Light',
    'theme_dark': 'Dark',
    'about': 'About',
    'about_body':
        'Meanings come from the sense of the word in Arabic dictionaries and its linguistic origin, reviewed as far as possible. The app has no religious rulings, personality traits or horoscopes. If a name is missing you can ask the AI for its meaning, clearly marked as unreviewed.',
    'privacy': 'Privacy policy',
    'rate': 'Rate the app',
    'report': 'Report a mistake',
    'report_subject': 'Name meaning report — Name Meanings',
    'report_done': 'Thanks. Send the email from your mail app to reach us.',
    'version': 'Version {v}',
    'update_ready': 'A new update has been downloaded',
    'restart': 'Restart',
    'share_footer': 'From the Name Meanings app',
    'o_arabic': 'Arabic',
    'o_quranic': 'Quranic Arabic',
    'o_persian': 'Persian',
    'o_turkish': 'Turkish',
    'o_hebrew': 'Hebrew',
    'o_aramaic': 'Aramaic',
    'o_greek': 'Greek',
    'o_latin': 'Latin',
    'o_english': 'English',
    'o_kurdish': 'Kurdish',
    'o_amazigh': 'Amazigh',
    'o_other': 'Non-Arabic',
  },
};

const popularNames = ['محمد', 'فاطمة', 'ليان', 'عبدالله', 'جود', 'ريان', 'نورة', 'تيم', 'سلمان', 'لمى', 'يوسف', 'مريم'];

String tx(String lang, String key, [Map<String, String> args = const {}]) {
  var s = texts[lang]?[key] ?? texts['ar']![key] ?? key;
  args.forEach((k, v) => s = s.replaceAll('{$k}', v));
  return s;
}

/// Localised origin label for the dataset's English origin names.
String originLabel(String lang, String origin) {
  final o = origin.toLowerCase();
  final key = o.contains('quran')
      ? 'o_quranic'
      : o.contains('arab')
          ? 'o_arabic'
          : o.contains('pers')
              ? 'o_persian'
              : o.contains('turk')
                  ? 'o_turkish'
                  : o.contains('hebr')
                      ? 'o_hebrew'
                      : o.contains('aram')
                          ? 'o_aramaic'
                          : o.contains('greek')
                              ? 'o_greek'
                              : o.contains('latin')
                                  ? 'o_latin'
                                  : o.contains('engl')
                                      ? 'o_english'
                                      : o.contains('kurd')
                                          ? 'o_kurdish'
                                          : o.contains('amaz')
                                              ? 'o_amazigh'
                                              : 'o_other';
  return tx(lang, key);
}

extension Tr on BuildContext {
  String t(String key, [Map<String, String> args = const {}]) => tx(watch<AppState>().lang, key, args);
  String tr(String key, [Map<String, String> args = const {}]) => tx(read<AppState>().lang, key, args);
}
