import 'package:flutter/material.dart';

/// Common household appliances with typical running power and daily use.
/// Values are rough guides; the user edits them to match the label on the device.
class AppliancePreset {
  final String kind, ar, en;
  final IconData icon;
  final double watts, hours;
  const AppliancePreset(this.kind, this.ar, this.en, this.icon, this.watts, this.hours);
}

const appliancePresets = <AppliancePreset>[
  AppliancePreset('split_ac', 'مكيف سبليت 1.5 طن', 'Split AC 1.5 ton', Icons.ac_unit, 1500, 8),
  AppliancePreset('window_ac', 'مكيف شباك', 'Window AC', Icons.air, 2000, 8),
  AppliancePreset('fridge', 'ثلاجة', 'Fridge', Icons.kitchen, 150, 24),
  AppliancePreset('freezer', 'فريزر', 'Freezer', Icons.ac_unit_outlined, 200, 24),
  AppliancePreset('heater', 'سخان مياه', 'Water heater', Icons.water_drop_outlined, 2000, 2),
  AppliancePreset('washer', 'غسالة ملابس', 'Washing machine', Icons.local_laundry_service_outlined, 500, 1),
  AppliancePreset('dryer', 'مجفف ملابس', 'Clothes dryer', Icons.dry_cleaning_outlined, 2500, 0.5),
  AppliancePreset('dishwasher', 'غسالة صحون', 'Dishwasher', Icons.countertops_outlined, 1200, 1),
  AppliancePreset('tv', 'تلفزيون', 'TV', Icons.tv, 100, 5),
  AppliancePreset('lamp', 'لمبة LED', 'LED bulb', Icons.lightbulb_outline, 10, 6),
  AppliancePreset('fan', 'مروحة', 'Fan', Icons.wind_power_outlined, 60, 8),
  AppliancePreset('iron', 'مكواة', 'Iron', Icons.iron_outlined, 1000, 0.5),
  AppliancePreset('microwave', 'ميكروويف', 'Microwave', Icons.microwave_outlined, 1200, 0.3),
  AppliancePreset('kettle', 'غلاية كهربائية', 'Electric kettle', Icons.coffee_maker_outlined, 2000, 0.3),
  AppliancePreset('oven', 'فرن كهربائي', 'Electric oven', Icons.outdoor_grill_outlined, 2000, 0.5),
  AppliancePreset('pc', 'كمبيوتر', 'Computer', Icons.computer, 200, 4),
  AppliancePreset('router', 'راوتر إنترنت', 'Wi-Fi router', Icons.router_outlined, 10, 24),
  AppliancePreset('pump', 'موتور مياه', 'Water pump', Icons.water, 750, 1),
  AppliancePreset('other', 'جهاز آخر', 'Other device', Icons.electrical_services, 100, 1),
];

AppliancePreset presetOf(String kind) =>
    appliancePresets.firstWhere((p) => p.kind == kind, orElse: () => appliancePresets.last);
