import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../quran/quran.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import '../widgets/passage_view.dart';
import 'start.dart';

/// A sura to read, opened at one verse.
class ReaderScreen extends StatelessWidget {
  const ReaderScreen({super.key, required this.sura, required this.ayah});
  final Sura sura;
  final int ayah;

  static const _here = ValueKey('verse');

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    Widget verses(int count, int Function(int i) at, {Key? key, EdgeInsets pad = const EdgeInsets.symmetric(horizontal: 16)}) => SliverPadding(
          key: key,
          padding: pad,
          sliver: SliverList.builder(itemCount: count, itemBuilder: (_, i) => Measure(child: RestVerse(sura: sura, ayah: at(i), size: app.size, strong: at(i) == ayah))),
        );
    return Scaffold(
      appBar: AppBar(title: Text(app.suraName(sura.n))),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: CustomScrollView(
              center: _here,
              anchor: ayah > 1 ? .12 : 0,
              slivers: [
                if (ayah > 1) verses(ayah - 1, (i) => ayah - 1 - i),
                verses(sura.count - ayah + 1, (i) => ayah + i, key: _here, pad: const EdgeInsets.fromLTRB(16, 0, 16, 32)),
              ],
            ),
          ),
          Foot(
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('read-recite'),
                icon: const Icon(Icons.mic_none_rounded),
                label: Text(context.t('f_recite')),
                onPressed: () => startRecital(context, app.stretch(sura.n, ayah)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
