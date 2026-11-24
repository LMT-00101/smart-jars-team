import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Longest side of the image stored with a receipt.
const storedImageMaxSide = 600;

/// The backend refuses stored receipt images above this size.
const storedImageMaxBytes = 300 * 1024;

/// JPEG for storage: longest side ≤ [storedImageMaxSide], quality 60 (45, 30
/// when still too big). Null when it cannot be decoded or stays above
/// [storedImageMaxBytes] (the receipt is then saved without image).
Uint8List? compressForStorage(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final oriented = img.bakeOrientation(decoded);
  final longest = oriented.width > oriented.height
      ? oriented.width
      : oriented.height;
  final resized = longest <= storedImageMaxSide
      ? oriented
      : oriented.width >= oriented.height
      ? img.copyResize(oriented, width: storedImageMaxSide)
      : img.copyResize(oriented, height: storedImageMaxSide);
  for (final quality in const [60, 45, 30]) {
    final jpeg = img.encodeJpg(resized, quality: quality);
    if (jpeg.length <= storedImageMaxBytes) return jpeg;
  }
  return null;
}

/// Side of the square avatar.
const avatarSide = 256;

/// Square avatar: center crop, [avatarSide] px, JPEG quality 70 (a few tens
/// of KB, far below the server limit). Null when it cannot be decoded.
Uint8List? compressAvatar(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final oriented = img.bakeOrientation(decoded);
  final side = oriented.width < oriented.height
      ? oriented.width
      : oriented.height;
  final square = img.copyCrop(
    oriented,
    x: (oriented.width - side) ~/ 2,
    y: (oriented.height - side) ~/ 2,
    width: side,
    height: side,
  );
  final resized = side <= avatarSide
      ? square
      : img.copyResize(square, width: avatarSide, height: avatarSide);
  return img.encodeJpg(resized, quality: 70);
}

Future<Uint8List?> compressAvatarInBackground(Uint8List bytes) =>
    compute(compressAvatar, bytes);

/// Compresses for storage off the UI thread (decoding a photo in Dart takes a
/// few hundred milliseconds). Replaceable in tests.
typedef ImageCompressor = Future<Uint8List?> Function(Uint8List bytes);

Future<Uint8List?> compressForStorageInBackground(Uint8List bytes) =>
    compute(compressForStorage, bytes);
