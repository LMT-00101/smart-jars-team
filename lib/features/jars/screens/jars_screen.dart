// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../data/models/jar.dart';
import '../../../shared/widgets/jar_tile.dart';
import '../../../shared/widgets/snack.dart';
import '../providers.dart';
import '../widgets/jar_form_sheet.dart';
import '../widgets/jar_sheet.dart';
import '../widgets/sweep_sheet.dart';
import '../widgets/jars_pie_chart.dart';

/// "Quản lý hũ": allocation chart, jar list, add / edit / delete, transfer.
class JarsScreen extends ConsumerWidget {
  const JarsScreen({super.key});

  Future<void> _openForm(BuildContext context, {Jar? jar}) async {
    final message = await showJarFormSheet(context, jar: jar);
    if (message != null && context.mounted) showSnack(context, message);
  }

  Future<void> _openJar(BuildContext context, Jar jar) async {
    final message = await showJarSheet(context, jar);
    if (message != null && context.mounted) showSnack(context, message);
  }

  Future<void> _openSweep(BuildContext context) async {
    final message = await showSweepSheet(context);
    if (message != null && context.mounted) showSnack(context, message);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jars = ref.watch(jarsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(S.tabJars),
        actions: [
          PopupMenuButton<String>(
            key: const ValueKey('jars-menu'),
            tooltip: S.moreOptions,
            onSelected: (value) {
              if (value == 'sweep') _openSweep(context);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                key: ValueKey('menu-sweep'),
                value: 'sweep',
                child: Text(S.sweepTitle),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: const Text(S.addJar),
      ),
      body: jars.when(
        data: (list) => RefreshIndicator(
          onRefresh: () => ref.read(jarsProvider.notifier).refresh(),
          child: _JarsList(
            jars: list,
            onTapJar: (jar) => _openJar(context, jar),
          ),
        ),
        error: (error, _) => _ErrorView(
          message: S.errorMessage(error),
          onRetry: () => ref.invalidate(jarsProvider),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
      ),
    );
  }
}

class _JarsList extends StatelessWidget {
  const _JarsList({required this.jars, required this.onTapJar});

  final List<Jar> jars;
  final ValueChanged<Jar> onTapJar;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = jars.fold<int>(0, (sum, j) => sum + j.balance);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // Room at the bottom so the FAB does not cover the last jar.
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  S.jarsTotal,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: JarsColors.of(context).mutedText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatMoney(total),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Text(S.jarsChartTitle, style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                JarsPieChart(jars: jars),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => context.push(Routes.jarTransfer),
          icon: const Icon(Icons.compare_arrows),
          label: const Text(S.actionJarTransfer),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('open-plan'),
          onPressed: () => context.push(Routes.plan),
          icon: const Icon(Icons.event_note_outlined),
          label: const Text(S.planTitle),
        ),
        const SizedBox(height: 12),
        if (jars.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(S.jarsEmpty, textAlign: TextAlign.center),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final jar in jars)
                  JarTile(jar: jar, onTap: () => onTapJar(jar)),
              ],
            ),
          ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(S.loadFailed),
            const SizedBox(height: 4),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text(S.retry)),
          ],
        ),
      ),
    );
  }
}
