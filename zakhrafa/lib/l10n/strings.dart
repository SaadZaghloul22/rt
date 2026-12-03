import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';

const Map<String, Map<String, String>> texts = {
  'ar': {
    'app': 'زخرفة الأسماء',
    'tab_decorate': 'زخرفة',
    'tab_symbols': 'رموز',
    'tab_saved': 'المحفوظة',
    'hero_title': 'زخرفة الأسماء والكتابة',
    'hero_sub': 'اكتب اسمك بالعربي أو بالإنجليزي، واختر الزخرفة وانسخها للعبة أو الإنستغرام أو الواتساب.',
    'input_hint': 'اكتب الاسم هنا…',
    'try': 'جرّب:',
    'results': '{n} زخرفة',
    'copied': 'تم النسخ — الصقه في اللعبة أو التطبيق',
    'copy': 'نسخ',
    'share': 'مشاركة',
    'save': 'حفظ',
    'unsave': 'إزالة',
    'chars': '{n} حرف',
    'empty_input': 'اكتب اسماً لتظهر لك الزخارف.',
    'symbols_title': 'رموز للنسخ',
    'symbols_sub': 'اضغط على أي رمز لنسخه، وأضفه لاسمك.',
    'g_hearts': 'قلوب',
    'g_stars': 'نجوم',
    'g_frames': 'أقواس وإطارات',
    'g_flowers': 'ورود',
    'g_arrows': 'أسهم',
    'g_crowns': 'تيجان وأسلحة',
    'g_arabic': 'رموز عربية',
    'g_misc': 'متنوعة',
    'saved_title': 'الزخارف المحفوظة',
    'saved_empty': 'لم تحفظ أي زخرفة بعد. اضغط على النجمة بجانب أي زخرفة.',
    'add_to_input': 'أضف للاسم',
    'settings': 'الإعدادات',
    'language': 'اللغة',
    'theme': 'المظهر',
    'theme_system': 'تلقائي',
    'theme_light': 'فاتح',
    'theme_dark': 'داكن',
    'about': 'عن التطبيق',
    'about_body':
        'يعمل التطبيق بالكامل بدون إنترنت ولا يجمع أي بيانات. تظهر الزخارف في أغلب الألعاب والتطبيقات، وقد لا تدعم بعض الألعاب كل الرموز؛ جرّب أكثر من شكل.',
    'privacy': 'سياسة الخصوصية',
    'rate': 'قيّم التطبيق',
    'version': 'الإصدار {v}',
    'update_ready': 'تم تنزيل تحديث جديد',
    'restart': 'إعادة التشغيل',
    'share_footer': 'زخرفتها بتطبيق زخرفة الأسماء',
  },
  'en': {
    'app': 'Fancy Text',
    'tab_decorate': 'Decorate',
    'tab_symbols': 'Symbols',
    'tab_saved': 'Saved',
    'hero_title': 'Fancy Text & Name Styles',
    'hero_sub': 'Type a name in English or Arabic, pick a style and copy it for games, Instagram or WhatsApp.',
    'input_hint': 'Type a name…',
    'try': 'Try:',
    'results': '{n} styles',
    'copied': 'Copied — paste it in your game or app',
    'copy': 'Copy',
    'share': 'Share',
    'save': 'Save',
    'unsave': 'Remove',
    'chars': '{n} chars',
    'empty_input': 'Type a name to see the styles.',
    'symbols_title': 'Symbols to copy',
    'symbols_sub': 'Tap any symbol to copy it and add it to your name.',
    'g_hearts': 'Hearts',
    'g_stars': 'Stars',
    'g_frames': 'Brackets & frames',
    'g_flowers': 'Flowers',
    'g_arrows': 'Arrows',
    'g_crowns': 'Crowns & swords',
    'g_arabic': 'Arabic signs',
    'g_misc': 'Misc',
    'saved_title': 'Saved styles',
    'saved_empty': 'Nothing saved yet. Tap the star next to any style.',
    'add_to_input': 'Add to name',
    'settings': 'Settings',
    'language': 'Language',
    'theme': 'Theme',
    'theme_system': 'System',
    'theme_light': 'Light',
    'theme_dark': 'Dark',
    'about': 'About',
    'about_body':
        'The app works fully offline and collects no data. Styles show in most games and apps; some games do not support every symbol, so try a few.',
    'privacy': 'Privacy policy',
    'rate': 'Rate the app',
    'version': 'Version {v}',
    'update_ready': 'A new update has been downloaded',
    'restart': 'Restart',
    'share_footer': 'Styled with the Fancy Text app',
  },
};

const sampleNames = ['محمد', 'نورة', 'سلطان', 'لمى', 'Ahmed', 'Sara'];

String tx(String lang, String key, [Map<String, String> args = const {}]) {
  var s = texts[lang]?[key] ?? texts['ar']![key] ?? key;
  args.forEach((k, v) => s = s.replaceAll('{$k}', v));
  return s;
}

extension Tr on BuildContext {
  String t(String key, [Map<String, String> args = const {}]) => tx(watch<AppState>().lang, key, args);
  String tr(String key, [Map<String, String> args = const {}]) => tx(read<AppState>().lang, key, args);
}
