import 'package:flutter/material.dart';

import '../art/bodies.dart';
import '../art/henna.dart';
import '../data/words.dart';

/// A row of choices that scrolls sideways.
class Choices extends StatelessWidget {
  final List<String> ids;
  final String chosen;
  final ValueChanged<String> onPick;
  final String group;

  /// Label of the empty id.
  final String? none;
  const Choices({super.key, required this.ids, required this.chosen, required this.onPick, required this.group, this.none});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 46,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final id in ids)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: _Pill(
                  key: Key('$group-${id.isEmpty ? 'all' : id}'),
                  label: id.isEmpty ? context.t(none!) : context.t(id),
                  on: id == chosen,
                  onTap: () => onPick(id),
                ),
              ),
          ],
        ),
      );
}

class _Pill extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _Pill({super.key, required this.label, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? scheme.primary : Colors.white,
        shape: StadiumBorder(side: BorderSide(color: on ? scheme.primary : const Color(0xFFE2CFB4))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            widthFactor: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(label, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: on ? Colors.white : scheme.onSurface)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round swatches with a name for screen readers.
class Swatches extends StatelessWidget {
  final String group;
  final List<Color> colors;
  final int chosen;
  final ValueChanged<int> onPick;
  const Swatches({super.key, required this.group, required this.colors, required this.chosen, required this.onPick});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < colors.length; i++)
          Semantics(
            button: true,
            selected: i == chosen,
            label: '${context.t(group)} ${i + 1}',
            child: InkResponse(
              key: Key('$group-$i'),
              radius: 24,
              onTap: () => onPick(i),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: colors[i],
                    shape: BoxShape.circle,
                    border: Border.all(color: i == chosen ? Theme.of(context).colorScheme.secondary : const Color(0x33000000), width: i == chosen ? 3.4 : 1),
                  ),
                ),
              ),
            ),
          ),
      ]);
}

/// Asks for the name; null when closed without a choice.
Future<String?> askName(BuildContext context, String now) => showDialog<String>(context: context, builder: (_) => _NameDialog(now));

class _NameDialog extends StatefulWidget {
  final String now;
  const _NameDialog(this.now);

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _text = TextEditingController(text: widget.now);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.t('name'), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        content: TextField(
          key: const Key('name-input'),
          controller: _text,
          autofocus: true,
          maxLength: 14,
          textInputAction: TextInputAction.done,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          onSubmitted: (v) => Navigator.pop(context, v),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(key: const Key('name-clear'), onPressed: () => Navigator.pop(context, ''), child: Text(context.t('clear'))),
          FilledButton(key: const Key('name-ok'), onPressed: () => Navigator.pop(context, _text.text), child: Text(context.t('ok'))),
        ],
      );
}

const styleChoices = ['', ...styles];
const bodyChoices = bodyIds;

void say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
