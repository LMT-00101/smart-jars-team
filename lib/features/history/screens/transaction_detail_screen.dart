// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/money_format.dart';
import '../../../core/strings.dart';
import '../../../data/models/money_transaction.dart';
import '../../../shared/widgets/info_row.dart';
import '../../../shared/widgets/status_tag.dart';
import '../../../shared/widgets/transaction_tile.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/snack.dart';
import '../../auth/providers.dart';
import '../../notifications/providers.dart';
import '../providers.dart';

/// "Chi tiết giao dịch". Shows [initial] (passed from the list) right away and
/// replaces it with the server copy once `GET /transactions/{id}` answers.
///
/// The order block (Giá gốc, Giá giảm, Dịch vụ, Mô tả) is shown only for
/// transactions with an `order` (expenses saved from a receipt). The
/// "Yêu cầu hoàn/hủy" is offered for recent successful outgoing payments
/// ([MoneyTransaction.canRequestRefund]); it only changes the status.
class TransactionDetailScreen extends ConsumerWidget {
  const TransactionDetailScreen({super.key, required this.id, this.initial});

  final String id;
  final MoneyTransaction? initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(transactionProvider(id));
    final tx = async.value ?? initial;
    return Scaffold(
      appBar: AppBar(title: const Text(S.txDetailTitle)),
      body: tx != null
          ? _Details(transaction: tx)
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
                    onPressed: () => ref.invalidate(transactionProvider(id)),
                    child: const Text(S.retry),
                  ),
                ],
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}

/// Bottom sheet asking for an optional reason. Null when cancelled.
Future<String?> showRefundSheet(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _RefundSheet(),
    );

/// Owns its text controller so it outlives the closing animation.
class _RefundSheet extends StatefulWidget {
  const _RefundSheet();

  @override
  State<_RefundSheet> createState() => _RefundSheetState();
}

class _RefundSheetState extends State<_RefundSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(S.refundSheetTitle, style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          Text(S.refundSheetNote, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          TextField(
            controller: _reason,
            maxLength: 200,
            maxLines: 2,
            decoration: const InputDecoration(labelText: S.refundReason),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_reason.text),
            child: const Text(S.sendRefundRequest),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(S.cancel),
          ),
        ],
      ),
    );
  }
}

class _Details extends ConsumerStatefulWidget {
  const _Details({required this.transaction});

  final MoneyTransaction transaction;

  @override
  ConsumerState<_Details> createState() => _DetailsState();
}

class _DetailsState extends ConsumerState<_Details> {
  bool _sending = false;

  /// Shown until the reloaded transaction arrives.
  MoneyTransaction? _updated;

  Future<void> _requestRefund(MoneyTransaction tx) async {
    final reason = await showRefundSheet(context);
    if (reason == null || !mounted) return;
    setState(() => _sending = true);
    try {
      final updated = await ref
          .read(transactionRepositoryProvider)
          .requestRefund(tx.id, reason: reason);
      if (!mounted) return;
      setState(() => _updated = updated);
      ref.invalidate(transactionProvider(tx.id));
      ref.invalidate(historyProvider);
      ref.invalidate(notificationsProvider);
      showSnack(context, S.refundRequested);
    } catch (e) {
      if (mounted) showSnack(context, S.errorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.transaction;
    final updated = _updated;
    // The server copy wins once it reflects the request.
    final tx = updated != null && !shown.isRefundRequested ? updated : shown;
    return _DetailsView(
      transaction: tx,
      canRequestRefund: tx.canRequestRefund(ref.read(clockProvider)()),
      sending: _sending,
      onRequestRefund: () => _requestRefund(tx),
    );
  }
}

class _DetailsView extends StatelessWidget {
  const _DetailsView({
    required this.transaction,
    required this.canRequestRefund,
    required this.sending,
    required this.onRequestRefund,
  });

  final bool canRequestRefund;
  final bool sending;
  final VoidCallback onRequestRefund;

  final MoneyTransaction transaction;

  static final DateFormat _time = DateFormat('HH:mm, dd/MM/yyyy');

  /// The bank side for top-ups / withdrawals, otherwise the source.
  static String _account(MoneyTransaction tx) {
    if (tx.source.kind == 'bank') return tx.source.label;
    if (tx.target.kind == 'bank') return tx.target.label;
    return tx.source.label;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tx = transaction;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Center(
          child: CircleAvatar(
            radius: 28,
            child: Icon(transactionIcon(tx.type)),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          tx.title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                InfoRow(S.txStatusLabel, child: StatusTag(status: tx.status)),
                if (tx.createdAt != null)
                  InfoRow(
                    S.txTime,
                    value: _time.format(tx.createdAt!.toLocal()),
                  ),
                InfoRow(S.txCode, value: tx.code),
                InfoRow(S.txAccount, value: _account(tx)),
                InfoRow(S.txSource, value: tx.source.label),
                InfoRow(S.txTarget, value: tx.target.label),
                if (tx.category != null)
                  InfoRow(
                    S.expenseCategoryLabel,
                    value: S.expenseCategory(tx.category!),
                  ),
                if (tx.note != null) InfoRow(S.note, value: tx.note),
                if (tx.failureReason != null)
                  InfoRow(
                    S.txReason,
                    value: S.failureReason(tx.failureReason!),
                  ),
                if (tx.refundRequestedAt != null)
                  InfoRow(
                    S.refundRequestedAt,
                    value: _time.format(tx.refundRequestedAt!.toLocal()),
                  ),
                if (tx.refundReason != null)
                  InfoRow(S.refundReasonLabel, value: tx.refundReason),
                const Divider(),
                InfoRow(S.txTotal, value: formatMoney(tx.amount)),
              ],
            ),
          ),
        ),
        if (tx.order != null) ...[
          const SizedBox(height: 16),
          Text(S.orderInfo, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            key: const ValueKey('order-block'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  InfoRow(
                    S.originalPrice,
                    value: formatMoney(tx.order!.originalPrice),
                  ),
                  InfoRow(
                    S.discountPrice,
                    value: formatMoney(tx.order!.discount),
                  ),
                  if (tx.order!.service != null)
                    InfoRow(S.service, value: tx.order!.service),
                  if (tx.order!.orderCode != null)
                    InfoRow(S.orderCode, value: tx.order!.orderCode),
                  if (tx.order!.description != null)
                    InfoRow(S.description, value: tx.order!.description),
                ],
              ),
            ),
          ),
          if (tx.receiptId != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () =>
                  context.push(Routes.receiptDetail(tx.receiptId!)),
              icon: const Icon(Icons.receipt_outlined),
              label: const Text(S.viewReceipt),
            ),
          ],
        ],
        if (canRequestRefund) ...[
          const SizedBox(height: 24),
          OutlinedButton.icon(
            key: const ValueKey('refund-button'),
            style: OutlinedButton.styleFrom(
              foregroundColor: JarsColors.of(context).danger,
            ),
            onPressed: sending ? null : onRequestRefund,
            icon: sending
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.undo),
            label: const Text(S.requestRefund),
          ),
        ],
      ],
    );
  }
}
