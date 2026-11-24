import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../core/exceptions.dart';
import '../models/receipt.dart';
import 'receipt_scanner.dart';
import 'receipt_text_parser.dart';

/// Offline fallback when the server reader is unavailable (503/504, no
/// network): on-device ML Kit text recognition (Latin script, which covers
/// Vietnamese) + [parseReceiptText]. Less accurate than Gemini.
class MlKitReceiptScanner implements ReceiptScanner {
  MlKitReceiptScanner({this.clock = DateTime.now});

  final DateTime Function() clock;

  @override
  Future<ReceiptDraft> scan(ReceiptPhoto photo) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(photo.path),
      );
      if (result.text.trim().isEmpty) {
        throw const AppException('receipt_unreadable');
      }
      return parseReceiptText(result.text, today: clock());
    } on AppException {
      rethrow;
    } catch (e) {
      throw AppException('ocr_offline_failed', message: '$e');
    } finally {
      await recognizer.close();
    }
  }
}
