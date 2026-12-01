// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../data/models/jar.dart';
import '../../../shared/widgets/jar_avatar.dart';
import '../providers.dart';
import 'jar_form_sheet.dart';
import 'jar_move_tab.dart';

/// Opens the sheet of [jar]. Resolves to a message to show after closing
/// (moved / saved / deleted), or null when dismissed.
Future<String?> showJarSheet(BuildContext context, Jar jar) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => JarSheet(jar: jar),
    );

/// Bottom sheet of one jar: icon, name and balance, then two tabs —
/// "Chuyển tiền" (default) and "Sửa hũ".
class JarSheet extends ConsumerWidget {
  const JarSheet({super.key, required this.jar});

  final Jar jar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final current =
        ref
            .watch(jarsProvider)
            .value
            ?.where((j) => j.id == jar.id)
            .firstOrNull ??
        jar;
    final media = MediaQuery.of(context);
    final height = (media.size.height * 0.85).clamp(
      0.0,
      media.size.height - media.viewInsets.bottom - media.padding.top - 48,
    );
    void close(String message) => Navigator.of(context).pop(message);

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        child: SizedBox(
          height: height,
          child: DefaultTabController(
            length: 2,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Row(
                    children: [
                      JarAvatar(icon: current.icon, color: current.color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              current.name,
                              key: const ValueKey('jar-sheet-name'),
                              style: theme.textTheme.titleLarge,
                            ),
                            Text(
                              formatMoney(current.balance),
                              key: const ValueKey('jar-sheet-balance'),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const TabBar(
                  tabs: [
                    Tab(key: ValueKey('tab-transfer'), text: S.jarTabTransfer),
                    Tab(key: ValueKey('tab-edit'), text: S.editJar),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                        child: JarMoveTab(jar: current, onDone: close),
                      ),
                      SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                        child: JarForm(
                          jar: jar,
                          showHeader: false,
                          onDone: close,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
