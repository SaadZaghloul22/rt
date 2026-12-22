import 'package:flutter/material.dart';

import '../store/remotes.dart';
import 'pair_screen.dart';

/// Rename, change the code or delete a saved remote.
class RemoteMenu extends StatelessWidget {
  final Remotes remotes;
  final SavedRemote remote;
  const RemoteMenu({super.key, required this.remotes, required this.remote});

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        key: const Key('remote-menu'),
        onSelected: (v) async {
          final nav = Navigator.of(context);
          switch (v) {
            case 'code':
              nav.push(MaterialPageRoute<void>(builder: (_) => PairScreen(remotes: remotes, kind: remote.kind, brand: remote.brand, changing: remote)));
            case 'name':
              final name = await showDialog<String>(context: context, builder: (_) => _NameDialog(remote.name));
              if (name != null && name.trim().isNotEmpty) remotes.update(remotes.byId(remote.id).copy(name: name.trim()));
            case 'delete':
              final sure = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text('تمسح «${remote.name}»؟'),
                  content: const Text('هتقدر تضيفه تاني من الأول.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('لأ')),
                    TextButton(key: const Key('delete-yes'), onPressed: () => Navigator.pop(context, true), child: const Text('امسحه')),
                  ],
                ),
              );
              if (sure == true) {
                nav.pop();
                remotes.remove(remote.id);
              }
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'code', child: Text('الأزرار مش مظبوطة؟ جرّب كود تاني')),
          PopupMenuItem(value: 'name', child: Text('غيّر الاسم')),
          PopupMenuItem(value: 'delete', child: Text('امسح الريموت')),
        ],
      );
}

class _NameDialog extends StatefulWidget {
  final String name;
  const _NameDialog(this.name);

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('اسم الريموت'),
        content: TextField(
          controller: _text,
          autofocus: true,
          maxLength: 30,
          decoration: const InputDecoration(hintText: 'مثلاً: مكيف أوضة النوم'),
          onSubmitted: (v) => Navigator.pop(context, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(context, _text.text), child: const Text('حفظ')),
        ],
      );
}
