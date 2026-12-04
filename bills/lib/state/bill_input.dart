import 'package:intl/intl.dart';

import '../data/tariffs.dart';
import 'app_state.dart';

/// The bill inputs the user has set for [r] under [t], with [amount] units.
BillInput inputFor(AppState app, Region r, Tariff t, double amount) {
  final k = AppState.key(r.id, t.utility);
  final profile = t.profile(app.profileByRegion[k]);
  return BillInput(
    kwh: amount,
    days: app.days,
    profileId: app.profileByRegion[k],
    fixedId: app.fixedByRegion[k],
    customFixed: app.customFixed,
    surchargeRates: {
      for (final s in [...t.surcharges, ...profile.surcharges])
        if (app.surcharge(t.id, s.id) != null) s.id: app.surcharge(t.id, s.id)!,
    },
    otherFees: app.otherFees,
    optionalVat: app.vatOn.contains(r.id),
  );
}

Region? selectedRegion(AppState app, TariffBook? book) => book?.region(app.regionId);

Tariff? selectedTariff(AppState app, Region r, [DateTime? now, Utility? u]) {
  final ut = u ?? app.utility;
  return r.tariff(app.tariffByRegion[AppState.key(r.id, ut)], now ?? DateTime.now(), ut);
}

/// The next tariff of the same utility after [t] that has not started yet (an announced price change).
Tariff? upcomingAfter(Region r, Tariff t, [DateTime? now]) {
  final d = now ?? DateTime.now();
  final list = r.of(t.utility).where((x) => x.upcomingOn(d) && x.from.isAfter(t.from)).toList()
    ..sort((a, b) => a.from.compareTo(b.from));
  return list.isEmpty ? null : list.first;
}

/// Unit label, e.g. "ك.و.س" or "م³".
String unitLabel(Unit u, String lang) => switch (u) {
      Unit.kwh => lang == 'en' ? 'kWh' : 'ك.و.س',
      Unit.m3 => lang == 'en' ? 'm³' : 'م³',
      Unit.gal => lang == 'en' ? 'gal' : 'جالون',
      Unit.kgal => lang == 'en' ? '1,000 gal' : 'ألف جالون',
    };

String dateText(DateTime d, String lang) => DateFormat.yMMMd(lang).format(d);

/// Region guess from the phone's country.
String regionForCountry(String? country) => switch (country?.toUpperCase()) {
      'EG' => 'eg',
      'AE' => 'ae-dxb',
      _ => 'sa',
    };
