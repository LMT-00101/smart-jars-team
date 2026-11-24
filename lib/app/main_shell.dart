// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/strings.dart';
import '../data/providers.dart';
import '../features/history/providers.dart';
import '../features/notifications/providers.dart';

/// Bottom navigation with the 5 main tabs. While it is shown (signed in) it
/// polls the notifications every 15 seconds, only when the app is in the
/// foreground.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// Index of the History tab: reloaded each time it is opened.
  static const historyIndex = 3;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final poller = ref.read(notificationPollerProvider);
    _lifecycle = AppLifecycleListener(
      onResume: poller.start,
      onHide: poller.stop,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      poller.start();
      // Android 13+ asks once; later calls return the saved answer.
      ref
          .read(localNotificationServiceProvider)
          .requestPermission()
          .catchError((_) => false);
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == MainShell.historyIndex) {
      ref.read(historyProvider.notifier).refresh();
    }
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keeps the poller alive (and the same instance) while the shell is shown.
    ref.watch(notificationPollerProvider);
    return Scaffold(
      body: widget.navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: widget.navigationShell.currentIndex,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: S.tabHome,
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings),
            label: S.tabJars,
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner),
            label: S.tabScan,
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: S.tabHistory,
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: S.tabSettings,
          ),
        ],
      ),
    );
  }
}
