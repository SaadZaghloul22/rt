/// Words that decide the answer in the German test: article and noun, the forms to look for, the Arabic.
class Word {
  final String german, arabic;
  final List<String> stems;
  const Word(this.german, this.stems, this.arabic);
}

const _raw = '''
das Grundgesetz|grundgesetz|الدستور الألماني
die Verfassung|verfassung|الدستور
das Grundrecht|grundrecht|الحق الأساسي
die Meinungsfreiheit|meinungsfreiheit|حرية الرأي
die Meinung|meinung|الرأي
die Religionsfreiheit|religionsfreiheit|حرية الدين
die Pressefreiheit|pressefreiheit|حرية الصحافة
die Versammlungsfreiheit|versammlungsfreiheit|حرية التجمع
die Menschenwürde|menschenwürde|كرامة الإنسان
die Gleichbehandlung|gleichbehandlung|المساواة في المعاملة
das Gesetz|gesetz|القانون
der Rechtsstaat|rechtsstaat|دولة القانون
das Recht|recht|الحق أو القانون
die Pflicht|pflicht|الواجب
das Gericht|gericht|المحكمة
das Arbeitsgericht|arbeitsgericht|محكمة العمل
das Bundesverfassungsgericht|bundesverfassungsgericht|المحكمة الدستورية
der Richter|richter,richterin|القاضي
der Rechtsanwalt|rechtsanwalt,rechtsanwältin,anwalt,anwältin|المحامي
der Prozess|prozess|المحاكمة
die Straftat|straftat|الجريمة
die Freiheitsstrafe|freiheitsstrafe|عقوبة السجن
die Geldstrafe|geldstrafe|الغرامة المالية
die Todesstrafe|todesstrafe|عقوبة الإعدام
die Polizei|polizei|الشرطة
die Regierung|regierung|الحكومة
die Bundesregierung|bundesregierung|الحكومة الاتحادية
der Bundestag|bundestag|البرلمان الألماني
der Bundesrat|bundesrat|مجلس الولايات
die Bundesversammlung|bundesversammlung|الجمعية التي تنتخب الرئيس
der Bundeskanzler|bundeskanzler,bundeskanzlerin|المستشار الاتحادي
der Bundespräsident|bundespräsident,bundespräsidentin|الرئيس الاتحادي
der Ministerpräsident|ministerpräsident,ministerpräsidentin|رئيس وزراء الولاية
der Minister|minister,ministerin|الوزير
das Ministerium|ministerium,ministerien|الوزارة
das Bundesland|bundesland,bundesländer|الولاية
die Landeshauptstadt|landeshauptstadt|عاصمة الولاية
der Landtag|landtag|برلمان الولاية
der Landkreis|landkreis|المقاطعة
die Gemeinde|gemeinde|البلدية
der Bürgermeister|bürgermeister,bürgermeisterin|رئيس البلدية
der Bürger|bürger,bürgerin|المواطن
der Einwohner|einwohner,einwohnerin|الساكن
der Staatsangehörige|staatsangehörige|حامل الجنسية
das Volk|volk,volke,volkes|الشعب
der Staat|staat|الدولة
der Bundesstaat|bundesstaat|دولة اتحادية
die Staatsgewalt|staatsgewalt|سلطة الدولة
die Gewalt|gewalt|السلطة أو القوة
das Staatsoberhaupt|staatsoberhaupt|رئيس الدولة
die Wahl|wahl,wahlen|الانتخابات
die Bundestagswahl|bundestagswahl|انتخابات البرلمان
wählen|wählen,wählt,gewählt|ينتخب
das Wahlrecht|wahlrecht|حق الانتخاب
der Wähler|wähler,wählerin|الناخب
der Wahlhelfer|wahlhelfer,wahlhelferin|مساعد الانتخابات
die Stimme|stimme|الصوت
die Zweitstimme|zweitstimme|الصوت الثاني (للحزب)
die Partei|partei|الحزب
die Opposition|opposition|المعارضة
die Fraktion|fraktion|الكتلة البرلمانية
die Koalition|koalition|الائتلاف
der Abgeordnete|abgeordnete|النائب
die Mehrheit|mehrheit|الأغلبية
das Parlament|parlament|البرلمان
der Nationalsozialismus|nationalsozialismus|النازية
der Nationalsozialist|nationalsozialist|النازي
die Diktatur|diktatur|الدكتاتورية
die Demokratie|demokratie|الديمقراطية
der Krieg|krieg|الحرب
der Weltkrieg|weltkrieg|الحرب العالمية
die Mauer|mauer|الجدار
die Besatzungszone|besatzungszone|منطقة الاحتلال
die Wiedervereinigung|wiedervereinigung|إعادة التوحيد
die Einheit|einheit|الوحدة
der Aufstand|aufstand|الانتفاضة
die Demonstration|demonstration|المظاهرة
das Nachbarland|nachbarland|البلد الجار
die Grenze|grenze|الحدود
der Vertrag|vertrag,verträge|المعاهدة أو العقد
das Mitglied|mitglied|العضو
der Arbeitnehmer|arbeitnehmer,arbeitnehmerin|العامل أو الموظف
der Arbeitgeber|arbeitgeber,arbeitgeberin|صاحب العمل
die Gewerkschaft|gewerkschaft|النقابة
der Betriebsrat|betriebsrat|مجلس العاملين
die Kündigung|kündigung,gekündigt|الفصل أو إنهاء العقد
die Kündigungsfrist|kündigungsfrist|مهلة إنهاء العقد
die Krankenversicherung|krankenversicherung|التأمين الصحي
die Sozialversicherung|sozialversicherung|التأمين الاجتماعي
die Arbeitslosenversicherung|arbeitslosenversicherung|تأمين البطالة
die Pflegeversicherung|pflegeversicherung|تأمين الرعاية
die Rentenversicherung|rentenversicherung|تأمين التقاعد
die Steuer|steuer|الضريبة
die Steuererklärung|steuererklärung|الإقرار الضريبي
die Kirchensteuer|kirchensteuer|ضريبة الكنيسة
das Finanzamt|finanzamt|دائرة الضرائب
das Standesamt|standesamt|مكتب الأحوال المدنية
das Einwohnermeldeamt|einwohnermeldeamt|مكتب تسجيل السكان
das Ordnungsamt|ordnungsamt|دائرة النظام العام
das Jugendamt|jugendamt|مكتب رعاية الشباب
die Behörde|behörde|الدائرة الحكومية
der Antrag|antrag|الطلب
der Einspruch|einspruch|الاعتراض على الضرائب
der Widerspruch|widerspruch|الاعتراض
das Ehepaar|ehepaar|الزوجان
verheiratet|verheiratet|متزوج
heiraten|heiraten|يتزوج
die Scheidung|scheidung,ehescheidung,scheiden|الطلاق
die Eltern|eltern|الوالدان
das Kind|kind,kinder|الطفل
die Erziehung|erziehung,kindererziehung|التربية
der Kindergarten|kindergarten|روضة الأطفال
die Schulpflicht|schulpflicht|إلزامية المدرسة
das Abitur|abitur|الثانوية العامة
die Volkshochschule|volkshochschule|مدرسة تعليم الكبار
volljährig|volljährig|بالغ قانونيًا
der Nachbar|nachbar,nachbarin|الجار
die Hausordnung|hausordnung|نظام البيت
der Feiertag|feiertag|يوم العطلة
Weihnachten|weihnachten|عيد الميلاد
Ostern|ostern|عيد الفصح
die Flagge|flagge,landesflagge|العلم
das Wappentier|wappentier|حيوان الشعار
die Auslegung|auslegung|التفسير
zuständig|zuständig|مسؤول أو مختص
die Diskriminierung|diskriminierung|التمييز
die Toleranz|toleranz|التسامح
die Zwangsarbeit|zwangsarbeit|العمل القسري
das Ehrenamt|ehrenamt,ehrenamtlich|العمل التطوعي
das Asyl|asyl|اللجوء
der Migrant|migrant,migrantin|المهاجر
der Gastarbeiter|gastarbeiter,gastarbeiterin|العامل الضيف
der Holocaust|holocaust|المحرقة
die Synagoge|synagoge|كنيس اليهود
jüdisch|jüdisch|يهودي
die Wirtschaft|wirtschaft|الاقتصاد
die Marktwirtschaft|marktwirtschaft|اقتصاد السوق
die Planwirtschaft|planwirtschaft|الاقتصاد المخطط
die Umsatzsteuer|umsatzsteuer|ضريبة المبيعات
das Gehalt|gehalt|الراتب
die Rechnung|rechnung|الفاتورة
die Stelle|stelle|الوظيفة
sich bewerben|bewirbt,beworben|يتقدم إلى وظيفة
die Aufgabe|aufgabe|المهمة
die Abkürzung|abkürzung|الاختصار
die Staatsform|staatsform|شكل الدولة
die Wirtschaftsform|wirtschaftsform|النظام الاقتصادي
der Erwerbstätige|erwerbstätige|العامل
der Schöffe|schöffe,schöffin,gerichtsschöffe,gerichtsschöffin|القاضي المتطوع
die Leistung|leistung|الإنجاز
abschaffen|abschaffen|يلغي
antisemitisch|antisemitisch,antisemitisches|معادٍ لليهود
das Verhalten|verhalten|السلوك
sich erinnern|erinnern,erinnert,erinnerte|يذكّر أو يتذكر
der Beitritt|beitritt|الانضمام
nennen|nennt,nannte,genannt|يسمي
heißen|heißt,hieß|اسمه أو يسمى
das Erziehungsproblem|erziehungsprobleme|مشكلة تربية
die Gründung|gründung|التأسيس
gründen|gegründet,gründungsmitglied|يؤسس
umziehen|umziehen|ينتقل إلى سكن آخر
sich anmelden|anmelden|يسجّل
die Religion|religion|الدين
die Jugendlichen|jugendliche|الشباب
schwanger|schwanger|حامل
verboten|verboten,verbot,verbietet,verbieten|ممنوع أو يمنع
erlaubt|erlaubt|مسموح
geheim|geheim|سري
bedeuten|bedeutet|يعني
gehören|gehört,gehören|ينتمي إلى
nicht|nicht|لا أو ليس. انتبه لها!
kein|kein,keine|ليس أو لا يوجد. انتبه لها!
wer|wer|من
wen|wen|مَن (مفعول به)
wann|wann|متى
wo|wo|أين
warum|warum|لماذا
welcher|welche,welches,welcher,welchen,welchem|أي
''';

final List<Word> glossary = [
  for (final line in _raw.trim().split('\n'))
    if (line.split('|') case [final g, final s, final a]) Word(g, s.split(','), a),
];

final Map<String, Word> _byStem = {for (final w in glossary) for (final s in w.stems) s: w};

/// The word behind a form in a question, for example "Bundesländern" or "Grundgesetzes".
Word? lookUp(String token) {
  final t = token.toLowerCase();
  if (_byStem[t] case final w?) return w;
  // A longer form: the longest stem that leaves only an ending.
  for (var cut = 1; cut <= 3 && t.length - cut >= 5; cut++) {
    final end = t.substring(t.length - cut);
    if (_byStem[t.substring(0, t.length - cut)] case final w? when const {'e', 'n', 's', 'en', 'er', 'es', 'em', 'nen', 'ern'}.contains(end)) return w;
  }
  return null;
}
