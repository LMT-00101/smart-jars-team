import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/models/app_notification.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/notifications/providers.dart';
import 'package:smart_jars/features/search/providers.dart';

import '../helpers/mocks.dart';

void main() {
  late MockNotificationRepository notifications;
  late MockTransactionRepository transactions;
  late MockUserRepository users;
  late MockJarRepository jars;
  late FakeLocalNotificationService local;
  late ProviderContainer container;

  NotificationList listOf(List<AppNotification> items) => NotificationList(
    unreadCount: items.where((n) => !n.read).length,
    items: items,
  );

  setUp(() async {
    notifications = MockNotificationRepository();
    transactions = MockTransactionRepository();
    users = MockUserRepository();
    jars = MockJarRepository();
    local = FakeLocalNotificationService();
    when(() => users.getMe()).thenAnswer((_) async => testProfile);
    when(() => jars.listJars()).thenAnswer((_) async => testJars);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        notificationRepositoryProvider.overrideWithValue(notifications),
        transactionRepositoryProvider.overrideWithValue(transactions),
        localNotificationServiceProvider.overrideWithValue(local),
        authRepositoryProvider.overrideWithValue(signedInAuth()),
        userRepositoryProvider.overrideWithValue(users),
        jarRepositoryProvider.overrideWithValue(jars),
      ],
    );
  });

  group('newUnread', () {
    final items = [
      testNotification('a'),
      testNotification('b', read: true),
      testNotification('c'),
    ];

    test('first load announces nothing', () {
      expect(newUnread(null, items), isEmpty);
    });

    test('returns unread items not seen before', () {
      expect(newUnread({'a'}, items).map((n) => n.id), ['c']);
      expect(newUnread({'a', 'b', 'c'}, items), isEmpty);
    });
  });

  group('NotificationsController', () {
    test('markRead updates the count at once and calls the API', () async {
      when(() => notifications.list()).thenAnswer(
        (_) async => listOf([testNotification('a'), testNotification('b')]),
      );
      when(() => notifications.markRead('a'))
          .thenAnswer((_) async => testNotification('a', read: true));

      await container.read(notificationsProvider.future);
      expect(container.read(unreadCountProvider), 2);

      await container.read(notificationsProvider.notifier).markRead('a');
      expect(container.read(unreadCountProvider), 1);
      expect(
        container.read(notificationsProvider).requireValue.items.first.read,
        isTrue,
      );
      verify(() => notifications.markRead('a')).called(1);
    });

    test('readAll', () async {
      when(() => notifications.list())
          .thenAnswer((_) async => listOf([testNotification('a')]));
      when(() => notifications.readAll()).thenAnswer((_) async => 1);

      await container.read(notificationsProvider.future);
      await container.read(notificationsProvider.notifier).readAll();
      expect(container.read(unreadCountProvider), 0);
    });

    test('unread count is 0 on error', () async {
      when(() => notifications.list()).thenThrow(const NetworkException());
      await expectLater(
        container.read(notificationsProvider.future),
        throwsA(isA<NetworkException>()),
      );
      expect(container.read(unreadCountProvider), 0);
    });
  });

  group('NotificationPoller', () {
    NotificationPoller poller() {
      container.listen(notificationPollerProvider, (_, _) {});
      return container.read(notificationPollerProvider);
    }

    test(
      'first poll only records; later new unread ones are shown once',
      () async {
        await container.read(sessionProvider.notifier).restore();
        when(() => notifications.list())
            .thenAnswer((_) async => listOf([testNotification('old')]));
        // Home shows the badge, so the list provider exists.
        container.listen(unreadCountProvider, (_, _) {});
        await container.read(notificationsProvider.future);
        final p = poller();

        await p.pollNow();
        expect(local.shown, isEmpty);
        expect(container.read(unreadCountProvider), 1);

        when(() => notifications.list()).thenAnswer(
          (_) async => listOf([
            testNotification('new', txId: 'tx-9'),
            testNotification('old'),
          ]),
        );
        await p.pollNow();
        expect(local.shown, hasLength(1));
        expect(local.shown.single.title, 'Nhận tiền');
        expect(local.shown.single.payload, 'tx-9');
        expect(container.read(unreadCountProvider), 2);
        // Money may have arrived: the profile (wallet) is reloaded.
        verify(() => users.getMe()).called(2); // restore + after the new one

        await p.pollNow();
        expect(local.shown, hasLength(1));
      },
    );

    test('network errors are ignored', () async {
      when(() => notifications.list()).thenThrow(const NetworkException());
      await poller().pollNow();
      expect(local.shown, isEmpty);
    });

    testWidgets('start polls now and every 15 seconds until stopped', (
      tester,
    ) async {
      when(() => notifications.list()).thenAnswer((_) async => listOf([]));
      final p = poller();

      p.start();
      await tester.pump();
      verify(() => notifications.list()).called(1);

      await tester.pump(const Duration(seconds: 15));
      verify(() => notifications.list()).called(1);

      p.stop();
      expect(p.isRunning, isFalse);
      await tester.pump(const Duration(seconds: 30));
      verifyNever(() => notifications.list());
    });
  });

  group('TransactionSearchController', () {
    TransactionSearchController search() {
      container.listen(transactionSearchProvider, (_, _) {});
      return container.read(transactionSearchProvider.notifier);
    }

    setUp(() {
      when(() => transactions.search(any()))
          .thenAnswer((_) async => [testP2pOut]);
    });

    testWidgets('typing fast sends one request 600 ms after the last key', (
      tester,
    ) async {
      final s = search();
      s.onChanged('ch');
      await tester.pump(const Duration(milliseconds: 300));
      s.onChanged('chu');
      await tester.pump(const Duration(milliseconds: 300));
      s.onChanged('chuyen');
      await tester.pump(const Duration(milliseconds: 599));
      verifyNever(() => transactions.search(any()));

      await tester.pump(const Duration(milliseconds: 1));
      verify(() => transactions.search('chuyen')).called(1);
      final state = container.read(transactionSearchProvider);
      expect(state.query, 'chuyen');
      expect(state.results?.requireValue, [testP2pOut]);
    });

    testWidgets('fewer than 2 characters never calls the API', (tester) async {
      final s = search();
      s.onChanged(' a ');
      await tester.pump(const Duration(seconds: 1));
      await s.submit('a');
      verifyNever(() => transactions.search(any()));
    });

    testWidgets('Enter searches at once and cancels the pending debounce', (
      tester,
    ) async {
      final s = search();
      s.onChanged('du lich');
      await s.submit('du lich');
      verify(() => transactions.search('du lich')).called(1);
      await tester.pump(const Duration(seconds: 1));
      verifyNever(() => transactions.search(any()));
    });

    testWidgets('the same keyword is not searched twice', (tester) async {
      final s = search();
      await s.submit('200.000');
      s.onChanged(' 200.000 ');
      await tester.pump(const Duration(seconds: 1));
      await s.submit('200.000');
      verify(() => transactions.search('200.000')).called(1);
    });

    testWidgets('after an error the same keyword can be retried', (
      tester,
    ) async {
      when(() => transactions.search(any()))
          .thenThrow(const NetworkException());
      final s = search();
      await s.submit('abc');
      expect(
        container.read(transactionSearchProvider).results?.hasError,
        isTrue,
      );
      await s.submit('abc');
      verify(() => transactions.search('abc')).called(2);
    });
  });
}
