import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../game/data.dart';
import '../game/progress.dart';
import '../services/store_prompts.dart';
import '../widgets/backdrop.dart';
import 'game_screen.dart';
import '../ads/ads.dart';

const appVersion = '1.1.1';
const storeUrl = 'https://play.google.com/store/apps/details?id=com.tawsil.huroof';
const privacyUrl = 'https://github.com/SaadZaghloul22/azkar/blob/main/docs/PRIVACY-HUROOF.md';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void play(BuildContext context) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GameScreen()));

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>();
    final ch = p.chapter;
    final inChapter = p.finishedAll ? GameData.perChapter : p.level - ch.first;
    return Scaffold(
      body: Backdrop(
        chapter: ch,
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 12, 0),
              child: Row(children: [
                IconButton(
                  key: const Key('settings'),
                  onPressed: () => showSettings(context),
                  icon: const Icon(Icons.settings_rounded, color: Colors.white),
                ),
                const Spacer(),
                CoinPill(p.coins),
              ]),
            ),
            const Spacer(flex: 2),
            const _Logo(),
            const Spacer(flex: 2),
            Text(ch.name, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            SizedBox(
              width: 220,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: inChapter / GameData.perChapter,
                  minHeight: 10,
                  backgroundColor: Colors.white.withValues(alpha: .25),
                  color: Palette.gold,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text('$inChapter / ${GameData.perChapter}', style: TextStyle(color: Colors.white.withValues(alpha: .85), fontWeight: FontWeight.w700)),
            const SizedBox(height: 22),
            if (p.finishedAll)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 32),
                child: Text('أنهيت كل المستويات! مستويات جديدة قريبًا إن شاء الله.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
              )
            else
              FilledButton(
                key: const Key('play'),
                style: FilledButton.styleFrom(
                  backgroundColor: Palette.gold,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(230, 64),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                  textStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 22, fontWeight: FontWeight.w800),
                  elevation: 4,
                ),
                onPressed: () => play(context),
                child: Text('المستوى ${p.level + 1}'),
              ),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _Chip(
                key: const Key('chapters'),
                icon: Icons.map_rounded,
                text: 'المراحل',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChaptersScreen())),
              ),
              const SizedBox(width: 12),
              if (p.giftReady())
                _Chip(
                  key: const Key('gift'),
                  icon: Icons.card_giftcard_rounded,
                  text: 'هدية اليوم',
                  gold: true,
                  onTap: () async {
                    final ok = await p.claimGift();
                    if (ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('حصلت على ${Progress.giftCoins} نجمة، عد غدًا لهدية جديدة'), behavior: SnackBarBehavior.floating),
                      );
                    }
                  },
                ),
            ]),
            const SizedBox(height: 14),
            ValueListenableBuilder<bool>(
              valueListenable: StorePrompts.card,
              builder: (_, show, _) => show ? const _RateCard() : const SizedBox(height: 0),
            ),
            const Spacer(flex: 3),
          ]),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, l) in ['ح', 'ر', 'و', 'ف'].indexed)
              Container(
                width: 56,
                height: 56,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == 0 ? Palette.gold : Palette.cream,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .2), blurRadius: 8, offset: const Offset(0, 4))],
                ),
                child: Text(l, style: TextStyle(fontSize: 32, height: 1.25, fontWeight: FontWeight.w800, color: i == 0 ? Colors.white : Palette.ink)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const Text('توصيل حروف', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
        Text('صِل الحروف واكتشف الكلمات', style: TextStyle(color: Colors.white.withValues(alpha: .85), fontSize: 15)),
      ]);
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final bool gold;
  const _Chip({super.key, required this.icon, required this.text, required this.onTap, this.gold = false});

  @override
  Widget build(BuildContext context) => Material(
        color: gold ? Palette.gold.withValues(alpha: .95) : Colors.white.withValues(alpha: .2),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
            ]),
          ),
        ),
      );
}

class _RateCard extends StatelessWidget {
  const _RateCard();

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 28),
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        decoration: BoxDecoration(color: Palette.cream, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('هل تستمتع باللعبة؟', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Palette.ink)),
          Text('تقييمك على Google Play يساعدنا نضيف مستويات أكثر.', style: TextStyle(fontSize: 13.5, color: Palette.ink.withValues(alpha: .75))),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: StorePrompts.closeCard, child: const Text('لاحقًا')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Palette.ink),
              onPressed: () async {
                await StorePrompts.closeCard();
                await StorePrompts.openStore();
              },
              child: const Text('قيّم الآن'),
            ),
          ]),
        ]),
      );
}

Future<void> _open(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

void showSettings(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) {
        final p = c.watch<Progress>();
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SwitchListTile(
              key: const Key('haptics'),
              secondary: const Icon(Icons.vibration_rounded),
              title: const Text('الاهتزاز عند اللمس'),
              value: p.haptics,
              onChanged: p.setHaptics,
            ),
            ListTile(
              leading: const Icon(Icons.star_outline_rounded),
              title: const Text('قيّم اللعبة'),
              onTap: () async {
                if (!await StorePrompts.openStore()) await _open(storeUrl);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('شارك اللعبة مع أصدقائك'),
              onTap: () => SharePlus.instance.share(ShareParams(text: 'جرّب لعبة توصيل حروف: صِل الحروف واكتشف الكلمات\n$storeUrl')),
            ),
            const AdsPrivacyTile(),
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('سياسة الخصوصية'),
              onTap: () => _open(privacyUrl),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('عن اللعبة'),
              subtitle: Text('الإصدار $appVersion • ${p.data.levels.length} مستوى • الكلمات الإضافية المكتشفة: ${p.bonusTotal}\n'
                  'بعض الكلمات الإضافية مأخوذة من قائمة FrequencyWords (CC BY-SA 4.0).'),
              isThreeLine: true,
            ),
          ]),
        );
      },
    );

class ChaptersScreen extends StatelessWidget {
  const ChaptersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<Progress>();
    final data = p.data;
    return Scaffold(
      appBar: AppBar(title: const Text('المراحل')),
      body: ListView.separated(
        key: const Key('chapter-list'),
        padding: const EdgeInsets.all(16),
        itemCount: data.chapterCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (c, i) {
          final ch = data.chapter(i);
          final last = (ch.last).clamp(0, data.levels.length - 1);
          final total = last - ch.first + 1;
          final done = (p.level - ch.first).clamp(0, total);
          final locked = p.level < ch.first;
          return ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 96,
              child: Backdrop(
                chapter: ch,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(children: [
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(ch.name, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
                        Text('المستويات ${ch.first + 1} – ${last + 1}', style: TextStyle(color: Colors.white.withValues(alpha: .85), fontSize: 13)),
                      ]),
                    ),
                    if (locked)
                      const Icon(Icons.lock_rounded, color: Colors.white70)
                    else if (done >= total)
                      const Icon(Icons.check_circle_rounded, color: Palette.gold, size: 30)
                    else
                      Text('$done / $total', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                  ]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
