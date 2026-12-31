import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../engine/land.dart';
import '../engine/solver.dart';
import '../l10n/strings.dart';
import '../services/report.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

/// Each heir's part of a piece of land or a building, by area and by qirat.
class LandScreen extends StatefulWidget {
  final Solution solution;
  final Estate estate;
  const LandScreen({super.key, required this.solution, required this.estate});

  @override
  State<LandScreen> createState() => _LandScreenState();
}

class _LandScreenState extends State<LandScreen> {
  final _area = TextEditingController();
  final _price = TextEditingController();
  late LandUnit _unit = widget.solution.school.name == 'egypt' ? LandUnit.feddan : LandUnit.metre;

  @override
  void dispose() {
    _area.dispose();
    _price.dispose();
    super.dispose();
  }

  Land get _land => Land(area: parseNum(_area.text) ?? 0, unit: _unit, price: parseNum(_price.text) ?? 0);

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<AppState>().lang;
    final land = _land;
    final has = land.area > 0;
    final heirs = widget.solution.heirs.where((h) => h.inherits).toList();
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: .62);
    Widget field(TextEditingController c, String label, Key key) => TextField(
          key: key,
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹.,٫٬]'))],
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: label),
        );
    return Scaffold(
      appBar: AppBar(title: Text(context.t('land'))),
      body: ListView(
        key: const Key('land-list'),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(context.t('land_help'), style: TextStyle(color: muted, height: 1.6)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 6, children: [
            for (final u in LandUnit.values)
              ChoiceChip(
                key: Key('unit-${u.name}'),
                label: Text(context.t('u_${u.name}')),
                selected: _unit == u,
                onSelected: (_) => setState(() => _unit = u),
              ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: field(_area, context.t('land_area'), const Key('land-area'))),
            const SizedBox(width: 10),
            Expanded(child: field(_price, context.t('land_price'), const Key('land-price'))),
          ]),
          if (_unit == LandUnit.dunam)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(context.t('land_dunam_iraq'), style: TextStyle(fontSize: 12, color: muted)),
            ),
          const SizedBox(height: 14),
          for (final (i, h) in heirs.indexed)
            Card(
              key: Key('land-${h.heir.name}'),
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(width: 6, height: 44, decoration: BoxDecoration(color: AppColors.part(i), borderRadius: BorderRadius.circular(4))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(shareName(lang, h), style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
                      if (has)
                        Text(areaText(lang, landShare(h.share, land.area, _unit)),
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
                      if (has && _unit != LandUnit.metre)
                        Text(context.t('m2', {'n': money(land.metres * h.share.value)}), style: TextStyle(fontSize: 13, color: muted)),
                      Text(context.t('land_of24', {'q': qiratText(lang, propertyQirats(h.share))}),
                          style: TextStyle(fontSize: has ? 13 : 16, fontWeight: has ? FontWeight.w400 : FontWeight.w700, color: has ? muted : null)),
                      if (has && h.count > 1)
                        Text(context.t('each', {'v': areaText(lang, landShare(h.perPerson, land.area, _unit))}),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      if (has && land.price > 0)
                        Text(context.t('land_value', {'v': money(land.metres * land.price * h.share.value)}), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                  Text('${h.share}', textDirection: TextDirection.ltr, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          const SizedBox(height: 4),
          NoteBox(context.t('land_note')),
          const SizedBox(height: 14),
          PdfButton(build: () => reportOf(lang, widget.solution, widget.estate, land: has ? land : null, reason: (h) => basisText(lang, h))),
        ],
      ),
    );
  }
}
