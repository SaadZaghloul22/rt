import 'package:flutter/material.dart';

import '../data/brands.dart';
import '../store/remotes.dart';
import 'pair_screen.dart';

class BrandScreen extends StatefulWidget {
  final Remotes remotes;
  final Kind kind;
  const BrandScreen({super.key, required this.remotes, required this.kind});

  @override
  State<BrandScreen> createState() => _BrandScreenState();
}

class _BrandScreenState extends State<BrandScreen> {
  late final _all = brandsOf(widget.remotes.codes, widget.kind);
  String _query = '';

  void _open(String brand) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => PairScreen(remotes: widget.remotes, kind: widget.kind, brand: brand)));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = [for (final b in _all) if (brandMatches(b, _query)) b];
    return Scaffold(
      appBar: AppBar(title: Text('ماركة ال${widget.kind.label}')),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              key: const Key('search'),
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'اكتب اسم الماركة',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
              ),
            ),
          ),
          Expanded(
            child: ListView(children: [
              for (final b in shown)
                ListTile(
                  key: Key('brand-$b'),
                  title: Text(brandName(b), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  subtitle: brandName(b) == b ? null : Text(b),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _open(b),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: OutlinedButton(
                  key: const Key('brand-other'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                  onPressed: () => _open('ماركة تانية'),
                  child: const Text('مش لاقي الماركة؟ جرّب الأكواد العامة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
              if (widget.kind == Kind.box)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Text(
                    'أكواد الرسيفرات المحلية قليل منها منشور، فممكن رسيفرك ما يبقاش موجود. التلفزيونات والمكيفات تغطيتها أحسن بكتير.',
                    style: TextStyle(fontSize: 13.5, height: 1.6, color: scheme.onSurfaceVariant),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
