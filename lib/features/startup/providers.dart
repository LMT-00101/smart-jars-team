import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../auth/providers.dart';

enum StartupPhase { idle, connecting, failed, done }

class StartupState {
  const StartupState({
    this.phase = StartupPhase.idle,
    this.waking = false,
    this.error,
  });

  final StartupPhase phase;

  /// True when `/health` is slow: the free Render server is waking up.
  final bool waking;
  final Object? error;
}

/// After this delay without a `/health` answer, the splash shows
/// "Đang đánh thức máy chủ…".
final wakeThresholdProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 3),
);

/// Opening sequence: wake the server (`GET /health`), then restore the session.
class StartupController extends Notifier<StartupState> {
  @override
  StartupState build() => const StartupState();

  Future<void> start() async {
    if (state.phase == StartupPhase.connecting) return;
    state = const StartupState(phase: StartupPhase.connecting);

    final wakeTimer = Timer(ref.read(wakeThresholdProvider), () {
      if (ref.mounted && state.phase == StartupPhase.connecting) {
        state = const StartupState(
          phase: StartupPhase.connecting,
          waking: true,
        );
      }
    });
    try {
      await ref.read(apiClientProvider).checkHealth();
      await ref.read(sessionProvider.notifier).restore();
      if (ref.mounted) state = const StartupState(phase: StartupPhase.done);
    } catch (e) {
      if (ref.mounted) {
        state = StartupState(phase: StartupPhase.failed, error: e);
      }
    } finally {
      wakeTimer.cancel();
    }
  }
}

final startupProvider = NotifierProvider<StartupController, StartupState>(
  StartupController.new,
);
