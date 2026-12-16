import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../quiz/generators.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';
import 'session_screen.dart';

const testQuestions = 20;
const testMinutes = 20;

const sectionIcons = {
  'arith': Icons.calculate_outlined,
  'algebra': Icons.functions,
  'geometry': Icons.change_history,
  'stats': Icons.bar_chart,
  'compare': Icons.compare_arrows,
  't_math': Icons.functions,
  't_phys': Icons.bolt,
  't_chem': Icons.science_outlined,
  't_bio': Icons.eco_outlined,
};

const tahTestQuestions = 20;
const tahTestMinutes = 25;

void startSession(BuildContext context, {List<String>? kinds, required String title, bool test = false, bool tahsili = false}) {
  final lang = context.read<AppState>().lang;
  final count = !test ? 10 : (tahsili ? tahTestQuestions : testQuestions);
  final qs = buildSession(Random(), lang, count, kindsList: kinds);
  final minutes = tahsili ? tahTestMinutes : testMinutes;
  Navigator.of(context).push(MaterialPageRoute(
    builder: (_) => SessionScreen(questions: qs, title: title, timeLimit: test ? Duration(minutes: minutes) : null),
  ));
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final muted = Theme.of(context).colorScheme.onSurface.withValues(alpha: .6);
    return ListView(
      key: const Key('home-list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(colors: [AppColors.indigo, AppColors.indigoDeep], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(context.t('hero_title'), style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(context.t('hero_sub'), style: TextStyle(color: Colors.white.withValues(alpha: .82), fontSize: 13, height: 1.55)),
            const SizedBox(height: 14),
            Row(children: [
              _Stat(icon: Icons.local_fire_department, value: context.d('${app.streak}'), label: context.t('streak')),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(context.d(context.t('goal', {'n': '${app.todayCount}', 'g': '${app.dailyGoal}'})),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (app.todayCount / app.dailyGoal).clamp(0, 1).toDouble(),
                      minHeight: 8,
                      color: AppColors.gold,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                ]),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: _BigButton(
              key: const Key('test-btn'),
              icon: Icons.timer_outlined,
              title: context.t('quick_test'),
              sub: context.d(context.t('quick_test_sub', {'n': '$testQuestions', 'm': '$testMinutes'})),
              color: AppColors.gold,
              onTap: () => startSession(context, title: context.tr('quick_test'), test: true),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _BigButton(
              key: const Key('mixed-btn'),
              icon: Icons.shuffle,
              title: context.t('mixed'),
              sub: context.d(context.t('mixed_sub')),
              color: Theme.of(context).colorScheme.primary,
              onTap: () => startSession(context, title: context.tr('mixed')),
            ),
          ),
        ]),
        SectionTitle(context.t('sections')),
        for (final s in sections) ...[
          Card(
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: Key('section-$s'),
                shape: const RoundedRectangleBorder(),
                leading: CircleAvatar(
                  backgroundColor: AppColors.gold.withValues(alpha: .18),
                  child: Icon(sectionIcons[s], color: Theme.of(context).colorScheme.primary),
                ),
                title: Text(context.t('s_$s'), style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text(context.d(context.t('questions_n', {'n': '${kinds[s]!.length}'})), style: TextStyle(fontSize: 12, color: muted)),
                childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                children: [
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.play_circle_fill, color: AppColors.gold),
                    title: Text(context.t('practice_all'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    onTap: () => startSession(context, kinds: kinds[s], title: context.tr('s_$s')),
                  ),
                  for (final k in kinds[s]!)
                    ListTile(
                      key: Key('kind-$k'),
                      dense: true,
                      title: Text(context.t('k_$k')),
                      trailing: app.stat(k).tried == 0
                          ? const Icon(Icons.chevron_right)
                          : Text(context.d('${(app.stat(k).rate * 100).round()}%'),
                              style: TextStyle(fontWeight: FontWeight.w800, color: app.stat(k).rate >= .7 ? AppColors.ok : AppColors.warn)),
                      onTap: () => startSession(context, kinds: [k], title: context.tr('k_$k')),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        SectionTitle(context.t('tahsili')),
        _BigButton(
          key: const Key('tah-test-btn'),
          icon: Icons.school_outlined,
          title: context.t('tah_test'),
          sub: context.d(context.t('tah_test_sub', {'n': '$tahTestQuestions', 'm': '$tahTestMinutes'})),
          color: AppColors.indigo,
          onTap: () => startSession(context, kinds: tahsiliKinds, title: context.tr('tah_test'), test: true, tahsili: true),
        ),
        const SizedBox(height: 8),
        for (final s in tahSections) ...[
          Card(
            child: ListTile(
              key: Key('section-$s'),
              leading: CircleAvatar(
                backgroundColor: AppColors.gold.withValues(alpha: .18),
                child: Icon(sectionIcons[s], color: Theme.of(context).colorScheme.primary),
              ),
              title: Text(context.t('s_$s'), style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: app.stat(kinds[s]!.first).tried == 0
                  ? const Icon(Icons.play_circle_fill, color: AppColors.gold)
                  : Text(context.d('${(app.stat(kinds[s]!.first).rate * 100).round()}%'),
                      style: TextStyle(
                          fontWeight: FontWeight.w800, color: app.stat(kinds[s]!.first).rate >= .7 ? AppColors.ok : AppColors.warn)),
              onTap: () => startSession(context, kinds: kinds[s], title: context.tr('s_$s')),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value, label;
  const _Stat({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Icon(icon, color: AppColors.gold),
          const SizedBox(width: 6),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800, height: 1.1)),
            Text(label, style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 11)),
          ]),
        ]),
      );
}

class _BigButton extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final Color color;
  final VoidCallback onTap;
  const _BigButton({super.key, required this.icon, required this.title, required this.sub, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
              Text(sub, style: TextStyle(fontSize: 12, height: 1.4, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .65))),
            ]),
          ),
        ),
      );
}
