import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/phrases.dart';
import '../data/words.dart';
import '../services/voice.dart';
import 'common.dart';

/// Today's tasks in both languages, to tick off or send.
class TodayScreen extends StatelessWidget {
  final Talk talk;
  final Voice voice;
  const TodayScreen({super.key, required this.talk, required this.voice});

  Future<void> _send() async {
    try {
      await SharePlus.instance.share(ShareParams(text: talk.message));
    } catch (e) {
      debugPrint('share: $e');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: talk,
        builder: (context, _) {
          final ids = talk.today.keys.toList();
          return Scaffold(
            backgroundColor: Pal.ground,
            appBar: bar(context, context.t('today'), actions: [
              if (ids.isNotEmpty) IconButton(key: const Key('today-clear'), tooltip: context.t('clear'), onPressed: talk.clearToday, icon: const Icon(Icons.delete_sweep_rounded)),
            ]),
            body: ids.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(34),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.checklist_rounded, size: 64, color: Pal.teal),
                        const SizedBox(height: 16),
                        Text(context.t('todayEmpty'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, height: 1.6, color: Pal.ink)),
                      ]),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 20),
                    itemCount: ids.length,
                    itemBuilder: (_, i) => _task(context, talk[ids[i]], talk.today[ids[i]]!),
                  ),
            bottomNavigationBar: ids.isEmpty
                ? null
                : SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                      child: FilledButton.icon(
                        key: const Key('send'),
                        style: FilledButton.styleFrom(backgroundColor: Pal.teal, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(56)),
                        onPressed: _send,
                        icon: const Icon(Icons.send_rounded),
                        label: Text(context.t('send')),
                      ),
                    ),
                  ),
          );
        },
      );

  Widget _task(BuildContext context, Phrase p, bool done) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: done ? Pal.mist : Colors.white,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('task-${p.id}'),
            onTap: () => talk.tick(p.id, !done),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(4, 8, 4, 8),
              child: Row(children: [
                Checkbox(value: done, activeColor: Pal.teal, onChanged: (v) => talk.tick(p.id, v ?? false)),
                Picture(p.picture, size: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Opacity(
                    opacity: done ? .5 : 1,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Foreign(talk.their(p), talk.theirs, style: const TextStyle(fontSize: 19, height: 1.4, fontWeight: FontWeight.w800, color: Pal.teal)),
                      Text(talk.my(p), style: const TextStyle(fontSize: 14.5, height: 1.45, color: Pal.ink)),
                    ]),
                  ),
                ),
                IconButton(tooltip: context.t('speak'), onPressed: () => speak(context, voice, talk.their(p), talk.theirs), icon: const Icon(Icons.volume_up_rounded, color: Pal.orange)),
              ]),
            ),
          ),
        ),
      );
}
