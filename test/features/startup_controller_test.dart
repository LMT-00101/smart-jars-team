import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/startup/providers.dart';

import '../helpers/mocks.dart';

void main() {
  late MockApiClient api;
  late ProviderContainer container;

  setUp(() {
    api = MockApiClient();
    container = ProviderContainer.test(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authRepositoryProvider.overrideWithValue(signedOutAuth()),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
        wakeThresholdProvider.overrideWithValue(
          const Duration(milliseconds: 20),
        ),
      ],
    );
  });

  test('fast server: no waking message, session restored', () async {
    when(() => api.checkHealth()).thenAnswer((_) async {});
    final seen = <bool>[];
    container.listen(startupProvider, (_, s) => seen.add(s.waking));

    await container.read(startupProvider.notifier).start();

    expect(container.read(startupProvider).phase, StartupPhase.done);
    expect(seen, isNot(contains(true)));
    expect(container.read(sessionProvider).status, SessionStatus.signedOut);
  });

  test('slow server shows "waking" until /health answers', () async {
    when(() => api.checkHealth())
        .thenAnswer((_) => Future.delayed(const Duration(milliseconds: 120)));
    final seen = <bool>[];
    container.listen(startupProvider, (_, s) => seen.add(s.waking));

    await container.read(startupProvider.notifier).start();

    expect(seen, contains(true));
    expect(container.read(startupProvider).phase, StartupPhase.done);
    expect(container.read(startupProvider).waking, isFalse);
  });

  test('failure is reported and retry works', () async {
    when(() => api.checkHealth()).thenThrow(const RequestTimeoutException());

    await container.read(startupProvider.notifier).start();

    final failed = container.read(startupProvider);
    expect(failed.phase, StartupPhase.failed);
    expect(failed.error, isA<RequestTimeoutException>());
    expect(container.read(sessionProvider).status, SessionStatus.unknown);

    when(() => api.checkHealth()).thenAnswer((_) async {});
    await container.read(startupProvider.notifier).start();
    expect(container.read(startupProvider).phase, StartupPhase.done);
  });
}
