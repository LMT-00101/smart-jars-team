// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';
import '../providers.dart';

/// Wakes the server and restores the session; the router leaves this screen
/// once the session status is known.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(startupProvider.notifier).start());
  }

  @override
  Widget build(BuildContext context) {
    final startup = ref.watch(startupProvider);
    final theme = Theme.of(context);
    final jars = JarsColors.of(context);
    final logoSize = (theme.textTheme.displayLarge?.fontSize ?? 57) * 1.4;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.savings_rounded,
                  size: logoSize,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(S.appName, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 4),
                Text(
                  S.appTagline,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: jars.mutedText,
                  ),
                ),
                const SizedBox(height: 40),
                if (startup.phase == StartupPhase.failed) ...[
                  Icon(Icons.cloud_off_rounded, color: jars.danger),
                  const SizedBox(height: 8),
                  Text(S.splashFailed, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    S.errorMessage(startup.error ?? Object()),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: jars.mutedText,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => ref.read(startupProvider.notifier).start(),
                    icon: const Icon(Icons.refresh),
                    label: const Text(S.retry),
                  ),
                ] else ...[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(
                    startup.waking ? S.splashWaking : S.splashConnecting,
                    style: theme.textTheme.titleMedium,
                  ),
                  if (startup.waking) ...[
                    const SizedBox(height: 4),
                    Text(
                      S.splashWakingHint,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: jars.mutedText,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
