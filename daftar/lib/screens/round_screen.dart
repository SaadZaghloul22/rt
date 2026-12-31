import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../l10n/strings.dart';
import '../services/messages.dart';
import '../state/app_state.dart';
import '../widgets/common.dart';

/// Opens one customer's chat after another. The owner presses send in WhatsApp and comes back;
/// the next chat then opens by itself after a short pause that can be stopped.
class RoundScreen extends StatefulWidget {
  final List<Customer> customers;
  final String Function(Customer) message;
  final Future<void> Function(Customer)? onOpened;

  /// Replaced in tests.
  final Future<bool> Function(Uri)? open;
  const RoundScreen({super.key, required this.customers, required this.message, this.onOpened, this.open});

  static const pause = Duration(milliseconds: 1800);

  @override
  State<RoundScreen> createState() => RoundScreenState();
}

class RoundScreenState extends State<RoundScreen> with WidgetsBindingObserver {
  int index = 0;
  int opened = 0;
  bool auto = true;

  /// A chat is open and the owner has not come back yet.
  bool _away = false;

  /// This app really went to the background; a "which app?" question alone does not count.
  bool _left = false;
  Timer? _timer;

  bool get done => index >= widget.customers.length;
  bool get waiting => _timer?.isActive ?? false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => openCurrent());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_away) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _left = true;
    if (state != AppLifecycleState.resumed) return;
    _away = false;
    if (!_left) return setState(() {});
    setState(() => index++);
    if (!done && auto) _timer = Timer(RoundScreen.pause, () => mounted ? openCurrent() : null);
  }

  Future<void> openCurrent() async {
    _timer?.cancel();
    if (done || _away) return;
    final c = widget.customers[index];
    final app = context.read<AppState>();
    final uri = whatsappUri(c.phone, app.country.dial, widget.message(c));
    _away = true;
    _left = false;
    final ok = uri != null && await (widget.open ?? openExternal)(uri);
    if (!mounted) return;
    if (!ok) {
      setState(() {
        _away = false;
        auto = false;
      });
      toast(tx(app.lang, 'round_failed'));
      return;
    }
    opened++;
    await widget.onOpened?.call(c);
  }

  void stop() => setState(() {
        auto = false;
        _timer?.cancel();
      });

  void resume() {
    setState(() => auto = true);
    openCurrent();
  }

  void skip() {
    _timer?.cancel();
    setState(() => index++);
    if (!done && auto) setState(() => _timer = Timer(RoundScreen.pause, () => mounted ? openCurrent() : null));
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.customers.length;
    final hint = Theme.of(context).hintColor;
    return Scaffold(
      appBar: AppBar(title: Text(done ? context.t('round_done') : context.t('round_of', {'a': index + 1, 'b': total}))),
      body: Column(children: [
        LinearProgressIndicator(value: total == 0 ? 1 : index / total, minHeight: 5),
        Expanded(
          child: done
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.check_circle_rounded, size: 72, color: Color(0xFF1E8A57)),
                      const SizedBox(height: 16),
                      Text(context.t('round_done_body', {'n': opened}), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.7)),
                    ]),
                  ),
                )
              : _next(context, widget.customers[index], hint),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: done
                ? SizedBox(
                    width: double.infinity,
                    child: FilledButton(key: const Key('round-close'), onPressed: () => Navigator.of(context).pop(), child: Text(context.t('close'))),
                  )
                : Row(children: [
                    OutlinedButton(
                      key: const Key('round-skip'),
                      style: OutlinedButton.styleFrom(minimumSize: const Size(84, 52)),
                      onPressed: skip,
                      child: Text(context.t('round_skip')),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: waiting
                          ? FilledButton.icon(
                              key: const Key('round-pause'),
                              onPressed: stop,
                              icon: const Icon(Icons.pause_rounded),
                              label: Text(context.t('round_pause')),
                            )
                          : FilledButton.icon(
                              key: const Key('round-open'),
                              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E8A57), foregroundColor: Colors.white),
                              onPressed: resume,
                              icon: const Icon(Icons.chat_rounded),
                              label: Text(context.t('round_open', {'name': widget.customers[index].name}), maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                    ),
                  ]),
          ),
        ),
      ]),
    );
  }

  Widget _next(BuildContext context, Customer c, Color hint) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(children: [
            Avatar(c.name, size: 52),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(context.t('round_next'), style: TextStyle(fontSize: 13, color: hint)),
                Text(c.name, key: const Key('round-name'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                Text(ltrPhone(c.phone), style: TextStyle(fontSize: 13.5, color: hint)),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(widget.message(c), style: const TextStyle(fontSize: 14.5, height: 1.7)),
            ),
          ),
          if (waiting)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.4)),
                const SizedBox(width: 10),
                Text(context.t('round_soon'), style: TextStyle(color: hint)),
              ]),
            ),
        ],
      );
}
