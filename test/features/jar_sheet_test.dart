// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/app/router.dart';
import 'package:smart_jars/app/skins/app_skin.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/jar.dart';
import 'package:smart_jars/data/models/sweep_result.dart';
import 'package:smart_jars/data/models/transfer_endpoint.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/jars/screens/jars_screen.dart';
import 'package:smart_jars/shared/widgets/jar_tile.dart';
import 'package:smart_jars/shared/widgets/primary_button.dart';

import '../helpers/mocks.dart';

class _FakeSession extends SessionController {
  @override
  SessionState build() =>
      SessionState.signedIn(testProfile.copyWith(walletBalance: 1000000));
}

/// jar-1 Thiết yếu 300.000 (spending), jar-2 Du lịch 0 (savings),
/// jar-3 Đầu tư 500.000 (savings).
const _jars = [
  Jar(
    id: 'jar-1',
    name: 'Thiết yếu',
    icon: 'essentials',
    color: '#2E7D32',
    balance: 300000,
    isSavings: false,
    order: 0,
  ),
  Jar(
    id: 'jar-2',
    name: 'Du lịch',
    icon: 'travel',
    color: '#0277BD',
    balance: 0,
    isSavings: true,
    order: 1,
  ),
  Jar(
    id: 'jar-3',
    name: 'Đầu tư',
    icon: 'invest',
    color: '#6A1B9A',
    balance: 500000,
    isSavings: true,
    order: 2,
  ),
];

void main() {
  late MockJarRepository jars;
  late ProviderContainer container;
  var list = _jars;

  setUpAll(() {
    registerFallbackValue(const WalletEndpoint());
  });

  setUp(() async {
    list = _jars;
    jars = MockJarRepository();
    when(() => jars.listJars()).thenAnswer((_) async => list);
    when(
      () => jars.transfer(
        from: any(named: 'from'),
        to: any(named: 'to'),
        amount: any(named: 'amount'),
      ),
    ).thenAnswer((_) async => testTransaction);
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpJars(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        jarRepositoryProvider.overrideWithValue(jars),
        authRepositoryProvider.overrideWithValue(signedOutAuth()),
        userRepositoryProvider.overrideWithValue(MockUserRepository()),
        sessionProvider.overrideWith(() => _FakeSession()),
      ],
    );
    final router = GoRouter(
      initialLocation: Routes.jars,
      routes: [
        GoRoute(path: Routes.jars, builder: (_, _) => const JarsScreen()),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppSkin.classic.theme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openJar(WidgetTester tester, int index) async {
    await tester.tap(find.byType(JarTile).at(index));
    await tester.pumpAndSettle();
  }

  String amountText(WidgetTester tester) => tester
      .widget<TextFormField>(find.byType(TextFormField).first)
      .controller!
      .text;

  group('jar sheet — Chuyển tiền tab', () {
    testWidgets('opens on the transfer tab with icon, name and balance', (
      tester,
    ) async {
      await pumpJars(tester);
      await openJar(tester, 0);

      expect(
        tester.widget<Text>(find.byKey(const ValueKey('jar-sheet-name'))).data,
        'Thiết yếu',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('jar-sheet-balance')))
            .data,
        '300.000 đ',
      );
      expect(find.byKey(const ValueKey('move-direction')), findsOneWidget);
      expect(find.text(S.moveIn), findsOneWidget);
      expect(find.text(S.moveOut), findsOneWidget);
      // The edit form is not shown yet.
      expect(find.text(S.jarName), findsNothing);
    });

    testWidgets('"Nạp vào hũ" from the wallet calls the transfer API', (
      tester,
    ) async {
      await pumpJars(tester);
      await openJar(tester, 0);
      await tester.enterText(find.byType(TextFormField).first, '50000');
      await tester.tap(find.text(S.moveButton));
      await tester.pumpAndSettle();

      verify(
        () => jars.transfer(
          from: const WalletEndpoint(),
          to: const JarEndpoint('jar-1'),
          amount: 50000,
        ),
      ).called(1);
      expect(find.text(S.movedDone('50.000 đ')), findsOneWidget);
      expect(find.byKey(const ValueKey('move-direction')), findsNothing);
    });

    testWidgets('"Rút ra" goes from the jar to the wallet', (tester) async {
      await pumpJars(tester);
      await openJar(tester, 0);
      await tester.tap(find.text(S.moveOut));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '120000');
      await tester.tap(find.text(S.moveButton));
      await tester.pumpAndSettle();

      verify(
        () => jars.transfer(
          from: const JarEndpoint('jar-1'),
          to: const WalletEndpoint(),
          amount: 120000,
        ),
      ).called(1);
    });

    testWidgets('"Tất cả" fills the jar balance when taking money out', (
      tester,
    ) async {
      await pumpJars(tester);
      await openJar(tester, 0);
      await tester.tap(find.text(S.moveOut));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('move-all')));
      await tester.pumpAndSettle();
      expect(amountText(tester), '300.000');

      await tester.tap(find.text(S.moveButton));
      await tester.pumpAndSettle();
      verify(
        () => jars.transfer(
          from: const JarEndpoint('jar-1'),
          to: const WalletEndpoint(),
          amount: 300000,
        ),
      ).called(1);
    });

    testWidgets('"Tất cả" fills the source balance when putting money in', (
      tester,
    ) async {
      await pumpJars(tester);
      await openJar(tester, 0);
      // Source = wallet (1.000.000 đ).
      await tester.tap(find.byKey(const ValueKey('move-all')));
      await tester.pumpAndSettle();
      expect(amountText(tester), '1.000.000');
    });

    testWidgets('"Tất cả" is disabled when the giver has nothing', (
      tester,
    ) async {
      await pumpJars(tester);
      await openJar(tester, 1); // Du lịch, 0 đ
      await tester.tap(find.text(S.moveOut));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(find.byKey(const ValueKey('move-all')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('more than the balance is refused without calling the API', (
      tester,
    ) async {
      await pumpJars(tester);
      await openJar(tester, 0);
      await tester.tap(find.text(S.moveOut));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '400000');
      await tester.tap(find.text(S.moveButton));
      await tester.pumpAndSettle();

      expect(find.text(S.amountOverBalance), findsOneWidget);
      verifyNever(
        () => jars.transfer(
          from: any(named: 'from'),
          to: any(named: 'to'),
          amount: any(named: 'amount'),
        ),
      );
    });

    testWidgets('a server error is shown in Vietnamese and the sheet stays', (
      tester,
    ) async {
      when(
        () => jars.transfer(
          from: any(named: 'from'),
          to: any(named: 'to'),
          amount: any(named: 'amount'),
        ),
      ).thenThrow(const ApiException('insufficient_balance', statusCode: 400));
      await pumpJars(tester);
      await openJar(tester, 0);
      await tester.enterText(find.byType(TextFormField).first, '50000');
      await tester.tap(find.text(S.moveButton));
      await tester.pumpAndSettle();

      expect(find.text('Số dư không đủ.'), findsOneWidget);
      expect(find.byKey(const ValueKey('move-direction')), findsOneWidget);
    });
  });

  group('jar sheet — Sửa hũ tab', () {
    Future<void> openEdit(WidgetTester tester, int index) async {
      await openJar(tester, index);
      await tester.tap(find.byKey(const ValueKey('tab-edit')));
      await tester.pumpAndSettle();
    }

    testWidgets('saves only the changed fields', (tester) async {
      when(
        () => jars.updateJar(
          any(),
          name: any(named: 'name'),
          icon: any(named: 'icon'),
          color: any(named: 'color'),
          isSavings: any(named: 'isSavings'),
        ),
      ).thenAnswer((_) async => _jars.first);
      await pumpJars(tester);
      await openEdit(tester, 0);

      expect(find.text(S.jarName), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Ăn uống');
      await tester.tap(find.text(S.save));
      await tester.pumpAndSettle();

      verify(
        () => jars.updateJar(
          'jar-1',
          name: 'Ăn uống',
          icon: null,
          color: null,
          isSavings: null,
        ),
      ).called(1);
      expect(find.text(S.jarSaved), findsOneWidget);
    });

    testWidgets('deleting an empty jar asks for confirmation first', (
      tester,
    ) async {
      when(() => jars.deleteJar(any())).thenAnswer((_) async {});
      await pumpJars(tester);
      await openEdit(tester, 1);

      await tester.tap(find.text(S.deleteJar));
      await tester.pumpAndSettle();
      verifyNever(() => jars.deleteJar(any()));
      await tester.tap(find.text(S.delete));
      await tester.pumpAndSettle();

      verify(() => jars.deleteJar('jar-2')).called(1);
      expect(find.text(S.jarDeleted), findsOneWidget);
    });

    testWidgets('a jar that still has money cannot be deleted: clear error', (
      tester,
    ) async {
      when(() => jars.deleteJar(any()))
          .thenThrow(const ApiException('jar_not_empty', statusCode: 409));
      await pumpJars(tester);
      await openEdit(tester, 0);

      await tester.tap(find.text(S.deleteJar));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.delete));
      await tester.pumpAndSettle();

      expect(
        find.text('Hũ vẫn còn tiền. Hãy chuyển hết tiền ra trước khi xóa.'),
        findsOneWidget,
      );
    });
  });

  group('sweep sheet', () {
    Future<void> openSweep(WidgetTester tester) async {
      await tester.tap(find.byKey(const ValueKey('jars-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('menu-sweep')));
      await tester.pumpAndSettle();
    }

    bool? checked(WidgetTester tester, String id) => tester
        .widget<CheckboxListTile>(find.byKey(ValueKey('sweep-$id')))
        .value;

    testWidgets('jars with money are ticked, the empty one is dimmed', (
      tester,
    ) async {
      await pumpJars(tester);
      await openSweep(tester);

      expect(checked(tester, 'jar-1'), isTrue);
      expect(checked(tester, 'jar-2'), isFalse);
      expect(checked(tester, 'jar-3'), isTrue); // savings jars too
      expect(
        tester
            .widget<CheckboxListTile>(find.byKey(const ValueKey('sweep-jar-2')))
            .onChanged,
        isNull,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('sweep-total'))).data,
        S.sweepToWallet('800.000 đ'),
      );
      expect(find.text(S.sweepButton(2)), findsOneWidget);
    });

    testWidgets('unticking changes the total; none ticked locks the button', (
      tester,
    ) async {
      await pumpJars(tester);
      await openSweep(tester);

      await tester.tap(find.byKey(const ValueKey('sweep-jar-3')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('sweep-total'))).data,
        S.sweepToWallet('300.000 đ'),
      );
      await tester.tap(find.byKey(const ValueKey('sweep-jar-1')));
      await tester.pumpAndSettle();
      expect(find.text(S.sweepButton(0)), findsOneWidget);
      expect(
        tester
            .widget<PrimaryButton>(find.byKey(const ValueKey('sweep-submit')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('confirming calls the API with the ticked jars', (
      tester,
    ) async {
      when(() => jars.sweep(any())).thenAnswer(
        (_) async => const SweepResult(
          total: 300000,
          items: [
            SweepItem(jarId: 'jar-1', jarName: 'Thiết yếu', amount: 300000),
          ],
        ),
      );
      await pumpJars(tester);
      await openSweep(tester);
      await tester.tap(find.byKey(const ValueKey('sweep-jar-3')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('sweep-submit')));
      await tester.pumpAndSettle();
      verifyNever(() => jars.sweep(any()));
      await tester.tap(find.text(S.sweepTitle).last);
      await tester.pumpAndSettle();

      verify(() => jars.sweep(['jar-1'])).called(1);
      expect(find.text(S.sweepDone('300.000 đ', 1)), findsOneWidget);
    });

    testWidgets('every jar empty: nothing ticked, the button is locked', (
      tester,
    ) async {
      list = [for (final j in _jars) j.copyWith(balance: 0)];
      await pumpJars(tester);
      await openSweep(tester);
      expect(find.text(S.sweepButton(0)), findsOneWidget);
      expect(checked(tester, 'jar-1'), isFalse);
      expect(
        tester
            .widget<PrimaryButton>(find.byKey(const ValueKey('sweep-submit')))
            .onPressed,
        isNull,
      );
    });

    testWidgets('a server error is shown and the sheet stays open', (
      tester,
    ) async {
      when(() => jars.sweep(any()))
          .thenThrow(const ApiException('nothing_to_sweep', statusCode: 400));
      await pumpJars(tester);
      await openSweep(tester);
      await tester.tap(find.byKey(const ValueKey('sweep-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(S.sweepTitle).last);
      await tester.pumpAndSettle();

      expect(
        find.text('Các hũ đã chọn không còn tiền để gom.'),
        findsOneWidget,
      );
    });
  });
}
