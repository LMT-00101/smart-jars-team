// material.dart is deprecated in Flutter 3.50 (material_ui); kept by project decision.
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/router.dart';
import '../../../app/skins/app_skin.dart';
import '../../../app/skins/appearance_controller.dart';
import '../../../app/skins/jars_colors.dart';
import '../../../core/strings.dart';
import '../../../data/providers.dart';
import '../../../shared/widgets/snack.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../auth/providers.dart';

/// "Cài đặt cá nhân", in the order of the SPEC: profile (avatar, name, account
/// number, QR), account settings, payments & linked banks, personal data,
/// utilities (offers, receipts), notification settings, language, appearance
/// (skin + text size), about, sign out. Cut items say "Sắp ra mắt".
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  static final textSizeLabels = <double, String>{
    0.9: S.textSizeSmall,
    1.0: S.textSizeMedium,
    1.15: S.textSizeLarge,
  };

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _savingAvatar = false;

  Future<void> _changeAvatar() async {
    final hasAvatar = ref.read(sessionProvider).profile?.avatarBase64 != null;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text(S.takePhoto),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text(S.pickFromGallery),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            if (hasAvatar)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text(S.removeAvatar),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    final session = ref.read(sessionProvider.notifier);
    try {
      if (choice == 'remove') {
        setState(() => _savingAvatar = true);
        await session.updateProfile(clearAvatar: true);
        if (mounted) showSnack(context, S.avatarRemoved);
        return;
      }
      final photo = await ref
          .read(photoPickerProvider)
          .pick(choice == 'camera' ? ImageSource.camera : ImageSource.gallery);
      if (photo == null || !mounted) return;
      setState(() => _savingAvatar = true);
      final jpeg = await ref.read(avatarCompressorProvider)(photo.bytes);
      if (jpeg == null) {
        if (mounted) showSnack(context, S.avatarInvalid);
        return;
      }
      await session.updateProfile(avatarBase64: base64Encode(jpeg));
      if (mounted) showSnack(context, S.avatarUpdated);
    } catch (e) {
      if (mounted) showSnack(context, S.errorMessage(e));
    } finally {
      if (mounted) setState(() => _savingAvatar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(sessionProvider).profile;
    final appearance = ref.watch(appearanceProvider);
    final controller = ref.read(appearanceProvider.notifier);
    final theme = Theme.of(context);
    final colors = JarsColors.of(context);

    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
    Widget tile(
      IconData icon,
      String title, {
      VoidCallback? onTap,
      String? subtitle,
      Key? key,
    }) => ListTile(
      key: key,
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap ?? () => showComingSoon(context),
    );

    return Scaffold(
      appBar: AppBar(title: const Text(S.tabSettings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (profile != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Tooltip(
                      message: S.changeAvatar,
                      child: InkWell(
                        key: const ValueKey('settings-avatar'),
                        customBorder: const CircleBorder(),
                        onTap: _savingAvatar ? null : _changeAvatar,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            UserAvatar(profile: profile, radius: 32),
                            if (_savingAvatar)
                              const SizedBox.square(
                                dimension: 64,
                                child: CircularProgressIndicator(),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.displayName,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${S.accountNo}: ${profile.accountNo}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: S.showQr,
                      onPressed: () => context.push(Routes.receive),
                      icon: const Icon(Icons.qr_code_2),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                tile(
                  Icons.manage_accounts_outlined,
                  S.accountSettings,
                  onTap: () => context.push(Routes.accountSettings),
                ),
                tile(
                  Icons.credit_card,
                  S.linkedBanksTitle,
                  onTap: () => context.push(Routes.linkedBanks),
                ),
                tile(Icons.folder_shared_outlined, S.personalData),
              ],
            ),
          ),
          section(S.utilities),
          Card(
            child: Column(
              children: [
                tile(Icons.card_giftcard_outlined, S.offersMembership),
                tile(
                  Icons.receipt_long_outlined,
                  S.receiptsTitle,
                  onTap: () => context.push(Routes.receipts),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                tile(
                  Icons.notifications_outlined,
                  S.notificationSettings,
                  onTap: () => context.push(Routes.notificationSettings),
                ),
                tile(Icons.language, S.language, subtitle: S.languageValue),
              ],
            ),
          ),
          section(S.settingsAppearance),
          Text(S.settingsSkin, style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          SegmentedButton<AppSkin>(
            segments: [
              for (final skin in AppSkin.values)
                ButtonSegment(value: skin, label: Text(skin.label)),
            ],
            showSelectedIcon: false,
            selected: {appearance.skin},
            onSelectionChanged: (s) => controller.setSkin(s.first),
          ),
          const SizedBox(height: 16),
          Text(S.settingsTextSize, style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          SegmentedButton<double>(
            segments: [
              for (final scale in textScaleOptions)
                ButtonSegment(
                  value: scale,
                  label: Text(SettingsScreen.textSizeLabels[scale] ?? '$scale'),
                ),
            ],
            showSelectedIcon: false,
            selected: {appearance.textScale},
            onSelectionChanged: (s) => controller.setTextScale(s.first),
          ),
          const SizedBox(height: 16),
          Card(
            child: tile(
              Icons.info_outline,
              S.aboutApp,
              onTap: () => context.push(Routes.about),
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
            icon: const Icon(Icons.logout),
            label: const Text(S.signOut),
          ),
        ],
      ),
    );
  }
}
