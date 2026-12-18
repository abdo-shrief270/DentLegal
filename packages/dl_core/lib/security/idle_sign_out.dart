import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyEvent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../config/core_config.dart';
import '../session/app_session.dart';

/// The dentist web app's stand-in for the biometric lock (a browser has none): a signed-in dentist who has not
/// touched the mouse or keyboard for [timeout] is signed out, so a case file is not left open on a shared clinic
/// computer. Off on the phone, where the biometric lock covers this (S5.4).
class IdleSignOut extends ConsumerStatefulWidget {
  const IdleSignOut({required this.child, this.enabled = kIsWeb, this.timeout = defaultTimeout, this.checkEvery = const Duration(minutes: 1), super.key});

  static const defaultTimeout = Duration(minutes: 30);

  final Widget child;
  final bool enabled;
  final Duration timeout;
  final Duration checkEvery;

  @override
  ConsumerState<IdleSignOut> createState() => _IdleSignOutState();
}

class _IdleSignOutState extends ConsumerState<IdleSignOut> {
  Timer? _timer;

  /// Checks since the last mouse or keyboard activity (a tick counter, not a clock: timer-driven, so tests can fake it).
  int _idleTicks = 0;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) return;
    _timer = Timer.periodic(widget.checkEvery, (_) => _check());
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (widget.enabled) HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent _) {
    _active();
    return false; // never consumes the key
  }

  void _active() => _idleTicks = 0;

  Future<void> _check() async {
    _idleTicks++;
    if (widget.checkEvery * _idleTicks < widget.timeout || !ref.read(appSessionProvider).isSignedIn) return;
    _idleTicks = 0;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final message = ref.read(coreConfigProvider).strings.idleSignedOut;
    await ref.read(appSessionProvider).signOut();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => !widget.enabled
      ? widget.child
      : Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _active(),
          onPointerHover: (_) => _active(),
          onPointerSignal: (_) => _active(),
          child: widget.child,
        );
}
