// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../data/models/receipt.dart';
import '../../../shared/widgets/info_row.dart';
import '../../jars/providers.dart';
import '../providers.dart';

/// "Chi tiết hóa đơn": photo, shop, date, lines and totals. Shows [initial]
/// (from the list, without photo) until `GET /receipts/{id}` answers.
class ReceiptDetailScreen extends ConsumerWidget {
  const ReceiptDetailScreen({super.key, required this.id, this.initial});

  final String id;
  final Receipt? initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(receiptProvider(id));
    final receipt = async.value ?? initial;
    return Scaffold(
      appBar: AppBar(title: const Text(S.receiptDetailTitle)),
      body: receipt != null
          ? _Details(receipt: receipt, loadingImage: async.isLoading)
          : async.hasError
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    S.errorMessage(async.error!),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => ref.invalidate(receiptProvider(id)),
                    child: const Text(S.retry),
                  ),
                ],
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.receipt, required this.loadingImage});

  final Receipt receipt;
  final bool loadingImage;

  static final DateFormat _date = DateFormat('dd/MM/yyyy');

  void _zoom(BuildContext context, MemoryImage image) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: InteractiveViewer(maxScale: 5, child: Image(image: image)),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = receipt;
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final jarName = (ref.watch(jarsProvider).value ?? const [])
        .where((j) => j.id == r.jarId)
        .map((j) => j.name)
        .firstOrNull;
    final image = r.imageBase64 == null
        ? null
        : MemoryImage(base64Decode(r.imageBase64!));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (image != null)
          GestureDetector(
            onTap: () => _zoom(context, image),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(colors.radiusMedium),
              child: Image(
                key: const ValueKey('receipt-image'),
                image: image,
                height: 240,
                fit: BoxFit.contain,
              ),
            ),
          )
        else if (r.hasImage && loadingImage)
          const SizedBox(
            height: 120,
            child: Center(child: CircularProgressIndicator()),
          ),
        const SizedBox(height: 12),
        Text(
          r.merchant,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                InfoRow(S.purchaseDate, value: _date.format(r.purchasedAt)),
                InfoRow(
                  S.expenseCategoryLabel,
                  value: S.expenseCategory(r.category),
                ),
                if (jarName != null) InfoRow(S.receiptJar, value: jarName),
                InfoRow(S.readBy, value: S.ocrSourceLabel(r.ocrSource)),
                if (r.note != null) InfoRow(S.note, value: r.note),
              ],
            ),
          ),
        ),
        if (r.items.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(S.receiptItems, style: theme.textTheme.titleSmall),
          Card(
            child: Column(
              children: [
                for (final item in r.items)
                  ListTile(
                    dense: true,
                    title: Text(item.name),
                    subtitle: item.unitPrice == null
                        ? Text('x${item.qty}')
                        : Text(
                            'x${item.qty} · ${formatMoney(item.unitPrice!)}',
                          ),
                    trailing: Text(formatMoney(item.amount)),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                if (r.subtotal != null)
                  InfoRow(S.subtotal, value: formatMoney(r.subtotal!)),
                if (r.discount != null)
                  InfoRow(S.discount, value: formatMoney(r.discount!)),
                InfoRow(S.receiptTotal, value: formatMoney(r.total)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: r.txId.isEmpty
              ? null
              : () => context.push(Routes.transactionDetail(r.txId)),
          icon: const Icon(Icons.receipt_long_outlined),
          label: const Text(S.viewTransaction),
        ),
      ],
    );
  }
}
