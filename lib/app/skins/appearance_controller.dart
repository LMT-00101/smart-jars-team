import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import 'app_skin.dart';

/// Allowed text size multipliers: Nhỏ / Vừa / Lớn.
const List<double> textScaleOptions = [0.9, 1.0, 1.15];

class AppearanceSettings {
  const AppearanceSettings({required this.skin, required this.textScale});

  final AppSkin skin;
  final double textScale;

  AppearanceSettings copyWith({AppSkin? skin, double? textScale}) =>
      AppearanceSettings(
        skin: skin ?? this.skin,
        textScale: textScale ?? this.textScale,
      );
}

/// Skin + text size, persisted in shared_preferences.
class AppearanceController extends Notifier<AppearanceSettings> {
  @override
  AppearanceSettings build() {
    final prefs = ref.watch(prefsServiceProvider);
    final scale = prefs.textScale;
    return AppearanceSettings(
      skin: AppSkin.fromName(prefs.skin),
      textScale: textScaleOptions.contains(scale) ? scale! : 1.0,
    );
  }

  Future<void> setSkin(AppSkin skin) async {
    state = state.copyWith(skin: skin);
    await ref.read(prefsServiceProvider).setSkin(skin.name);
  }

  Future<void> setTextScale(double scale) async {
    if (!textScaleOptions.contains(scale)) return;
    state = state.copyWith(textScale: scale);
    await ref.read(prefsServiceProvider).setTextScale(scale);
  }
}

final appearanceProvider =
    NotifierProvider<AppearanceController, AppearanceSettings>(
      AppearanceController.new,
    );
