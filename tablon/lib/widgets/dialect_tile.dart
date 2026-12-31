import 'package:flutter/material.dart';

import '../core/say.dart';

/// Egyptian or plain Arabic, whatever the phone's country says.
class DialectTile extends StatelessWidget {
  const DialectTile({super.key});

  @override
  Widget build(BuildContext context) => SwitchListTile(
        key: const Key('dialect'),
        secondary: const Icon(Icons.record_voice_over_outlined),
        title: const Text('الشرح بالمصري'),
        subtitle: Text(say('مقفول: عربي بسيط بكلمات الخليج', 'مغلق: عربي بسيط بكلمات الخليج')),
        value: Dialect.egyptian.value,
        onChanged: (v) {
          // The whole app is rebuilt in the other wording, so the sheet closes first.
          Navigator.of(context).pop();
          Dialect.set(v);
        },
      );
}
