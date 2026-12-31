import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../core/theme.dart';
import '../engine/frac.dart';
import '../engine/heirs.dart';
import '../engine/land.dart';
import '../engine/solver.dart';
import '../l10n/strings.dart';
import '../paper/paper.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// A piece of land to print beside the shares.
class Land {
  final double area;
  final LandUnit unit;
  final double price;
  const Land({required this.area, this.unit = LandUnit.metre, this.price = 0});

  double get metres => area * unit.metres;
}

String shareName(String lang, HeirShare h) => '${heirName(lang, h.heir, h.count)}${h.count > 1 ? ' (${h.count})' : ''}';

/// "3 قيراط و12 سهم"
String qiratText(String lang, Qirats q) {
  final parts = [
    if (q.qirat > 0 || q.sahm == 0) tx(lang, 'q_part', {'n': '${q.qirat}'}),
    if (q.sahm > 0) tx(lang, 's_part', {'n': money(q.sahm)}),
  ];
  return parts.join(tx(lang, 'and_join'));
}

/// "52.5 م²", or feddans, qirats and sahms for Egyptian land.
String areaText(String lang, LandShare s) {
  final e = s.egyptian;
  final metres = tx(lang, 'm2', {'n': money(s.metres)});
  if (e == null) return metres;
  final parts = [
    if (e.feddan > 0) tx(lang, 'f_part', {'n': '${e.feddan}'}),
    if (e.qirat > 0) tx(lang, 'q_part', {'n': '${e.qirat}'}),
    if (e.sahm > 0) tx(lang, 's_part', {'n': money(e.sahm)}),
  ];
  return parts.isEmpty ? metres : parts.join(tx(lang, 'and_join'));
}

String percentText(Frac f) => '${fmt(double.parse((f.value * 100).toStringAsFixed(2)))}%';

/// The whole division on paper: shares, amounts, land, who is excluded and why.
PaperDoc reportOf(String lang, Solution s, Estate estate, {Land? land, required String Function(HeirShare) reason, DateTime? now}) {
  String t(String k, [Map<String, String> a = const {}]) => tx(lang, k, a);
  final inherit = s.heirs.where((h) => h.inherits).toList();
  final excluded = s.heirs.where((h) => !h.inherits).toList();
  final hasMoney = estate.net > 0;
  final p = PaperBuilder(title: t('result'), rtl: lang == 'ar', pageLabel: (a, b) => t('pdf_page', {'p': '$a', 'n': '$b'}))
    ..banner(t('result'), small: t(s.school == School.saudi ? 'law_saudi_full' : 'law_egypt_full'), color: AppColors.indigo);
  p.pair([
    if (hasMoney) ...[
      (t('net_estate'), 11.5, FontWeight.w600, p.muted),
      (money(estate.net), 20, FontWeight.w800, null),
    ] else
      (t('app'), 13, FontWeight.w700, null),
  ], [
    (t('base', {'asl': '${s.asl}'}), 12.5, FontWeight.w700, null),
    if (s.awlTo != null) (t('awl_to', {'n': '${s.awlTo}'}), 12, FontWeight.w400, null),
    if (s.base != (s.awlTo ?? s.asl)) (t('tashih', {'n': '${s.base}'}), 12, FontWeight.w400, null),
    (DateFormat('yyyy/MM/dd', 'en').format(now ?? DateTime.now()), 11.5, FontWeight.w400, p.muted),
  ]);
  p.gap(4);
  const end = TextAlign.end;
  const mid = TextAlign.center;
  p.table(
    color: AppColors.indigo,
    size: 11.5,
    header: [
      PaperCell(t('pdf_heir'), flex: 3.2),
      PaperCell(t('pdf_share'), flex: 1.4, align: mid),
      PaperCell(t('pdf_percent'), flex: 1.5, align: mid),
      PaperCell(t('pdf_siham'), flex: 1.3, align: mid),
      if (hasMoney) PaperCell(t('pdf_amount'), flex: 2.2, align: end),
      if (hasMoney) PaperCell(t('pdf_each'), flex: 2.2, align: end),
    ],
    rows: [
      for (final h in inherit)
        [
          PaperCell('${shareName(lang, h)}\n${reason(h)}', flex: 3.2, weight: FontWeight.w600),
          PaperCell(ltr('${h.share}'), flex: 1.4, align: mid, weight: FontWeight.w800),
          PaperCell(percentText(h.share), flex: 1.5, align: mid),
          PaperCell('${s.siham(h)}', flex: 1.3, align: mid),
          if (hasMoney) PaperCell(money(estate.net * h.share.value), flex: 2.2, align: end, weight: FontWeight.w700),
          if (hasMoney) PaperCell(money(estate.net * h.perPerson.value), flex: 2.2, align: end),
        ],
    ],
  );
  if (land != null && land.area > 0) {
    p
      ..gap(4)
      ..text(t('land'), size: 15, weight: FontWeight.w800)
      ..text(t('land_total', {'v': areaText(lang, landShare(Frac.one, land.area, land.unit))}), size: 11.5, color: p.muted, after: 6)
      ..table(
        color: AppColors.indigo,
        size: 11.5,
        header: [
          PaperCell(t('pdf_heir'), flex: 3),
          PaperCell(t('pdf_qirat'), flex: 3),
          PaperCell(t('pdf_area'), flex: 3),
          if (land.price > 0) PaperCell(t('pdf_amount'), flex: 2.2, align: end),
        ],
        rows: [
          for (final h in inherit)
            [
              PaperCell(shareName(lang, h), flex: 3, weight: FontWeight.w600),
              PaperCell(qiratText(lang, propertyQirats(h.share)), flex: 3),
              PaperCell(areaText(lang, landShare(h.share, land.area, land.unit)), flex: 3, weight: FontWeight.w700),
              if (land.price > 0) PaperCell(money(land.metres * land.price * h.share.value), flex: 2.2, align: end),
            ],
        ],
      )
      ..text(t('land_note'), size: 10.5, color: p.muted, after: 8);
  }
  if (excluded.isNotEmpty) {
    p.text(t('blocked_list'), size: 13.5, weight: FontWeight.w800);
    for (final h in excluded) {
      p.text('• ${shareName(lang, h)}: ${reason(h)}', size: 11.5, after: 2);
    }
    p.gap(8);
  }
  if (s.notes.isNotEmpty || estate.willCapped) {
    p.text(t('notes'), size: 13.5, weight: FontWeight.w800);
    if (estate.willCapped) p.text('• ${t('will_capped')}', size: 11, after: 2);
    for (final n in s.notes) {
      p.text('• ${noteText(lang, n)}', size: 11, after: 2);
    }
    p.gap(8);
  }
  p
    ..text(t('disclaimer'), size: 10.5, color: p.muted, after: 6)
    ..text(t('app'), size: 10, color: p.muted, align: TextAlign.center, after: 0);
  return p.build();
}

Future<void> sharePdf(PaperDoc doc) async {
  final Uint8List bytes = await doc.pdf();
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: 'application/pdf')],
    fileNameOverrides: const ['mawarith.pdf'],
    title: doc.title,
  ));
}
