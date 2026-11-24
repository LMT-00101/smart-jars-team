// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_jars/app/router.dart';
import 'package:smart_jars/app/skins/app_skin.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';
import 'package:smart_jars/data/models/jar.dart';
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/receipt.dart';
import 'package:smart_jars/data/providers.dart';
import 'package:smart_jars/features/auth/providers.dart';
import 'package:smart_jars/features/history/screens/transaction_detail_screen.dart';
import 'package:smart_jars/features/receipts/screens/receipt_detail_screen.dart';
import 'package:smart_jars/features/receipts/screens/receipt_review_screen.dart';
import 'package:smart_jars/features/receipts/screens/receipt_scan_screen.dart';
import 'package:smart_jars/features/receipts/screens/receipts_screen.dart';
import 'package:smart_jars/features/search/screens/search_screen.dart';
import 'package:smart_jars/shared/widgets/result_screen.dart';

import '../helpers/mocks.dart';

/// Smoke tests of the Phase 5 (receipts) screens with mocked repositories.
void main() {
  late MockJarRepository jars;
  late MockReceiptRepository receipts;
  late MockTransactionRepository transactions;
  late MockUserRepository users;
  late FakeReceiptScanner remote;
  late FakeReceiptScanner offline;
  late FakePhotoPicker picker;
  late ProviderContainer container;

  final pngBase64 = base64Encode(
    img.encodePng(img.Image(width: 40, height: 60)),
  );
  final today = DateTime.now();
  final todayText = DateFormat('dd/MM/yyyy').format(today);
  final thisMonth =
      '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}';

  ReceiptList listOf(List<Receipt> items, {String? month}) => ReceiptList(
    month: month ?? thisMonth,
    total: items.fold(0, (s, r) => s + r.total),
    byCategory: {
      'food': items
          .where((r) => r.category == 'food')
          .fold(0, (s, r) => s + r.total),
      'shopping': items
          .where((r) => r.category == 'shopping')
          .fold(0, (s, r) => s + r.total),
    },
    items: items,
  );

  final shopReceipt = Receipt(
    id: 'r-2',
    merchant: 'Co.op Mart',
    purchasedAt: DateTime(today.year, today.month, 1),
    total: 200000,
    items: const [ReceiptItem(name: 'Sữa tươi', qty: 2, amount: 60000)],
    category: 'shopping',
    jarId: 'jar-1',
    txId: 'tx-2',
    ocrSource: OcrSource.mlkit,
    hasImage: false,
  );

  setUpAll(() {
    registerFallbackValue(
      NewReceipt(
        jarId: 'x',
        merchant: 'x',
        purchasedAt: DateTime(2026),
        total: 1,
        category: 'other',
        ocrSource: OcrSource.manual,
      ),
    );
  });

  setUp(() async {
    jars = MockJarRepository();
    receipts = MockReceiptRepository();
    transactions = MockTransactionRepository();
    users = MockUserRepository();
    remote = FakeReceiptScanner(testDraft);
    offline = FakeReceiptScanner(
      const ReceiptDraft(ocrSource: OcrSource.mlkit),
    );
    picker = FakePhotoPicker(testPhoto);
    when(() => jars.listJars()).thenAnswer((_) async => testJars);
    when(() => users.getMe()).thenAnswer((_) async => testProfile);
    when(
      () => receipts.list(
        month: any(named: 'month'),
        category: any(named: 'category'),
      ),
    ).thenAnswer((_) async => listOf([testReceipt, shopReceipt]));
    when(() => receipts.get(any())).thenAnswer(
      (_) async =>
          Receipt.fromMap({...testReceipt.toMap(), 'imageBase64': pngBase64}),
    );
    when(() => transactions.getTransaction(any()))
        .thenAnswer((_) async => testReceiptTx);
    when(() => transactions.search(any())).thenAnswer((_) async => []);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    container = ProviderContainer.test(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        jarRepositoryProvider.overrideWithValue(jars),
        receiptRepositoryProvider.overrideWithValue(receipts),
        transactionRepositoryProvider.overrideWithValue(transactions),
        remoteReceiptScannerProvider.overrideWithValue(remote),
        offlineReceiptScannerProvider.overrideWithValue(offline),
        photoPickerProvider.overrideWithValue(picker),
        imageCompressorProvider.overrideWithValue(
          (bytes) async => Uint8List.fromList([1, 2, 3]),
        ),
        authRepositoryProvider.overrideWithValue(signedInAuth()),
        userRepositoryProvider.overrideWithValue(users),
      ],
    );
    await container.read(sessionProvider.notifier).restore();
  });

  Future<void> pumpAt(
    WidgetTester tester,
    String location, {
    Object? extra,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: location,
      initialExtra: extra,
      routes: [
        GoRoute(
          path: Routes.home,
          builder: (_, _) => const Scaffold(body: Text('HOME')),
        ),
        GoRoute(
          path: Routes.receipts,
          builder: (_, _) => ReceiptsScreen(now: today),
          routes: [
            GoRoute(path: 'scan', builder: (_, _) => const ReceiptScanScreen()),
            GoRoute(
              path: 'review',
              builder: (_, state) =>
                  ReceiptReviewScreen(args: state.extra! as ReceiptReviewArgs),
            ),
            GoRoute(
              path: ':id',
              builder: (_, state) => ReceiptDetailScreen(
                id: state.pathParameters['id']!,
                initial: state.extra as Receipt?,
              ),
            ),
          ],
        ),
        GoRoute(path: Routes.search, builder: (_, _) => const SearchScreen()),
        GoRoute(
          path: '/transactions/:id',
          builder: (_, state) => TransactionDetailScreen(
            id: state.pathParameters['id']!,
            initial: state.extra as MoneyTransaction?,
          ),
        ),
        GoRoute(
          path: Routes.result,
          builder: (_, state) =>
              ResultScreen(transaction: state.extra! as MoneyTransaction),
        ),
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

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  /// The review form is long: scroll to a widget before using it.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester) async {
    await reveal(tester, find.text(S.saveReceipt));
    await tester.tap(find.text(S.saveReceipt));
    await tester.pumpAndSettle();
  }

  void stubCreate() {
    when(() => receipts.create(any())).thenAnswer(
      (_) async => (receipt: testReceipt, transaction: testReceiptTx),
    );
  }

  group('Review', () {
    testWidgets(
      'merchant null: must type the shop name; date defaults to today',
      (tester) async {
        stubCreate();
        await pumpAt(
          tester,
          Routes.receiptReview,
          extra: const ReceiptReviewArgs(
            draft: ReceiptDraft(total: 45000, ocrSource: OcrSource.gemini),
            photo: null,
          ),
        );
        expect(find.text(todayText), findsOneWidget);

        await tapSave(tester);
        expect(find.text(S.merchantRequired), findsOneWidget);
        verifyNever(() => receipts.create(any()));

        await reveal(tester, field(S.merchant));
        await tester.enterText(field(S.merchant), 'Tiệm bánh Như Lan');
        await tapSave(tester);

        final sent =
            verify(() => receipts.create(captureAny())).captured.single
                as NewReceipt;
        expect(sent.merchant, 'Tiệm bánh Như Lan');
        expect(sent.purchasedAt, DateTime(today.year, today.month, today.day));
        expect(sent.total, 45000);
        expect(sent.jarId, 'jar-1'); // first jar that can pay
        expect(sent.ocrSource, OcrSource.gemini);
        expect(sent.imageBase64, isNull); // no photo
        expect(find.text(S.resultSuccess), findsOneWidget);
      },
    );

    testWidgets(
      'read values are prefilled and sent with the compressed photo',
      (tester) async {
        stubCreate();
        await pumpAt(
          tester,
          Routes.receiptReview,
          extra: ReceiptReviewArgs(draft: testDraft, photo: testPhoto),
        );
        expect(find.text('Highlands Coffee'), findsOneWidget);
        expect(find.text('20/11/2026'), findsOneWidget);
        expect(find.text('95.000'), findsOneWidget);
        expect(find.text('Phin Sữa Đá'), findsOneWidget);

        await reveal(tester, field(S.note));
        await tester.enterText(field(S.note), 'Họp nhóm');
        await tapSave(tester);

        final sent =
            verify(() => receipts.create(captureAny())).captured.single
                as NewReceipt;
        expect(sent.toMap(), {
          'jarId': 'jar-1',
          'merchant': 'Highlands Coffee',
          'purchasedAt': '2026-11-20',
          'total': 95000,
          'subtotal': 105000,
          'discount': 10000,
          'items': [
            {
              'name': 'Phin Sữa Đá',
              'qty': 2,
              'unitPrice': null,
              'amount': 70000,
            },
            {
              'name': 'Bánh mì que',
              'qty': 1,
              'unitPrice': null,
              'amount': 35000,
            },
          ],
          'category': 'food',
          'note': 'Họp nhóm',
          'imageBase64': 'AQID',
          'ocrSource': 'gemini',
          'rawText': 'HIGHLANDS COFFEE',
        });
      },
    );

    testWidgets('total above the jar balance is refused before saving', (
      tester,
    ) async {
      when(() => jars.listJars()).thenAnswer(
        (_) async => const [
          Jar(
            id: 'jar-1',
            name: 'Thiết yếu',
            icon: 'essentials',
            color: '#2E7D32',
            balance: 50000,
            isSavings: false,
            order: 0,
          ),
        ],
      );
      await pumpAt(
        tester,
        Routes.receiptReview,
        extra: ReceiptReviewArgs(draft: testDraft),
      );
      // No jar can pay 95.000 đ: none preselected.
      await tapSave(tester);
      expect(find.text(S.pickJar), findsWidgets);

      await reveal(tester, find.text(S.receiptJar));
      await tester.tap(find.text(S.receiptJar));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thiết yếu').last);
      await tester.pumpAndSettle();
      await tapSave(tester);
      expect(find.text(S.jarBalanceNotEnough), findsOneWidget);
      verifyNever(() => receipts.create(any()));
    });

    testWidgets('add / remove items; use the items total', (tester) async {
      await pumpAt(
        tester,
        Routes.receiptReview,
        extra: ReceiptReviewArgs(draft: testDraft),
      );
      expect(find.text(S.itemsSum('105.000 đ')), findsOneWidget);

      await tester.tap(find.text(S.addItem));
      await tester.pumpAndSettle();
      await tester.enterText(field(S.itemName).last, 'Nước suối');
      await tester.enterText(field(S.itemAmount).last, '15000');
      await tester.pumpAndSettle();
      expect(find.text(S.itemsSum('120.000 đ')), findsOneWidget);

      await tester.tap(find.byTooltip(S.removeItem).first);
      await tester.pumpAndSettle();
      expect(find.text('Phin Sữa Đá'), findsNothing);
      expect(find.text(S.itemsSum('50.000 đ')), findsOneWidget);

      await tester.tap(find.text(S.useItemsTotal));
      await tester.pumpAndSettle();
      expect(find.text('50.000'), findsWidgets);
    });

    testWidgets(
      'empty shop name blocks saving even when the field is scrolled away',
      (tester) async {
        stubCreate();
        // A long receipt: the shop name field is far above the save button.
        final draft = ReceiptDraft(
          total: 90000,
          items: [
            for (var i = 1; i <= 9; i++)
              ReceiptItem(name: 'Món $i', qty: 1, amount: 10000),
          ],
          ocrSource: OcrSource.gemini,
        );
        await pumpAt(
          tester,
          Routes.receiptReview,
          extra: ReceiptReviewArgs(draft: draft),
        );
        await reveal(tester, find.text(S.saveReceipt));
        expect(
          tester.getRect(field(S.merchant)).bottom,
          lessThan(0),
          reason: 'the shop name field is scrolled out of view',
        );

        await tester.tap(find.text(S.saveReceipt));
        await tester.pumpAndSettle();

        verifyNever(() => receipts.create(any()));
        expect(find.text(S.merchantRequired), findsOneWidget);
        // Scrolled back to the field with the error.
        expect(tester.getRect(field(S.merchant)).top, greaterThanOrEqualTo(0));

        // Whitespace only is still empty.
        await tester.enterText(field(S.merchant), '   ');
        await tapSave(tester);
        verifyNever(() => receipts.create(any()));
        expect(find.text(S.merchantRequired), findsOneWidget);
      },
    );

    testWidgets('a 422 naming a field shows which field is wrong', (
      tester,
    ) async {
      when(() => receipts.create(any())).thenThrow(
        const ApiException(
          'validation_error',
          statusCode: 422,
          message: 'purchasedAt: must not be in the future',
        ),
      );
      await pumpAt(
        tester,
        Routes.receiptReview,
        extra: ReceiptReviewArgs(draft: testDraft),
      );
      await tapSave(tester);
      expect(find.text('Ngày mua không được sau hôm nay.'), findsOneWidget);
    });

    testWidgets('a 422 without detail keeps the generic message', (
      tester,
    ) async {
      when(() => receipts.create(any()))
          .thenThrow(const ApiException('validation_error', statusCode: 422));
      await pumpAt(
        tester,
        Routes.receiptReview,
        extra: ReceiptReviewArgs(draft: testDraft),
      );
      await tapSave(tester);
      expect(find.text('Dữ liệu không hợp lệ.'), findsOneWidget);
    });

    testWidgets('total read from the receipt shows no suggestion chips', (
      tester,
    ) async {
      await pumpAt(
        tester,
        Routes.receiptReview,
        extra: ReceiptReviewArgs(
          draft: ReceiptDraft(
            merchant: 'Bách Hóa Xanh',
            total: 360000,
            ocrSource: OcrSource.gemini,
          ),
        ),
      );
      await reveal(tester, find.text(S.receiptTotal));
      expect(find.text('360.000'), findsOneWidget);
      expect(find.text('360.000.000'), findsNothing);
      expect(find.text('3.600.000.000'), findsNothing);
      expect(find.text('36.000.000.000'), findsNothing);
    });

    testWidgets('server errors are shown in Vietnamese', (tester) async {
      when(
        () => receipts.create(any()),
      ).thenThrow(const ApiException('insufficient_balance', statusCode: 400));
      await pumpAt(
        tester,
        Routes.receiptReview,
        extra: ReceiptReviewArgs(draft: testDraft),
      );
      await tapSave(tester);
      expect(
        find.text(S.errorMessage(const AppException('insufficient_balance'))),
        findsOneWidget,
      );
    });
  });

  group('Scan', () {
    testWidgets('privacy note; photo → reading → review', (tester) async {
      final gate = Completer<void>();
      remote.gate = gate;
      await pumpAt(tester, Routes.receiptScan);
      expect(find.text(S.scanPrivacyNote), findsOneWidget);

      await tester.tap(find.text(S.takePhoto));
      await tester.pump();
      expect(find.text(S.readingReceipt), findsOneWidget);
      expect(find.text(S.cancel), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(S.reviewReceiptTitle), findsOneWidget);
      expect(find.text('Highlands Coffee'), findsOneWidget);
    });

    testWidgets('"Hủy" while reading returns to the photo choice', (
      tester,
    ) async {
      final gate = Completer<void>();
      remote.gate = gate;
      await pumpAt(tester, Routes.receiptScan);
      await tester.tap(find.text(S.pickFromGallery));
      await tester.pump();
      await tester.tap(find.text(S.cancel));
      await tester.pump();
      expect(find.text(S.scanPrivacyNote), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(S.reviewReceiptTitle), findsNothing);
    });

    testWidgets('unreadable → error, then "Nhập tay" opens an empty review', (
      tester,
    ) async {
      remote.result = const ApiException('receipt_unreadable', statusCode: 422);
      await pumpAt(tester, Routes.receiptScan);
      await tester.tap(find.text(S.takePhoto));
      await tester.pumpAndSettle();
      expect(
        find.text(S.errorMessage(const AppException('receipt_unreadable'))),
        findsOneWidget,
      );
      expect(offline.calls, 0);

      await tester.tap(find.text(S.enterManually));
      await tester.pumpAndSettle();
      expect(find.text(S.reviewReceiptTitle), findsOneWidget);
      expect(
        find.text(S.ocrSourceLabel(OcrSource.manual), findRichText: true),
        findsNothing,
      );
      expect(
        find.textContaining(S.ocrSourceLabel(OcrSource.manual)),
        findsOneWidget,
      );
    });

    testWidgets('server unavailable → read on the device, warning banner', (
      tester,
    ) async {
      remote.result = const ApiException('ocr_unavailable', statusCode: 503);
      await pumpAt(tester, Routes.receiptScan);
      await tester.tap(find.text(S.takePhoto));
      await tester.pumpAndSettle();
      expect(find.text(S.reviewOfflineBanner), findsOneWidget);
    });

    testWidgets('429 shows the waiting time', (tester) async {
      remote.result = const ApiException(
        'ocr_rate_limited',
        statusCode: 429,
        retryAfter: Duration(seconds: 4),
      );
      await pumpAt(tester, Routes.receiptScan);
      await tester.tap(find.text(S.takePhoto));
      await tester.pumpAndSettle();
      expect(find.text(S.retryAfterSeconds(4)), findsOneWidget);
    });
  });

  group('List and detail', () {
    testWidgets('month total, category filter, previous month, detail', (
      tester,
    ) async {
      await pumpAt(tester, Routes.receipts);
      expect(find.text(S.monthLabel(today.month, today.year)), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('receipts-total'))).data,
        '295.000 đ',
      );
      expect(find.text('Co.op Mart'), findsOneWidget);

      await tester.tap(
        find.textContaining(S.expenseCategory('shopping')).first,
      );
      await tester.pumpAndSettle();
      verify(() => receipts.list(month: thisMonth, category: 'shopping'))
          .called(1);

      await tester.tap(find.byTooltip(S.previousMonth));
      await tester.pumpAndSettle();
      final previous = DateTime(today.year, today.month - 1);
      verify(
        () => receipts.list(
          month:
              '${previous.year.toString().padLeft(4, '0')}-${previous.month.toString().padLeft(2, '0')}',
          category: 'shopping',
        ),
      ).called(1);

      await tester.tap(find.text(S.allCategories));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Highlands Coffee'));
      await tester.pumpAndSettle();
      expect(find.text(S.receiptDetailTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('receipt-image')), findsOneWidget);
      expect(find.text('Phin Sữa Đá'), findsOneWidget);
    });

    testWidgets('next month is disabled on the current month', (tester) async {
      await pumpAt(tester, Routes.receipts);
      final next = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.chevron_right),
      );
      expect(next.onPressed, isNull);
    });
  });

  group('Transaction detail order block', () {
    testWidgets('shown for a receipt expense, with a link to the receipt', (
      tester,
    ) async {
      await pumpAt(tester, Routes.transactionDetail('tx-receipt'));
      expect(find.byKey(const ValueKey('order-block')), findsOneWidget);
      expect(find.text('105.000 đ'), findsOneWidget);
      expect(find.text('10.000 đ'), findsOneWidget);
      expect(find.text('Phin Sữa Đá x2, Bánh mì que x1'), findsOneWidget);

      await tester.tap(find.text(S.viewReceipt));
      await tester.pumpAndSettle();
      expect(find.text(S.receiptDetailTitle), findsOneWidget);
    });

    testWidgets('hidden when order is null', (tester) async {
      when(() => transactions.getTransaction(any()))
          .thenAnswer((_) async => testTransaction);
      await pumpAt(tester, Routes.transactionDetail('tx-1'));
      expect(find.byKey(const ValueKey('order-block')), findsNothing);
      expect(find.text(S.orderInfo), findsNothing);
    });
  });

  testWidgets('Search finds receipts by item name (no diacritics)', (
    tester,
  ) async {
    await pumpAt(tester, Routes.search);
    await tester.enterText(find.byType(TextField), 'sua tuoi');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    expect(find.text(S.searchReceipts), findsOneWidget);
    expect(find.text('Co.op Mart'), findsOneWidget);
  });
}
