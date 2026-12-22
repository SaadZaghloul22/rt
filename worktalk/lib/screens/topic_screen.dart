import 'package:flutter/material.dart';

import '../data/phrases.dart';
import '../data/words.dart';
import '../services/voice.dart';
import 'common.dart';

class TopicScreen extends StatelessWidget {
  final Talk talk;
  final Voice voice;
  final Topic topic;
  const TopicScreen({super.key, required this.talk, required this.voice, required this.topic});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Pal.ground,
        appBar: bar(context, '${topic.picture}  ${context.t('c_${topic.id}')}'),
        body: ListenableBuilder(
          listenable: talk,
          builder: (context, _) => ListView.builder(
            padding: EdgeInsets.only(top: 14, bottom: 20 + MediaQuery.paddingOf(context).bottom),
            itemCount: topic.phrases.length,
            itemBuilder: (_, i) => PhraseTile(talk: talk, voice: voice, phrase: topic.phrases[i]),
          ),
        ),
      );
}
