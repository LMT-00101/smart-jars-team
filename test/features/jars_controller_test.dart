import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/jars/providers.dart';

import '../helpers/mocks.dart';

void main() {
  late MockJarRepository jars;
  late ProviderContainer container;

  Future<ProviderContainer> makeContainer({
    Map<String, Object> prefs = const {},
    List overrides = const [],
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final instance = await SharedPreferences.getInstance();
    return ProviderContainer.test(
      // No automatic retry, so a failed load settles as AsyncError.
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(instance),
        jarRepositoryProvider.overrideWithValue(jars),
        ...overrides.cast(),
      ],
    );
  }

  setUp(() async {
    jars = MockJarRepository();
    when(() => jars.listJars()).thenAnswer((_) async => testJars);
    container = await makeContainer();
  });

  group('jarsProvider', () {
    test('loads the jars', () async {
      expect(await container.read(jarsProvider.future), testJars);
      verify(() => jars.listJars()).called(1);
    });

    test('create calls the repository then reloads', () async {
      await container.read(jarsProvider.future);
      when(
        () => jars.createJar(
          name: any(named: 'name'),
          icon: any(named: 'icon'),
          color: any(named: 'color'),
          isSavings: any(named: 'isSavings'),
        ),
      ).thenAnswer((_) async => testJars.first);

      await container
          .read(jarsProvider.notifier)
          .create(
            name: 'Quà',
            icon: 'gift',
            color: '#FF8800',
            isSavings: false,
          );

      verify(
        () => jars.createJar(
          name: 'Quà',
          icon: 'gift',
          color: '#FF8800',
          isSavings: false,
        ),
      ).called(1);
      verify(() => jars.listJars()).called(2);
    });

    test('edit forwards only changed fields', () async {
      await container.read(jarsProvider.future);
      when(
        () => jars.updateJar(
          any(),
          name: any(named: 'name'),
          icon: any(named: 'icon'),
          color: any(named: 'color'),
          isSavings: any(named: 'isSavings'),
        ),
      ).thenAnswer((_) async => testJars.first);

      await container.read(jarsProvider.notifier).edit('jar-1', name: 'Mới');
      verify(() => jars.updateJar('jar-1', name: 'Mới')).called(1);
    });

    test('remove errors propagate and keep the list', () async {
      await container.read(jarsProvider.future);
      when(() => jars.deleteJar('jar-1'))
          .thenThrow(const ApiException('jar_not_empty', statusCode: 409));

      await expectLater(
        container.read(jarsProvider.notifier).remove('jar-1'),
        throwsA(isA<ApiException>()),
      );
      expect(container.read(jarsProvider).value, testJars);
    });

    test('a failed load becomes AsyncError; refresh recovers', () async {
      when(() => jars.listJars()).thenThrow(const NetworkException());
      final failing = await makeContainer();
      await expectLater(
        failing.read(jarsProvider.future),
        throwsA(isA<NetworkException>()),
      );
      expect(failing.read(jarsProvider).hasError, isTrue);

      when(() => jars.listJars()).thenAnswer((_) async => testJars);
      await failing.read(jarsProvider.notifier).refresh();
      expect(failing.read(jarsProvider).value, testJars);
    });
  });

  group('balanceHiddenProvider', () {
    test('defaults to visible and persists toggles', () async {
      expect(container.read(balanceHiddenProvider), isFalse);
      await container.read(balanceHiddenProvider.notifier).toggle();
      expect(container.read(balanceHiddenProvider), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('home.balanceHidden'), isTrue);
    });

    test('reads the saved value', () async {
      final c = await makeContainer(prefs: {'home.balanceHidden': true});
      expect(c.read(balanceHiddenProvider), isTrue);
    });
  });

  group('SessionController.refreshProfile', () {
    test('updates the wallet balance when signed in', () async {
      final auth = signedOutAuth();
      final users = MockUserRepository();
      when(() => auth.currentUser).thenReturn(null);
      final c = await makeContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          userRepositoryProvider.overrideWithValue(users),
        ],
      );
      when(
        () => auth.signIn(
          email: any(named: 'email'),
          password: any(named: 'password'),
        ),
      ).thenAnswer((_) async {});
      when(() => users.getMe()).thenAnswer((_) async => testProfile);
      await c
          .read(sessionProvider.notifier)
          .signIn(phone: '0912345678', password: 'secret123');

      when(() => users.getMe())
          .thenAnswer((_) async => testProfile.copyWith(walletBalance: 777));
      await c.read(sessionProvider.notifier).refreshProfile();
      expect(c.read(sessionProvider).profile?.walletBalance, 777);
    });

    test('does nothing when signed out', () async {
      final users = MockUserRepository();
      final c = await makeContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(signedOutAuth()),
          userRepositoryProvider.overrideWithValue(users),
        ],
      );
      await c.read(sessionProvider.notifier).refreshProfile();
      verifyNever(() => users.getMe());
    });
  });
}
