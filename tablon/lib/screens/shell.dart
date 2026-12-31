import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ads/ads.dart';
import '../core/say.dart';
import '../sim/cluster.dart';
import '../widgets/lamp_icon.dart';
import 'exam_screen.dart';
import 'lamps_screen.dart';
import 'sim_screen.dart';

class Shell extends StatefulWidget {
  final SharedPreferences prefs;
  const Shell({super.key, required this.prefs});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _car = Cluster();
  int _tab = 0;

  @override
  void dispose() {
    _car.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Tones.body,
        body: switch (_tab) {
          0 => SimScreen(car: _car, prefs: widget.prefs),
          1 => const LampsScreen(),
          _ => ExamScreen(prefs: widget.prefs),
        },
        bottomNavigationBar: NavigationBar(
          backgroundColor: Tones.panel,
          indicatorColor: Tones.line,
          height: 66,
          selectedIndex: _tab,
          onDestinationSelected: (i) {
            if (i == _tab) return;
            Ads.onBreak();
            setState(() => _tab = i);
          },
          destinations: [
            const NavigationDestination(key: Key('tab-sim'), icon: Icon(Icons.speed_rounded), label: 'الطبلون'),
            const NavigationDestination(key: Key('tab-lamps'), icon: Icon(Icons.lightbulb_outline_rounded), label: 'اللمبات'),
            NavigationDestination(key: const Key('tab-exam'), icon: const Icon(Icons.quiz_outlined), label: say('امتحن نفسك', 'اختبر نفسك')),
          ],
        ),
      );
}
