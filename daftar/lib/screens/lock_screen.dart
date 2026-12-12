import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../state/app_state.dart';

enum PinMode { unlock, verify, create }

/// Four-digit PIN pad. [unlock] guards the app, [verify] confirms before turning the lock off,
/// [create] asks twice and returns the new PIN.
class LockScreen extends StatefulWidget {
  final PinMode mode;
  final VoidCallback? onUnlocked;
  const LockScreen({super.key, this.mode = PinMode.unlock, this.onUnlocked});

  @override
  State<LockScreen> createState() => LockScreenState();
}

class LockScreenState extends State<LockScreen> {
  String typed = '';
  String? first;
  String? message;
  bool error = false;
  bool forgot = false;

  void press(String d) {
    if (typed.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() {
      typed += d;
      error = false;
    });
    if (typed.length == 4) Future.delayed(const Duration(milliseconds: 120), _done);
  }

  void back() {
    if (typed.isEmpty) return;
    setState(() => typed = typed.substring(0, typed.length - 1));
  }

  void _done() {
    if (!mounted) return;
    final app = context.read<AppState>();
    switch (widget.mode) {
      case PinMode.unlock:
      case PinMode.verify:
        if (app.checkPin(typed)) {
          if (widget.mode == PinMode.verify) {
            Navigator.of(context).pop(true);
          } else {
            widget.onUnlocked?.call();
          }
        } else {
          HapticFeedback.heavyImpact();
          setState(() {
            typed = '';
            error = true;
            message = tx(app.lang, 'pin_wrong');
          });
        }
      case PinMode.create:
        if (first == null) {
          setState(() {
            first = typed;
            typed = '';
            message = null;
          });
        } else if (first == typed) {
          Navigator.of(context).pop(typed);
        } else {
          HapticFeedback.heavyImpact();
          setState(() {
            first = null;
            typed = '';
            error = true;
            message = tx(app.lang, 'pin_mismatch');
          });
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = switch (widget.mode) {
      PinMode.create => context.t(first == null ? 'pin_new' : 'pin_again'),
      _ => context.t('pin_enter'),
    };
    return Scaffold(
      appBar: widget.mode == PinMode.unlock ? null : AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.lock_rounded, size: 44, color: scheme.primary),
              const SizedBox(height: 14),
              Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                textDirection: TextDirection.ltr,
                children: [
                  for (var i = 0; i < 4; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      margin: const EdgeInsets.symmetric(horizontal: 9),
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < typed.length ? (error ? scheme.error : scheme.primary) : Colors.transparent,
                        border: Border.all(color: error ? scheme.error : scheme.primary, width: 2),
                      ),
                    ),
                ],
              ),
              SizedBox(
                height: 34,
                child: Center(child: Text(message ?? '', style: TextStyle(color: error ? scheme.error : null, fontWeight: FontWeight.w600))),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Column(children: [
                  for (final row in const [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9']])
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final d in row) _Key(d, onTap: () => press(d))]),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(width: 88, height: 76),
                    _Key('0', onTap: () => press('0')),
                    SizedBox(
                      width: 88,
                      height: 76,
                      child: IconButton(key: const Key('pin-back'), onPressed: back, icon: const Icon(Icons.backspace_outlined)),
                    ),
                  ]),
                ]),
              ),
              if (widget.mode == PinMode.unlock) ...[
                TextButton(
                  key: const Key('pin-forgot'),
                  onPressed: () => setState(() => forgot = !forgot),
                  child: Text(context.t('pin_forgot')),
                ),
                if (forgot)
                  Text(context.t('pin_forgot_body'),
                      textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.6, color: Theme.of(context).hintColor)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  final String digit;
  final VoidCallback onTap;
  const _Key(this.digit, {required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 88,
        height: 76,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Material(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            shape: const CircleBorder(),
            child: InkWell(
              key: Key('pin-$digit'),
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Center(child: Text(digit, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600))),
            ),
          ),
        ),
      );
}
