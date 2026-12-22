import 'package:flutter/material.dart';

import '../game/events.dart';
import '../game/goods.dart';
import '../game/kiosk.dart';
import '../game/people.dart';
import '../kit/kit.dart';
import '../kit/sound.dart';
import '../services/store_prompts.dart';
import '../widgets/scene.dart';
import 'day_screen.dart';

const _forecastIcons = {
  'plain': Icons.wb_sunny_outlined,
  'hot': Icons.local_fire_department_rounded,
  'match': Icons.sports_soccer_rounded,
  'school': Icons.school_rounded,
  'rain': Icons.umbrella_rounded,
  'payday': Icons.payments_rounded,
};

/// Between two days: buy goods, improve the kiosk, look at who owes what.
class EveningScreen extends StatefulWidget {
  final Kiosk kiosk;
  const EveningScreen({super.key, required this.kiosk});

  @override
  State<EveningScreen> createState() => _EveningScreenState();
}

class _EveningScreenState extends State<EveningScreen> {
  int _tab = 0;
  Kiosk get k => widget.kiosk;

  Future<void> _open() async {
    final before = k.day;
    k.start();
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DayScreen(kiosk: k)));
    if (!mounted) return;
    if (k.day > before && k.log.profit > 0) StorePrompts.success();
    setState(() => _tab = 0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: k,
        builder: (context, _) => Scaffold(
          backgroundColor: const Color(0xFFEBD7B2),
          body: SafeArea(
            child: Column(children: [
              _Head(kiosk: k),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 12), children: [
                  const RateCard(title: 'عجبك الكشك؟'),
                  _ForecastCard(k.forecast),
                  if (broke(k))
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
                      child: Column(children: [
                        const Text('الدرج فاضي والرف كمان! خالك عارض سلفة، ومش عاوزها ترجع.', textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, height: 1.5, color: ink)),
                        const SizedBox(height: 8),
                        BigButton('خد $uncleLoan جنيه من خالك', key: const Key('loan'), onPressed: k.borrow),
                      ]),
                    ),
                  const SizedBox(height: 10),
                  Row(children: [
                    for (final (i, t) in ['البضاعة', 'التطوير', 'النوتة${k.debts.isEmpty ? '' : ' (${k.debts.length})'}'].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Material(
                          color: _tab == i ? woodDark : const Color(0xFFD9BF91),
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            key: Key('tab-$i'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => setState(() => _tab = i),
                            child: Container(
                              height: 46,
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: FittedBox(child: Text(t, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _tab == i ? cream : ink))),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 10),
                  ...switch (_tab) {
                    0 => [for (final g in k.openGoods) _StockRow(kiosk: k, good: g)],
                    1 => [for (final u in upgrades) _UpgradeRow(kiosk: k, upgrade: u)],
                    _ => _notebook(),
                  },
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                child: BigButton('افتح الكشك: يوم ${k.day}', key: const Key('open'), color: brick, icon: Icons.storefront_rounded, onPressed: _open),
              ),
            ]),
          ),
        ),
      );

  List<Widget> _notebook() => [
        if (k.debts.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('النوتة نضيفة، محدش عليه حاجة.', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: ink)),
          ),
        for (final d in k.debts)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              ClipOval(child: ColoredBox(color: cream, child: Image.asset(personById[d.who]!.picture('ok'), width: 52, height: 52, fit: BoxFit.cover, alignment: Alignment.topCenter))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(personById[d.who]!.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink, height: 1.3)),
                  Text('${d.amount} ج من يوم ${d.day}', style: const TextStyle(fontSize: 14, color: Color(0xFF7B5B3C), height: 1.3)),
                ]),
              ),
              Column(children: [
                TextButton(key: Key('remind-${d.who}'), onPressed: d.reminded ? null : () => k.remind(d), child: Text(d.reminded ? 'اتفكّر' : (personById[d.who]!.her ? 'فكّرها' : 'فكّره'), style: const TextStyle(fontWeight: FontWeight.w800))),
                TextButton(key: Key('forgive-${d.who}'), onPressed: () => k.forgive(d), child: Text(personById[d.who]!.her ? 'سامحها' : 'سامحه', style: const TextStyle(fontWeight: FontWeight.w800, color: leaf))),
              ]),
            ]),
          ),
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(border: Border.all(color: wood, width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            const Text('عندك محل بجد وناس عليها فلوس؟ تطبيق «دفتر الديون» من نفس المطوّر بيحسبها لك.', textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.5, color: ink)),
            TextButton(onPressed: () => openUrl('https://play.google.com/store/apps/details?id=com.daftar.duyun'), child: const Text('شوف دفتر الديون', style: TextStyle(fontWeight: FontWeight.w800))),
          ]),
        ),
      ];
}

class _Head extends StatelessWidget {
  final Kiosk kiosk;
  const _Head({required this.kiosk});

  @override
  Widget build(BuildContext context) {
    final next = kiosk.nextRank;
    return Stack(children: [
      Container(
        color: woodDark,
        padding: const EdgeInsetsDirectional.fromSTEB(16, 42, 6, 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(kiosk.rank, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white, height: 1.3)),
              if (next != null) Text('بِع بـ${next.$1 - kiosk.lifetime} كمان وتبقى «${next.$2}»', style: const TextStyle(fontSize: 13, color: Color(0xFFF0DBB7), height: 1.4)),
              const SizedBox(height: 4),
              Stars(kiosk.stars, size: 21),
            ]),
          ),
          Column(children: [
            Text('${kiosk.money}', key: const Key('money'), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: honey, height: 1.1)),
            const Text('في الدرج', style: TextStyle(fontSize: 12.5, color: Color(0xFFF0DBB7))),
          ]),
          IconButton(
            key: const Key('settings'),
            tooltip: 'الإعدادات',
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
            onPressed: () => showKitSettings(context, extra: [
              ValueListenableBuilder<bool>(
                valueListenable: Sfx.muted,
                builder: (context, muted, _) => SwitchListTile(
                  value: !muted,
                  title: const Text('أصوات اللعبة'),
                  secondary: const Icon(Icons.volume_up_outlined),
                  onChanged: (v) {
                    Sfx.muted.value = !v;
                    kiosk.prefs.setBool('muted', !v);
                  },
                ),
              ),
            ]),
          ),
        ]),
      ),
      const Awning(),
    ]);
  }
}

class _ForecastCard extends StatelessWidget {
  final Forecast forecast;
  const _ForecastCard(this.forecast);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: leaf, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Icon(_forecastIcons[forecast.id], color: honey, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('بكرة: ${forecast.title}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white, height: 1.35)),
              Text(forecast.tip, style: const TextStyle(fontSize: 14, color: Color(0xFFD5F0EA), height: 1.4)),
            ]),
          ),
        ]),
      );
}

class _StockRow extends StatelessWidget {
  final Kiosk kiosk;
  final Good good;
  const _StockRow({required this.kiosk, required this.good});

  @override
  Widget build(BuildContext context) {
    final k = kiosk, n = k.have(good.id), hot = k.forecast.wanted.contains(good.id);
    final can = k.room(good.id) > 0 && k.money >= good.buy;
    Widget button(String key, IconData? icon, String? text, VoidCallback? tap) => Material(
          color: tap == null ? const Color(0xFFE6DAC2) : woodDark,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            key: Key(key),
            borderRadius: BorderRadius.circular(12),
            onTap: tap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: icon != null
                    ? Icon(icon, color: tap == null ? const Color(0xFFAA9A7D) : cream)
                    : Text(text!, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: tap == null ? const Color(0xFFAA9A7D) : cream)),
              ),
            ),
          ),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 8, 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: hot ? Border.all(color: honey, width: 3) : null),
      child: Row(children: [
        Image.asset(good.picture, width: 46),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(good.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink, height: 1.3)),
            Text('تشتري بـ${good.buy}، تبيع بـ${good.sell}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, color: Color(0xFF7B5B3C), height: 1.35)),
            const SizedBox(height: 3),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: n / k.capacity, minHeight: 7, color: n < 3 ? brick : leaf, backgroundColor: const Color(0xFFEFE3CB)),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        SizedBox(width: 26, child: Text('$n', key: Key('have-${good.id}'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink))),
        const SizedBox(width: 6),
        button('less-${good.id}', Icons.remove_rounded, null, n > 0 ? () => k.putBack(good.id) : null),
        const SizedBox(width: 6),
        button('more-${good.id}', Icons.add_rounded, null, can ? () => k.buy(good.id) : null),
        const SizedBox(width: 6),
        button('full-${good.id}', null, '+5', can ? () => k.buy(good.id, 5) : null),
      ]),
    );
  }
}

class _UpgradeRow extends StatelessWidget {
  final Kiosk kiosk;
  final Upgrade upgrade;
  const _UpgradeRow({required this.kiosk, required this.upgrade});

  static const _icons = {
    'radio': Icons.radio_rounded, 'chair': Icons.beach_access_rounded, 'shelf': Icons.shelves, 'store': Icons.warehouse_rounded, 'fridge': Icons.kitchen_rounded, //
    'sign': Icons.lightbulb_rounded, 'cards': Icons.phone_iphone_rounded, 'pantry': Icons.local_grocery_store_rounded, 'freezer': Icons.icecream_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final u = upgrade, has = kiosk.owned.contains(u.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(color: has ? const Color(0xFFDDF0E4) : Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(_icons[u.id], size: 34, color: has ? leaf : wood),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u.name, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: ink, height: 1.3)),
            Text(u.what, style: const TextStyle(fontSize: 13.5, color: Color(0xFF7B5B3C), height: 1.4)),
          ]),
        ),
        const SizedBox(width: 8),
        has
            ? const Icon(Icons.check_circle_rounded, color: leaf, size: 30)
            : SizedBox(width: 86, child: BigButton('${u.price} ج', key: Key('upgrade-${u.id}'), height: 44, onPressed: kiosk.money >= u.price ? () => kiosk.upgrade(u) : null)),
      ]),
    );
  }
}
