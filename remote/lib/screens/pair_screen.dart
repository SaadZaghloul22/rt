import 'dart:async';

import 'package:flutter/material.dart';

import '../data/brands.dart';
import '../services/store_prompts.dart';
import '../store/remotes.dart';
import '../widgets/shell.dart';
import 'open_remote.dart';

/// Finds the code: send, ask whether the device answered, go to the next one.
class PairScreen extends StatefulWidget {
  final Remotes remotes;
  final Kind kind;
  final String brand;

  /// Set when an existing remote gets another code.
  final SavedRemote? changing;
  const PairScreen({super.key, required this.remotes, required this.kind, required this.brand, this.changing});

  @override
  State<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends State<PairScreen> {
  late final _codes = candidatesFor(widget.remotes.codes, widget.kind, widget.brand);
  late int _at;
  bool _tried = false;
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    final old = widget.changing == null ? -1 : _codes.indexWhere((c) => c.id == widget.changing!.code);
    _at = old + 1 < _codes.length ? old + 1 : 0;
  }

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  void _send() {
    final id = _codes[_at].id;
    if (widget.kind == Kind.ac) {
      widget.remotes.sendAc(id, const AcState(on: true), starting: true);
    } else {
      widget.remotes.press(id, 'power');
    }
    setState(() => _tried = true);
  }

  void _move(int by) => setState(() {
        _at = (_at + by) % _codes.length;
        _tried = false;
      });

  void _toggleAuto() {
    if (_auto != null) {
      setState(() {
        _auto!.cancel();
        _auto = null;
      });
      return;
    }
    if (!_tried) _send();
    setState(() {
      _auto = Timer.periodic(const Duration(milliseconds: 2200), (t) {
        if (_at == _codes.length - 1) {
          setState(() {
            t.cancel();
            _auto = null;
          });
          return;
        }
        _move(1);
        _send();
      });
    });
  }

  void _save() {
    _auto?.cancel();
    final nav = Navigator.of(context), code = _codes[_at].id, old = widget.changing;
    if (old != null) {
      widget.remotes.update(widget.remotes.byId(old.id).copy(code: code));
      nav.pop();
      return;
    }
    final r = widget.remotes.add(widget.kind, widget.brand, code);
    StorePrompts.success();
    nav.pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => openRemote(widget.remotes, r)), (route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = _codes[_at], own = _codes.where((x) => x.documented).length, auto = _auto != null;
    final ac = widget.kind == Kind.ac;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.kind.label} ${brandName(widget.brand)}')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(children: [
            const NoIrCard(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'وجّه طرف الموبايل اللي فوق ناحية الجهاز، من مسافة متر أو اتنين، ودوس الزرار.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, height: 1.6, color: scheme.onSurface),
              ),
            ),
            const SizedBox(height: 18),
            const IrLight(),
            const SizedBox(height: 18),
            SizedBox(
              width: 172,
              child: RubberKey(
                key: const Key('try'),
                plastic: Plastic.dark,
                color: powerRed,
                height: 172,
                radius: const BorderRadius.all(Radius.circular(86)),
                label: 'جرّب زرار التشغيل',
                onPressed: _send,
                child: const Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.power_settings_new_rounded, size: 62),
                  Text('جرّب التشغيل', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
            const SizedBox(height: 20),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(key: const Key('prev'), onPressed: _at == 0 ? null : () => _move(-1), icon: const Icon(Icons.chevron_left_rounded, size: 32), tooltip: 'الكود اللي قبله'),
              Column(children: [
                Text('كود ${_at + 1} من ${_codes.length}', key: const Key('code-count'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                Text(
                  c.documented ? 'مسجّل لماركة ${brandName(widget.brand)}' : 'كود عام من ماركات تانية',
                  style: TextStyle(fontSize: 13.5, color: c.documented ? const Color(0xFF8FE3A9) : const Color(0xFFFFC98A)),
                ),
              ]),
              IconButton(key: const Key('skip'), onPressed: _at == _codes.length - 1 ? null : () => _move(1), icon: const Icon(Icons.chevron_right_rounded, size: 32), tooltip: 'الكود اللي بعده'),
            ]),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _tried
                  ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text(
                        auto ? 'أول ما الجهاز يستجيب دوس «وقف»' : (ac ? 'المكيف زمّر أو اشتغل؟' : 'الجهاز فتح أو قفل؟'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      if (!auto)
                        Row(children: [
                          Expanded(child: FilledButton(key: const Key('works'), onPressed: _save, child: const FittedBox(child: Text('أيوه، احفظه')))),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.tonal(
                              key: const Key('next'),
                              onPressed: () {
                                _move(1);
                                _send();
                              },
                              child: const FittedBox(child: Text('لأ، اللي بعده')),
                            ),
                          ),
                        ]),
                    ])
                  : Text(
                      own == 0
                          ? 'الماركة دي ملهاش كود منشور عندنا. هنجرّب أكتر الأكواد انتشارًا، وفي ماركات كتير بتستخدمها.'
                          : 'عندنا $own ${own == 1 ? 'كود' : own == 2 ? 'كودين' : own < 11 ? 'أكواد' : 'كود'} للماركة دي، وبعدهم أكواد عامة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14.5, height: 1.6, color: scheme.onSurfaceVariant),
                    ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              key: const Key('auto'),
              onPressed: _toggleAuto,
              icon: Icon(auto ? Icons.stop_circle_outlined : Icons.fast_forward_rounded),
              label: Text(auto ? 'وقف' : 'جرّب الأكواد ورا بعض لوحدك', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            if (!auto && _tried && _at > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Text('وقفت متأخر؟ ارجع كود واحد بالسهم وجرّبه تاني.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: scheme.onSurfaceVariant)),
              ),
          ]),
        ),
      ),
    );
  }
}
