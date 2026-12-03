import 'package:intl/intl.dart';

import '../data/tariffs.dart';
import 'app_state.dart';

/// The bill inputs the user has set for [r] under [t], with [kwh].
BillInput inputFor(AppState app, Region r, Tariff t, double kwh) => BillInput(
      kwh: kwh,
      days: app.days,
      profileId: app.profileByRegion[r.id],
      fixedId: app.fixedByRegion[r.id],
      customFixed: app.customFixed,
      surchargeRates: {
        for (final s in t.surcharges)
          if (app.surcharge(t.id, s.id) != null) s.id: app.surcharge(t.id, s.id)!,
      },
      otherFees: app.otherFees,
    );

Region? selectedRegion(AppState app, TariffBook? book) => book?.region(app.regionId);

Tariff selectedTariff(AppState app, Region r, [DateTime? now]) => r.tariff(app.tariffByRegion[r.id], now ?? DateTime.now());

/// The next tariff after [t] that has not started yet (e.g. an announced price change).
Tariff? upcomingAfter(Region r, Tariff t, [DateTime? now]) {
  final d = now ?? DateTime.now();
  final list = r.tariffs.where((x) => x.upcomingOn(d) && x.from.isAfter(t.from)).toList()
    ..sort((a, b) => a.from.compareTo(b.from));
  return list.isEmpty ? null : list.first;
}

String dateText(DateTime d, String lang) => DateFormat.yMMMd(lang).format(d);

/// Region guess from the phone's country.
String regionForCountry(String? country) => switch (country?.toUpperCase()) {
      'EG' => 'eg',
      'AE' => 'ae-dxb',
      _ => 'sa',
    };
