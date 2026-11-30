// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../app/router.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/pay_qr.dart';
import '../../../core/strings.dart';
import '../../../shared/widgets/snack.dart';

/// Where a scanned QR code leads: the transfer form with the recipient filled
/// in, or null when it is not a Smart Jars code.
String? locationForScannedCode(String raw) {
  final accountNo = parsePayQr(raw);
  return accountNo == null ? null : Routes.transferTo(accountNo: accountNo);
}

/// Tab "Quét QR". The camera only runs while this tab is visible and not
/// covered by another screen (the shell and the navigator turn [TickerMode]
/// off otherwise), so it is released on other tabs and during a transfer.
class ScanScreen extends StatelessWidget {
  const ScanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final active = TickerMode.valuesOf(context).enabled;
    return Scaffold(
      appBar: AppBar(title: const Text(S.tabScan)),
      body: active ? const _Scanner() : const SizedBox.expand(),
    );
  }
}

class _Scanner extends StatefulWidget {
  const _Scanner();

  @override
  State<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<_Scanner> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _handling = false;
  DateTime? _lastRejectAt;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handle(String? raw) async {
    if (_handling || raw == null || !mounted) return;
    final location = locationForScannedCode(raw);
    if (location == null) {
      // The same foreign code is seen many times per second: warn once in 3 s.
      final now = DateTime.now();
      if (_lastRejectAt == null ||
          now.difference(_lastRejectAt!) > const Duration(seconds: 3)) {
        _lastRejectAt = now;
        showSnack(context, S.scanNotSmartJars);
      }
      return;
    }
    _handling = true;
    await context.push(location);
    _handling = false;
  }

  Future<void> _pickImage() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    try {
      final capture = await _controller.analyzeImage(file.path);
      final raw = capture?.barcodes.firstOrNull?.rawValue;
      if (!mounted) return;
      if (raw == null) {
        showSnack(context, S.scanNoCodeInImage);
      } else {
        _lastRejectAt = null;
        await _handle(raw);
      }
    } catch (_) {
      if (mounted) showSnack(context, S.scanNoCodeInImage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);
    final scheme = theme.colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: (capture) =>
              _handle(capture.barcodes.firstOrNull?.rawValue),
          errorBuilder: (context, error) => _CameraError(
            permissionDenied:
                error.errorCode == MobileScannerErrorCode.permissionDenied,
            onRetry: () => _controller.start(),
          ),
        ),
        Center(
          child: Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              border: Border.all(color: scheme.primary, width: 3),
              borderRadius: BorderRadius.circular(colors.radiusLarge),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 24,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(S.scanHint, textAlign: TextAlign.center),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.image_outlined),
                    label: const Text(S.scanPickImage),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.tonalIcon(
                    onPressed: () => _controller.toggleTorch(),
                    icon: const Icon(Icons.flash_on),
                    label: const Text(S.scanTorch),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.permissionDenied, required this.onRetry});

  final bool permissionDenied;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, size: 48),
              const SizedBox(height: 16),
              Text(
                permissionDenied ? S.cameraDenied : S.cameraUnavailable,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text(S.retry)),
            ],
          ),
        ),
      ),
    );
  }
}
