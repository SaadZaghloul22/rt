import 'package:flutter/material.dart';

import '../data/brands.dart';
import '../kit/kit.dart';
import '../store/remotes.dart';
import '../widgets/shell.dart';
import 'ac_screen.dart';
import 'brand_screen.dart';
import 'open_remote.dart';

const kindIcons = {
  Kind.ac: Icons.ac_unit_rounded,
  Kind.tv: Icons.tv_rounded,
  Kind.fan: Icons.air_rounded,
  Kind.box: Icons.router_rounded,
  Kind.audio: Icons.speaker_rounded,
  Kind.projector: Icons.videocam_rounded,
};

class HomeScreen extends StatelessWidget {
  final Remotes remotes;
  const HomeScreen({super.key, required this.remotes});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('ريموت البيت', style: TextStyle(fontSize: 24)),
          actions: [
            IconButton(
              key: const Key('settings'),
              tooltip: 'الإعدادات',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => showKitSettings(context, about: 'بيشتغل بباعث الأشعة تحت الحمراء (IR) اللي في الموبايل، ومن غير نت.'),
            ),
          ],
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: remotes,
            builder: (context, _) {
              final all = remotes.all;
              return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                const NoIrCard(),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: RateCard(title: 'الريموت اشتغل معاك؟')),
                for (var i = 0; i < all.length; i += 2)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(child: _MiniRemote(remotes: remotes, remote: all[i])),
                        const SizedBox(width: 14),
                        Expanded(child: i + 1 < all.length ? _MiniRemote(remotes: remotes, remote: all[i + 1]) : const SizedBox()),
                      ]),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                  child: Text(all.isEmpty ? 'عاوز تتحكم في إيه؟' : 'ضيف جهاز تاني', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                ),
                for (var i = 0; i < Kind.values.length; i += 2)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(children: [
                      Expanded(child: _KindTile(remotes: remotes, kind: Kind.values[i], tall: all.isEmpty)),
                      const SizedBox(width: 12),
                      Expanded(child: _KindTile(remotes: remotes, kind: Kind.values[i + 1], tall: all.isEmpty)),
                    ]),
                  ),
                if (all.isEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(24, 8, 24, 0),
                    child: Text(
                      'اختار الجهاز، بعدين الماركة، وجرّب زرار التشغيل لحد ما الجهاز يرد. مرة واحدة بس، وبعدها الريموت بيفضل محفوظ هنا.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14.5, height: 1.7, color: Color(0xFFB9BCD6)),
                    ),
                  ),
              ]);
            },
          ),
        ),
      );
}

class _KindTile extends StatelessWidget {
  final Remotes remotes;
  final Kind kind;
  final bool tall;
  const _KindTile({required this.remotes, required this.kind, required this.tall});

  @override
  Widget build(BuildContext context) {
    final icon = Icon(kindIcons[kind], size: tall ? 40 : 26, color: Theme.of(context).colorScheme.primary);
    final text = Text(kind.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, height: 1.3));
    return Material(
      color: const Color(0xFF2E3270),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        key: Key('kind-${kind.name}'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => BrandScreen(remotes: remotes, kind: kind))),
        child: Container(
          constraints: BoxConstraints(minHeight: tall ? 112 : 60),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: tall
              ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [icon, const SizedBox(height: 8), text])
              : Row(children: [icon, const SizedBox(width: 10), Expanded(child: Text(kind.label, style: text.style))]),
        ),
      ),
    );
  }
}

/// A saved remote, drawn as the top of the real thing, with a working power key.
class _MiniRemote extends StatelessWidget {
  final Remotes remotes;
  final SavedRemote remote;
  const _MiniRemote({required this.remotes, required this.remote});

  @override
  Widget build(BuildContext context) {
    final ac = remote.kind == Kind.ac, p = ac ? Plastic.white : Plastic.dark;
    return Material(
      color: p.body,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28), side: BorderSide(color: p.edge, width: 1)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('remote-${remote.id}'),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => openRemote(remotes, remote))),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            SizedBox(
              height: 82,
              child: ac ? AcGlass(state: remote.ac, small: true) : Icon(kindIcons[remote.kind], size: 54, color: p.faint),
            ),
            const SizedBox(height: 10),
            Text(remote.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(color: p.ink, fontWeight: FontWeight.w800, fontSize: 15.5, height: 1.3)),
            const SizedBox(height: 10),
            RubberKey(
              key: Key('quick-${remote.id}'),
              plastic: p,
              color: powerRed,
              height: 46,
              label: 'تشغيل أو إطفاء ${remote.name}',
              onPressed: () {
                if (ac) {
                  final next = remote.ac.copy(on: !remote.ac.on);
                  remotes.update(remote.copy(ac: next));
                  remotes.sendAc(remote.code, next, starting: next.on);
                } else {
                  remotes.press(remote.code, 'power');
                }
              },
              child: const Icon(Icons.power_settings_new_rounded, size: 26),
            ),
            const SizedBox(height: 4),
          ]),
        ),
      ),
    );
  }
}
