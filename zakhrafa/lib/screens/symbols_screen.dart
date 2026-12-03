import 'package:flutter/material.dart';

import '../core/styles.dart';
import '../l10n/strings.dart';
import '../widgets/common.dart';

/// Symbols grouped by kind; tap copies, long-press adds to the name.
class SymbolsScreen extends StatelessWidget {
  final ValueChanged<String> onAdd;
  const SymbolsScreen({super.key, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(context.t('symbols_sub'), style: const TextStyle(height: 1.6)),
        for (final g in symbolGroups.entries) ...[
          SectionTitle(context.t('g_${g.key}')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in g.value)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => copyStyled(context, s),
                onLongPress: () => onAdd(s),
                child: Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Text(s, style: const TextStyle(fontSize: 24)),
                ),
              ),
          ]),
        ],
      ],
    );
  }
}
