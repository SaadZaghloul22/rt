import 'geo.dart';

/// Search helpers for the world index: Arabic-aware normalisation and an
/// Arabic → English job-term dictionary, since most ads are in English.

String normalize(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[ً-ْٰـ]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[^\p{L}\p{N}+#.& ]+', unicode: true), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Field keys used by the index, with Arabic and English labels.
const Map<String, List<String>> categories = {
  'tech': ['تقنية المعلومات', 'IT & software'],
  'engineering': ['هندسة', 'Engineering'],
  'healthcare': ['رعاية صحية', 'Healthcare'],
  'finance': ['محاسبة ومالية', 'Finance & accounting'],
  'sales': ['مبيعات', 'Sales'],
  'marketing': ['تسويق', 'Marketing'],
  'hospitality': ['ضيافة وفنادق', 'Hospitality'],
  'logistics': ['لوجستيات وإمداد', 'Logistics'],
  'admin': ['إداري وخدمة عملاء', 'Admin & support'],
  'hr': ['موارد بشرية', 'HR'],
  'design': ['تصميم', 'Design'],
  'education': ['تعليم', 'Education'],
  'legal': ['قانون', 'Legal'],
  'beauty': ['تجميل وعناية', 'Beauty'],
  'other': ['تخصصات أخرى', 'Other'],
};

String categoryName(String key, String lang) {
  final c = categories[key];
  return c == null ? '' : (lang == 'ar' ? c[0] : c[1]);
}

/// Job type codes from the index (F/P/C/I).
String typeName(String code, String lang) {
  const ar = {'F': 'دوام كامل', 'P': 'دوام جزئي', 'C': 'عقد', 'I': 'تدريب'};
  const en = {'F': 'Full-time', 'P': 'Part-time', 'C': 'Contract', 'I': 'Internship'};
  return (lang == 'ar' ? ar : en)[code] ?? '';
}

/// Search text for one job: title, company, place, field and country names in
/// both languages, so "دبي", "Dubai", "محاسبة" or "finance" all find it.
String buildHay(String title, String company, String location, String category, String country) {
  final cat = categories[category];
  final names = countryNames[country];
  return ' ${normalize('$title $company $location ${cat?.join(' ') ?? ''} ${names?.join(' ') ?? ''}')} ';
}

/// Arabic job words (normalised stems) → English words found in ads.
const Map<String, List<String>> _arEn = {
  'محاسب': ['accountant', 'accounting', 'accounts', 'bookkeep'],
  'مالي': ['finance', 'financial'],
  'ماليه': ['finance', 'financial'],
  'مراجع': ['audit', 'auditor'],
  'مدقق': ['audit', 'auditor'],
  'تدقيق': ['audit'],
  'ضريب': ['tax'],
  'مهندس': ['engineer'],
  'هندس': ['engineer', 'engineering'],
  'مدني': ['civil'],
  'معماري': ['architect'],
  'كهربا': ['electrical', 'electrician'],
  'ميكانيك': ['mechanical', 'mechanic'],
  'مساح': ['surveyor'],
  'انشاء': ['construction'],
  'مبيعات': ['sales'],
  'بائع': ['sales', 'retail'],
  'مندوب': ['sales', 'representative', 'rep'],
  'تسويق': ['marketing'],
  'مسوق': ['marketing'],
  'سائق': ['driver'],
  'توصيل': ['delivery', 'courier'],
  'ممرض': ['nurse', 'nursing'],
  'تمريض': ['nurse', 'nursing'],
  'طبيب': ['doctor', 'physician'],
  'دكتور': ['doctor', 'physician'],
  'صيدل': ['pharmacist', 'pharmacy'],
  'اسنان': ['dental', 'dentist'],
  'اخصائي': ['specialist'],
  'علاج طبيعي': ['physiotherap', 'physical therap'],
  'معلم': ['teacher'],
  'مدرس': ['teacher', 'tutor'],
  'تعليم': ['education', 'teacher'],
  'محاضر': ['lecturer'],
  'مصمم': ['designer'],
  'تصميم': ['design'],
  'جرافيك': ['graphic'],
  'مبرمج': ['developer', 'programmer', 'software'],
  'برمج': ['software', 'developer'],
  'مطور': ['developer'],
  'تطبيقات': ['mobile', 'app'],
  'شبكات': ['network'],
  'امن معلومات': ['security'],
  'سيبراني': ['cyber', 'security'],
  'بيانات': ['data'],
  'تحليل': ['analyst', 'analysis'],
  'محلل': ['analyst'],
  'دعم فني': ['support', 'technical'],
  'فني': ['technician'],
  'محامي': ['lawyer', 'legal', 'counsel', 'attorney'],
  'قانون': ['legal'],
  'موارد بشريه': ['hr', 'human resources'],
  'توظيف': ['recruit', 'talent'],
  'سكرتير': ['secretary', 'assistant'],
  'اداري': ['admin', 'administrative'],
  'مساعد': ['assistant'],
  'مدير': ['manager', 'director', 'head'],
  'مشرف': ['supervisor'],
  'رئيس': ['head', 'lead', 'chief'],
  'استقبال': ['receptionist', 'front desk', 'front office'],
  'خدمه عملاء': ['customer service', 'customer support', 'customer success'],
  'عملاء': ['customer'],
  'كاشير': ['cashier'],
  'طباخ': ['cook', 'chef'],
  'شيف': ['chef'],
  'مطبخ': ['kitchen'],
  'نادل': ['waiter', 'server'],
  'فندق': ['hotel'],
  'ضيافه': ['hospitality'],
  'امن': ['security'],
  'حارس': ['guard', 'security'],
  'مخزن': ['warehouse', 'store', 'inventory'],
  'مستودع': ['warehouse'],
  'لوجست': ['logistics'],
  'شحن': ['shipping', 'freight'],
  'امداد': ['supply chain'],
  'مشتريات': ['procurement', 'purchasing', 'buyer'],
  'عامل': ['worker', 'helper', 'labour'],
  'نجار': ['carpenter'],
  'سباك': ['plumber'],
  'لحام': ['welder'],
  'تكييف': ['hvac'],
  'سلامه': ['safety', 'hse'],
  'جوده': ['quality', 'qa', 'qc'],
  'مشروع': ['project'],
  'مشاريع': ['project'],
  'عقار': ['real estate', 'property'],
  'تجميل': ['beauty', 'cosmet'],
  'كوافير': ['hair', 'stylist'],
  'حلاق': ['barber'],
  'مترجم': ['translator', 'interpreter'],
  'ترجمه': ['translat'],
  'محتوي': ['content'],
  'كاتب': ['writer', 'copywriter'],
  'صحفي': ['journalist', 'editor'],
  'مدرب': ['trainer', 'coach'],
  'مستشار': ['consultant', 'advisor'],
  'بنك': ['bank'],
  'مصرف': ['bank'],
  'تامين': ['insurance'],
  'اتصالات': ['telecom'],
  'نفط': ['oil'],
  'غاز': ['gas'],
  'بترول': ['petroleum', 'oil'],
  'طيران': ['aviation', 'airline'],
  'مضيف': ['cabin crew', 'flight attendant'],
  'تدريب': ['intern', 'trainee', 'training'],
  'متدرب': ['intern', 'trainee'],
  'خريج': ['graduate', 'junior', 'entry'],
  'حديث التخرج': ['graduate', 'junior', 'entry'],
  'عن بعد': ['remote'],
  'دوام جزئي': ['part-time', 'part time'],
  'جزئي': ['part-time', 'part time'],
  'اول': ['senior'],
  'كبير': ['senior'],
  'مبتدي': ['junior', 'entry'],
};

const _stop = {'and', 'or', 'of', 'the', 'in', 'for', 'at', 'a', 'an', 'job', 'jobs', 'وظيفه', 'وظايف', 'وظائف', 'في', 'من', 'و', 'عمل', 'شغل'};

/// The query as groups of alternatives: a job matches a group when its search
/// text contains any of the group's words. Arabic words add their English terms.
List<List<String>> queryGroups(String query) {
  var q = normalize(query);
  if (q.isEmpty) return const [];
  final groups = <List<String>>[];
  // two-word Arabic phrases first ("خدمه عملاء", "موارد بشريه", "عن بعد")
  for (final phrase in _arEn.keys.where((k) => k.contains(' '))) {
    if (q.contains(phrase)) {
      groups.add([phrase, ..._arEn[phrase]!]);
      q = q.replaceAll(phrase, ' ');
    }
  }
  for (var w in q.split(' ')) {
    if (w.length < 2 || _stop.contains(w)) continue;
    final arabic = RegExp('[؀-ۿ]').hasMatch(w);
    if (arabic && w.length > 4 && w.startsWith('ال')) w = w.substring(2);
    final alts = <String>{w};
    if (arabic) {
      for (final e in _arEn.entries) {
        if (e.key.contains(' ')) continue;
        if (w.startsWith(e.key) || (w.length >= 3 && e.key.startsWith(w))) alts.addAll(e.value);
      }
      // feminine / plural endings: محاسبه، مهندسين، معلمات
      for (final end in ['ه', 'ين', 'ون', 'ات']) {
        if (w.length > end.length + 2 && w.endsWith(end)) alts.add(w.substring(0, w.length - end.length));
      }
    }
    groups.add(alts.toList());
  }
  return groups;
}

/// Display name of an index source code.
String sourceName(String code, String lang) => switch (code) {
      'gh' => 'Greenhouse',
      'lever' => 'Lever',
      'ashby' => 'Ashby',
      'sr' => 'SmartRecruiters',
      'wk' => 'Workable',
      'rc' => 'Recruitee',
      'an' => 'Arbeitnow',
      'rm' => 'Remotive',
      'jcy' => 'Jobicy',
      'hm' => 'Himalayas',
      'rok' => 'Remote OK',
      'muse' => 'The Muse',
      'fursa' => lang == 'ar' ? 'فرص — jobs.maelumatii.com' : 'Fursa — jobs.maelumatii.com',
      _ => code,
    };
