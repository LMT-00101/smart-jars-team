// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/models/user_profile.dart';

/// The user's photo (base64 from the profile) or the first letter of the
/// name when there is none.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.profile, this.radius = 24});

  final UserProfile profile;
  final double radius;

  static Uint8List? _decode(String? base64) {
    if (base64 == null || base64.isEmpty) return null;
    try {
      return base64Decode(base64);
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _decode(profile.avatarBase64);
    final name = profile.displayName.trim();
    return CircleAvatar(
      key: ValueKey(bytes == null ? 'avatar-initial' : 'avatar-photo'),
      radius: radius,
      backgroundImage: bytes == null ? null : MemoryImage(bytes),
      child: bytes == null
          ? Text(
              name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              style: radius >= 32
                  ? Theme.of(context).textTheme.headlineMedium
                  : Theme.of(context).textTheme.titleMedium,
            )
          : null,
    );
  }
}
