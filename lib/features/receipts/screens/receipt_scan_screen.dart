// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';
import '../../../data/providers.dart';
import '../../../data/services/receipt_scanner.dart';
import '../../../shared/widgets/snack.dart';
import '../providers.dart';
import 'receipt_review_screen.dart';

/// "Quét hóa đơn": take or pick a photo, wait for the reader (Gemini through
/// the backend, or ML Kit on the device when the server cannot), then review.
/// While reading, "Hủy" (or back) drops the result and returns to the choice.
class ReceiptScanScreen extends ConsumerWidget {
  const ReceiptScanScreen({super.key});

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    ImageSource source,
  ) async {
    try {
      final photo = await ref.read(photoPickerProvider).pick(source);
      if (photo != null) {
        await ref.read(receiptScanProvider.notifier).scan(photo);
      }
    } catch (e) {
      // Camera / gallery refused or unavailable.
      if (context.mounted) showSnack(context, S.errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(receiptScanProvider);
    ref.listen(receiptScanProvider, (_, next) {
      if (next is ScanDone) {
        context.pushReplacement(
          Routes.receiptReview,
          extra: ReceiptReviewArgs(
            draft: next.draft,
            photo: next.photo,
            fellBack: next.fellBack,
          ),
        );
      }
    });

    final reading = state is ScanReading;
    return PopScope(
      canPop: !reading,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && reading) ref.read(receiptScanProvider.notifier).cancel();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text(S.scanReceiptTitle)),
        body: switch (state) {
          ScanReading(:final photo, :final offline) => _Reading(
            photo: photo,
            offline: offline,
            onCancel: () => ref.read(receiptScanProvider.notifier).cancel(),
          ),
          ScanFailed(:final error, :final photo, :final retryAfter) => _Choose(
            error: error,
            retryAfter: retryAfter,
            onPick: (source) => _pick(context, ref, source),
            onManual: () =>
                ref.read(receiptScanProvider.notifier).manual(photo),
          ),
          _ => _Choose(
            onPick: (source) => _pick(context, ref, source),
            onManual: () => ref.read(receiptScanProvider.notifier).manual(),
          ),
        },
      ),
    );
  }
}

class _Choose extends StatelessWidget {
  const _Choose({
    required this.onPick,
    required this.onManual,
    this.error,
    this.retryAfter,
  });

  final ValueChanged<ImageSource> onPick;
  final VoidCallback onManual;
  final Object? error;
  final Duration? retryAfter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final failed = error != null;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(
          failed ? Icons.error_outline : Icons.document_scanner_outlined,
          size: 64,
          color: failed ? colors.danger : theme.colorScheme.primary,
        ),
        const SizedBox(height: 16),
        if (failed) ...[
          Text(
            S.errorMessage(error!),
            key: const ValueKey('scan-error'),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          if (retryAfter != null) ...[
            const SizedBox(height: 4),
            Text(
              S.retryAfterSeconds(retryAfter!.inSeconds),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 24),
        ],
        Card(
          child: ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text(S.scanPrivacyNote),
            subtitle: Text(
              S.scanOfflineNote,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.mutedText,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => onPick(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(failed ? S.scanAgain : S.takePhoto),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => onPick(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text(S.pickFromGallery),
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: onManual,
          icon: const Icon(Icons.edit_note),
          label: const Text(S.enterManually),
        ),
      ],
    );
  }
}

class _Reading extends StatelessWidget {
  const _Reading({
    required this.photo,
    required this.offline,
    required this.onCancel,
  });

  final ReceiptPhoto photo;
  final bool offline;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(colors.radiusMedium),
              child: Image.memory(
                photo.bytes,
                height: 220,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.receipt_long, size: 96),
              ),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              offline ? S.readingOffline : S.readingReceipt,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              S.readingReceiptHint,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.mutedText,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton(onPressed: onCancel, child: const Text(S.cancel)),
          ],
        ),
      ),
    );
  }
}
