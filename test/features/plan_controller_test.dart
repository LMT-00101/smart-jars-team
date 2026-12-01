import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/plan/providers.dart';

import '../helpers/mocks.dart';

void main() {
  late MockPlanRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = MockPlanRepository();
    when(() => repo.progress()).thenAnswer((_) async => testProgress);
    when(() => repo.getPlan()).thenAnswer((_) async => testPlan);
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [planRepositoryProvider.overrideWithValue(repo)],
    );
  });

  test('loads the progress and refresh reloads', () async {
    expect(await container.read(planProgressProvider.future), testProgress);
    await container.read(planProgressProvider.notifier).refresh();
    verify(() => repo.progress()).called(2);
  });

  test('a load failure becomes an error state', () async {
    when(() => repo.progress()).thenThrow(const NetworkException());
    await expectLater(
      container.read(planProgressProvider.future),
      throwsA(isA<NetworkException>()),
    );
  });

  test('refresh keeps going after an error (state becomes error)', () async {
    await container.read(planProgressProvider.future);
    when(() => repo.progress()).thenThrow(const NetworkException());
    await container.read(planProgressProvider.notifier).refresh();
    expect(container.read(planProgressProvider).hasError, isTrue);
  });

  test('planProvider loads the plan for editing', () async {
    expect(await container.read(planProvider.future), testPlan);
  });
}
