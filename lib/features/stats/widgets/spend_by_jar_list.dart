// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../../../app/skins/jars_colors.dart';
import '../../../core/jar_style.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../data/models/stats.dart';

/// Display name of a spending source.
String spendLabel(SpendItem item) => switch (item.kind) {
  SpendKind.jar => item.label,
  SpendKind.wallet => S.wallet,
  SpendKind.card => S.statsLinkedCards,
};

/// Colour of a spending bar: the jar's own colour; the wallet, linked cards
/// and deleted jars (no colour) are grey.
Color spendColor(BuildContext context, SpendItem item) =>
    item.kind == SpendKind.jar && item.color != null
    ? Color(colorFromHex(item.color!))
    : JarsColors.of(context).mutedText;

/// Horizontal bars of spending per source, biggest first. Sources that spent
/// nothing are hidden.
class SpendByJarList extends StatelessWidget {
  const SpendByJarList({super.key, required this.data});

  final SpendByJar data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final items = data.items.where((i) => i.amount > 0).toList();
    var top = 1;
    for (final i in items) {
      if (i.amount > top) top = i.amount;
    }
    return Column(
      children: [
        for (final item in items)
          Padding(
            key: ValueKey('spend-${item.id ?? item.kind.name}'),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        spendLabel(item),
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      '${formatMoney(item.amount)} · ${item.percent.toStringAsFixed(1)}%',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(colors.radiusSmall),
                  child: SizedBox(
                    height: 10,
                    child: LayoutBuilder(
                      builder: (context, box) => Stack(
                        children: [
                          Container(
                            color: theme.colorScheme.surfaceContainerHighest,
                          ),
                          Container(
                            key: ValueKey(
                              'spend-bar-${item.id ?? item.kind.name}',
                            ),
                            width: box.maxWidth * item.amount / top,
                            color: spendColor(context, item),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
