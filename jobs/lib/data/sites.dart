/// Countries the search targets and the job sites the app opens searches on.
/// The app only builds search links: listings stay on the sites themselves.
class Country {
  final String code;
  final String ar;
  final String en;
  final String flag;
  final String bayt;
  final String indeed;
  final String naukri;
  const Country(this.code, this.ar, this.en, this.flag, {required this.bayt, this.indeed = '', required this.naukri});
  String name(String lang) => lang == 'ar' ? ar : en;
}

const countries = [
  Country('SA', 'السعودية', 'Saudi Arabia', '🇸🇦', bayt: 'saudi-arabia', indeed: 'sa', naukri: 'saudi-arabia'),
  Country('AE', 'الإمارات', 'United Arab Emirates', '🇦🇪', bayt: 'uae', indeed: 'ae', naukri: 'uae'),
  Country('QA', 'قطر', 'Qatar', '🇶🇦', bayt: 'qatar', indeed: 'qa', naukri: 'qatar'),
  Country('KW', 'الكويت', 'Kuwait', '🇰🇼', bayt: 'kuwait', indeed: 'kw', naukri: 'kuwait'),
  Country('OM', 'عُمان', 'Oman', '🇴🇲', bayt: 'oman', indeed: 'om', naukri: 'oman'),
  Country('BH', 'البحرين', 'Bahrain', '🇧🇭', bayt: 'bahrain', indeed: 'bh', naukri: 'bahrain'),
  Country('EG', 'مصر', 'Egypt', '🇪🇬', bayt: 'egypt', indeed: 'eg', naukri: 'egypt'),
  Country('JO', 'الأردن', 'Jordan', '🇯🇴', bayt: 'jordan', naukri: 'jordan'),
];

Country countryByCode(String code) => countries.firstWhere((c) => c.code == code, orElse: () => countries.first);

class JobSite {
  final String id;
  final String name;
  final String Function(String query, Country c) build;
  final bool Function(Country c) available;
  const JobSite(this.id, this.name, this.build, this.available);
}

String _slug(String q) => q
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')
    .replaceAll(RegExp(r'-+'), '-')
    .replaceAll(RegExp(r'^-|-$'), '');

String _q(String s) => Uri.encodeQueryComponent(s.trim());

bool _always(Country c) => true;

final jobSites = <JobSite>[
  JobSite('linkedin', 'LinkedIn', (q, c) => 'https://www.linkedin.com/jobs/search/?keywords=${_q(q)}&location=${_q(c.en)}', _always),
  JobSite('bayt', 'Bayt', (q, c) {
    final s = _slug(q);
    final lang = RegExp(r'[\u0600-\u06FF]').hasMatch(q) ? 'ar' : 'en';
    return s.isEmpty ? 'https://www.bayt.com/$lang/${c.bayt}/jobs/' : 'https://www.bayt.com/$lang/${c.bayt}/jobs/$s-jobs/';
  }, _always),
  JobSite('indeed', 'Indeed', (q, c) => 'https://${c.indeed}.indeed.com/jobs?q=${_q(q)}', (c) => c.indeed.isNotEmpty),
  JobSite('naukrigulf', 'Naukrigulf', (q, c) {
    final s = _slug(q);
    return s.isEmpty ? 'https://www.naukrigulf.com/jobs-in-${c.naukri}' : 'https://www.naukrigulf.com/$s-jobs-in-${c.naukri}';
  }, _always),
  JobSite('google', 'Google Jobs', (q, c) => 'https://www.google.com/search?q=${_q('$q jobs ${c.en}')}&ibp=htl;jobs', _always),
  JobSite('wuzzuf', 'Wuzzuf', (q, c) => 'https://wuzzuf.net/search/jobs/?q=${_q(q)}', (c) => c.code == 'EG'),
  JobSite('jadarat', 'جدارات Jadarat', (q, c) => 'https://jadarat.sa/', (c) => c.code == 'SA'),
];
