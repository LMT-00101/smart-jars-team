// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/pay_qr.dart';
import '../../../core/strings.dart';
import '../../../data/models/money_transaction.dart';
import '../../../shared/widgets/snack.dart';
import '../../../shared/widgets/transaction_tile.dart';
import '../../auth/providers.dart';
import '../../history/providers.dart';

/// Money received this month (`p2pIn` of the current history).
final receivedProvider = Provider<AsyncValue<List<MoneyTransaction>>>(
  (ref) => ref
      .watch(historyProvider)
      .whenData((h) => h.items.where((t) => t.type == 'p2pIn').toList()),
);

/// Saves / shares the QR image. Replaceable in tests (no gallery there).
abstract class QrExporter {
  /// Saves [png] to the photo gallery; false when permission is denied.
  Future<bool> saveToGallery(Uint8List png);

  Future<void> share(Uint8List png, String text);
}

class DeviceQrExporter implements QrExporter {
  const DeviceQrExporter();

  @override
  Future<bool> saveToGallery(Uint8List png) async {
    if (!await Gal.hasPermission(toAlbum: true) &&
        !await Gal.requestPermission(toAlbum: true)) {
      return false;
    }
    await Gal.putImageBytes(png, album: 'Smart Jars', name: 'smartjars_qr');
    return true;
  }

  @override
  Future<void> share(Uint8List png, String text) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        files: [XFile.fromData(png, mimeType: 'image/png')],
        fileNameOverrides: const ['smartjars_qr.png'],
      ),
    );
  }
}

final qrExporterProvider = Provider<QrExporter>(
  (ref) => const DeviceQrExporter(),
);

/// Renders the QR of [data] to PNG bytes (dark modules on a light square).
Future<Uint8List> qrPng(String data, {required JarsColors colors}) async {
  final painter = QrPainter(
    data: data,
    version: QrVersions.auto,
    gapless: true,
    eyeStyle: QrEyeStyle(
      eyeShape: QrEyeShape.square,
      color: colors.qrForeground,
    ),
    dataModuleStyle: QrDataModuleStyle(
      dataModuleShape: QrDataModuleShape.square,
      color: colors.qrForeground,
    ),
  );
  // Draw on a light background with a quiet zone so scanners read it.
  const size = 720.0;
  const margin = 48.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, size, size),
    Paint()..color = colors.qrBackground,
  );
  canvas.translate(margin, margin);
  painter.paint(canvas, const Size.square(size - 2 * margin));
  final image = await recorder.endRecording().toImage(
    size.toInt(),
    size.toInt(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

/// "Nhận tiền": personal QR (`smartjars://pay?acc=<STK>`), name and account
/// number, download / share, and the money received this month.
class ReceiveScreen extends ConsumerStatefulWidget {
  const ReceiveScreen({super.key});

  @override
  ConsumerState<ReceiveScreen> createState() => _ReceiveScreenState();
}

class _ReceiveScreenState extends ConsumerState<ReceiveScreen> {
  bool _busy = false;

  Future<void> _export(Future<void> Function(Uint8List png) action) async {
    setState(() => _busy = true);
    try {
      final accountNo = ref.read(sessionProvider).profile?.accountNo ?? '';
      final png = await qrPng(
        payQrData(accountNo),
        colors: JarsColors.of(context),
      );
      await action(png);
    } catch (e) {
      if (mounted) showSnack(context, S.qrSaveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download() => _export((png) async {
    final saved = await ref.read(qrExporterProvider).saveToGallery(png);
    if (mounted) showSnack(context, saved ? S.qrSaved : S.qrSaveDenied);
  });

  Future<void> _share() => _export((png) async {
    final profile = ref.read(sessionProvider).profile;
    final accountNo = profile?.accountNo ?? '';
    await ref
        .read(qrExporterProvider)
        .share(
          png,
          S.shareQrText(
            profile?.displayName ?? '',
            accountNo,
            payQrData(accountNo),
          ),
        );
  });

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionProvider).profile;
    final received = ref.watch(receivedProvider);
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final accountNo = profile?.accountNo ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text(S.receiveTitle)),
      body: RefreshIndicator(
        onRefresh: () => ref.read(historyProvider.notifier).refresh(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      profile?.displayName ?? '',
                      style: theme.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            '${S.accountNo}: $accountNo',
                            style: theme.textTheme.bodyLarge,
                          ),
                        ),
                        IconButton(
                          tooltip: S.copyAccountNo,
                          icon: const Icon(Icons.copy, size: 18),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: accountNo),
                            );
                            if (context.mounted) showSnack(context, S.copied);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (accountNo.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(
                          colors.radiusMedium,
                        ),
                        child: QrImageView(
                          key: const ValueKey('receive-qr'),
                          data: payQrData(accountNo),
                          size: 220,
                          backgroundColor: colors.qrBackground,
                          eyeStyle: QrEyeStyle(
                            eyeShape: QrEyeShape.square,
                            color: colors.qrForeground,
                          ),
                          dataModuleStyle: QrDataModuleStyle(
                            dataModuleShape: QrDataModuleShape.square,
                            color: colors.qrForeground,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      S.receiveHint,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.mutedText,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _busy || accountNo.isEmpty
                                ? null
                                : _download,
                            icon: const Icon(Icons.download),
                            label: const Text(S.download),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy || accountNo.isEmpty
                                ? null
                                : _share,
                            icon: const Icon(Icons.share),
                            label: const Text(S.share),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(S.receiveHistory, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            ...received.when(
              data: (items) => items.isEmpty
                  ? [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          S.receiveHistoryEmpty,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.mutedText,
                          ),
                        ),
                      ),
                    ]
                  : [
                      for (final tx in items)
                        TransactionTile(
                          transaction: tx,
                          onTap: () => context.push(
                            Routes.transactionDetail(tx.id),
                            extra: tx,
                          ),
                        ),
                    ],
              error: (e, _) => [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(S.errorMessage(e), textAlign: TextAlign.center),
                ),
              ],
              loading: () => const [
                Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
