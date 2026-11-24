import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/app/skins/app_skin.dart';
import 'package:smart_jars/app/skins/appearance_controller.dart';
import 'package:smart_jars/app/skins/jars_colors.dart';
import 'package:smart_jars/data/providers.dart';

Future<ProviderContainer> containerWith(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  return ProviderContainer.test(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
}

void main() {
  test('defaults to Classic and text size 1.0', () async {
    final c = await containerWith({});
    final s = c.read(appearanceProvider);
    expect(s.skin, AppSkin.classic);
    expect(s.textScale, 1.0);
  });

  test('reads saved values; ignores unknown ones', () async {
    var c = await containerWith({
      'appearance.skin': 'midnight',
      'appearance.textScale': 1.15,
    });
    expect(c.read(appearanceProvider).skin, AppSkin.midnight);
    expect(c.read(appearanceProvider).textScale, 1.15);

    c = await containerWith({
      'appearance.skin': 'neon',
      'appearance.textScale': 3.0,
    });
    expect(c.read(appearanceProvider).skin, AppSkin.classic);
    expect(c.read(appearanceProvider).textScale, 1.0);
  });

  test('changes are saved to shared_preferences', () async {
    final c = await containerWith({});
    await c.read(appearanceProvider.notifier).setSkin(AppSkin.midnight);
    await c.read(appearanceProvider.notifier).setTextScale(0.9);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('appearance.skin'), 'midnight');
    expect(prefs.getDouble('appearance.textScale'), 0.9);
    expect(c.read(appearanceProvider).textScale, 0.9);
  });

  test('each skin provides JarsColors with the right brightness', () {
    expect(AppSkin.classic.theme.brightness.name, 'light');
    expect(AppSkin.midnight.theme.brightness.name, 'dark');
    for (final skin in AppSkin.values) {
      expect(skin.theme.extension<JarsColors>(), isNotNull);
    }
  });
}
