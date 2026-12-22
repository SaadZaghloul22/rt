import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/dialects.dart';
import '../kit/kit.dart';
import '../widgets/sign.dart';
import 'quiz_screen.dart';

String bestKey(Dialect d) => 'best_${d.id}';

class HomeScreen extends StatefulWidget {
  final List<Dialect> dialects;
  final SharedPreferences prefs;
  const HomeScreen({super.key, required this.dialects, required this.prefs});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<void> _open(Dialect d) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => QuizScreen(dialect: d, prefs: widget.prefs)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Tones.sand,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 8, 0),
                  child: Row(children: [
                    const Expanded(
                      child: Text('إنت أصلي؟', style: TextStyle(fontSize: 34, height: 1.3, fontWeight: FontWeight.w800, color: Tones.ink)),
                    ),
                    IconButton(
                      key: const Key('settings'),
                      tooltip: 'الإعدادات',
                      onPressed: () => showKitSettings(context, about: '${widget.dialects.length} لهجة، و10 أسئلة في كل اختبار.'),
                      icon: const Icon(Icons.settings_rounded, color: Tones.ink),
                    ),
                  ]),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
                  child: Text('اختار لهجة، جاوب 10 أسئلة، وخد اليافطة بتاعتك.', style: TextStyle(fontSize: 16, color: Tones.ink)),
                ),
                const RoadStrip(),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: RateCard()),
              ]),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 20 + MediaQuery.paddingOf(context).bottom),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  mainAxisExtent: 116,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: widget.dialects.length,
                itemBuilder: (_, i) {
                  final d = widget.dialects[i];
                  return _DialectSign(dialect: d, best: widget.prefs.getInt(bestKey(d)), onTap: () => _open(d));
                },
              ),
            ),
          ]),
        ),
      );
}

class _DialectSign extends StatelessWidget {
  final Dialect dialect;
  final int? best;
  final VoidCallback onTap;
  const _DialectSign({required this.dialect, required this.best, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          key: Key('dialect-${dialect.id}'),
          onTap: onTap,
          child: RoadSign(
            color: dialect.color,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(dialect.adjective, style: const TextStyle(fontSize: 25, height: 1.35, fontWeight: FontWeight.w800, color: Colors.white)),
              ),
              Row(children: [
                Icon(best == null ? Icons.arrow_circle_left_outlined : Icons.verified_rounded, size: 17, color: Colors.white),
                const SizedBox(width: 6),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(best == null ? 'ابدأ' : 'أحسن نتيجة $best%',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white)),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      );
}
