import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../models/receipt.dart';
import '../repositories/receipt_repository.dart';

/// A receipt photo: its file (ML Kit reads files) and its JPEG bytes (sent
/// to the server and compressed for storage).
class ReceiptPhoto {
  const ReceiptPhoto({required this.path, required this.bytes});

  final String path;
  final Uint8List bytes;
}

/// Reads a receipt photo into a draft the user reviews.
abstract class ReceiptScanner {
  Future<ReceiptDraft> scan(ReceiptPhoto photo);
}

/// Gemini through the backend (`POST /receipts/scan`).
class RemoteReceiptScanner implements ReceiptScanner {
  RemoteReceiptScanner(this._repository);

  final ReceiptRepository _repository;

  @override
  Future<ReceiptDraft> scan(ReceiptPhoto photo) =>
      _repository.scan(photo.bytes);
}

/// Takes a photo with the camera or picks one from the gallery, already
/// shrunk by the platform to ≤ 1280 px JPEG quality 80 (enough to read a
/// receipt, small enough to upload).
abstract class PhotoPicker {
  Future<ReceiptPhoto?> pick(ImageSource source);
}

class ImagePickerPhotoPicker implements PhotoPicker {
  ImagePickerPhotoPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  static const maxSide = 1280.0;
  static const quality = 80;

  @override
  Future<ReceiptPhoto?> pick(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: maxSide,
      maxHeight: maxSide,
      imageQuality: quality,
    );
    if (file == null) return null;
    return ReceiptPhoto(path: file.path, bytes: await file.readAsBytes());
  }
}
