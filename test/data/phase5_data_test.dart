import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:mocktail/mocktail.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/data/models/money_transaction.dart';
import 'package:smart_jars/data/models/receipt.dart';
import 'package:smart_jars/data/repositories/receipt_repository.dart';
import 'package:smart_jars/data/services/api_client.dart';
import 'package:smart_jars/data/services/image_compress.dart';
import 'package:smart_jars/data/services/receipt_scanner.dart';
import 'package:smart_jars/data/services/receipt_text_parser.dart';

import '../helpers/mocks.dart';

void main() {
  final txJson = {
    'id': 'tx-1',
    'code': 'SJ261120ABCDEF',
    'type': 'expense',
    'title': 'Thanh toán Highlands Coffee',
    'amount': 95000,
    'direction': 'out',
    'status': 'success',
    'createdAt': '2026-11-20T05:00:00.000Z',
    'source': {'kind': 'jar', 'id': 'jar-1', 'label': 'Thiết yếu'},
    'target': {'kind': 'merchant', 'id': null, 'label': 'Highlands Coffee'},
    'category': 'food',
    'note': null,
    'receiptId': 'r-1',
    'failureReason': null,
    'order': {
      'originalPrice': 105000,
      'discount': 10000,
      'service': 'Ăn uống',
      'orderCode': null,
      'description': 'Phin Sữa Đá x2, Bánh mì que x1',
    },
  };

  final receiptJson = {
    'id': 'r-1',
    'merchant': 'Highlands Coffee',
    'purchasedAt': '2026-11-20',
    'total': 95000,
    'subtotal': 105000,
    'discount': 10000,
    'items': [
      {'name': 'Phin Sữa Đá', 'qty': 2, 'unitPrice': 35000, 'amount': 70000},
    ],
    'category': 'food',
    'jarId': 'jar-1',
    'txId': 'tx-1',
    'ocrSource': 'gemini',
    'note': null,
    'hasImage': true,
    'imageBase64': 'AAAA',
    'rawText': 'HIGHLANDS',
    'createdAt': '2026-11-21T03:00:00.000Z',
  };

  group('models', () {
    test('TxOrder is parsed; old transactions have no order', () {
      final tx = MoneyTransaction.fromMap(txJson);
      expect(tx.order?.originalPrice, 105000);
      expect(tx.order?.discount, 10000);
      expect(tx.order?.description, 'Phin Sữa Đá x2, Bánh mì que x1');
      expect(MoneyTransaction.fromMap(tx.toMap()), tx);
      expect(
        MoneyTransaction.fromMap({...txJson, 'order': null}).order,
        isNull,
      );
      final legacy = Map<String, dynamic>.of(txJson)..remove('order');
      expect(MoneyTransaction.fromMap(legacy).order, isNull);
    });

    test('ReceiptDraft with missing merchant/date; round trip', () {
      final draft = ReceiptDraft.fromMap({
        'merchant': null,
        'purchasedAt': null,
        'total': 45000,
        'subtotal': null,
        'discount': null,
        'items': [],
        'category': 'shopping',
        'rawText': 'x',
        'ocrSource': 'gemini',
      });
      expect(draft.merchant, isNull);
      expect(draft.purchasedAt, isNull);
      expect(draft.total, 45000);
      expect(ReceiptDraft.fromMap(draft.toMap()), draft);
      expect(const ReceiptDraft.empty().ocrSource, OcrSource.manual);
    });

    test('dates are calendar days', () {
      expect(parseIsoDate('2026-11-20'), DateTime(2026, 11, 20));
      expect(parseIsoDate('2026-02-30'), isNull);
      expect(parseIsoDate('20/11/2026'), isNull);
      expect(isoDate(DateTime(2026, 1, 5)), '2026-01-05');
    });

    test('Receipt and ReceiptList', () {
      final r = Receipt.fromMap(receiptJson);
      expect(r.purchasedAt, DateTime(2026, 11, 20));
      expect(r.items.single.amount, 70000);
      expect(r.hasImage, isTrue);
      final list = ReceiptList.fromMap({
        'month': '2026-11',
        'total': 95000,
        'byCategory': {'food': 95000, 'other': 0},
        'items': [
          {...receiptJson, 'imageBase64': null, 'rawText': null},
        ],
      });
      expect(list.byCategory['food'], 95000);
      expect(list.items.single.imageBase64, isNull);
    });

    test('NewReceipt body leaves out empty optional fields', () {
      final body = NewReceipt(
        jarId: 'jar-1',
        merchant: '  Chợ  ',
        purchasedAt: DateTime(2026, 11, 21),
        total: 30000,
        category: 'shopping',
        ocrSource: OcrSource.manual,
        note: '   ',
        rawText: '',
      ).toMap();
      expect(body, {
        'jarId': 'jar-1',
        'merchant': 'Chợ',
        'purchasedAt': '2026-11-21',
        'total': 30000,
        'items': <Map<String, dynamic>>[],
        'category': 'shopping',
        'ocrSource': 'manual',
      });
    });
  });

  group('ApiClient Retry-After', () {
    setUpAll(() => registerFallbackValue(FakeBaseRequest()));

    test('a 429 carries retryAfter', () async {
      final httpClient = MockHttpClient();
      when(() => httpClient.send(any())).thenAnswer(
        (_) async => http.StreamedResponse(
          Stream.value(
            utf8.encode(
              jsonEncode({'error': 'ocr_rate_limited', 'message': 'wait'}),
            ),
          ),
          429,
          headers: {'retry-after': '4'},
        ),
      );
      final api = ApiClient(
        baseUrl: 'https://api.test/api/v1',
        httpClient: httpClient,
        tokenProvider: ({bool forceRefresh = false}) async => 't',
      );
      await expectLater(
        api.post('/receipts/scan', body: {}),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'ocr_rate_limited')
              .having(
                (e) => e.retryAfter,
                'retryAfter',
                const Duration(seconds: 4),
              ),
        ),
      );
    });
  });

  group('ReceiptRepository', () {
    late MockApiClient api;
    late ApiReceiptRepository repo;
    setUp(() {
      api = MockApiClient();
      repo = ApiReceiptRepository(api);
    });

    test('scan sends base64 JPEG', () async {
      when(() => api.post('/receipts/scan', body: any(named: 'body')))
          .thenAnswer(
            (_) async => {
              'merchant': 'Circle K',
              'purchasedAt': '2026-11-21',
              'total': 45000,
              'items': [],
              'category': 'shopping',
              'rawText': '',
              'ocrSource': 'gemini',
            },
          );
      final draft = await repo.scan(Uint8List.fromList([0xff, 0xd8, 0xff]));
      expect(draft.merchant, 'Circle K');
      verify(
        () => api.post(
          '/receipts/scan',
          body: {'imageBase64': '/9j/', 'mimeType': 'image/jpeg'},
        ),
      ).called(1);
    });

    test('create returns the receipt and the transaction', () async {
      when(() => api.post('/receipts', body: any(named: 'body'))).thenAnswer(
        (_) async => {'receipt': receiptJson, 'transaction': txJson},
      );
      final result = await repo.create(
        NewReceipt(
          jarId: 'jar-1',
          merchant: 'Highlands Coffee',
          purchasedAt: DateTime(2026, 11, 20),
          total: 95000,
          category: 'food',
          ocrSource: OcrSource.gemini,
        ),
      );
      expect(result.receipt.id, 'r-1');
      expect(result.transaction.order?.service, 'Ăn uống');
    });

    test('list builds the query; get encodes the id', () async {
      when(() => api.get(any())).thenAnswer(
        (_) async => {
          'month': '2026-11',
          'total': 0,
          'byCategory': <String, dynamic>{},
          'items': <dynamic>[],
        },
      );
      await repo.list();
      await repo.list(month: '2026-10', category: 'food');
      verify(() => api.get('/receipts')).called(1);
      verify(() => api.get('/receipts?month=2026-10&category=food')).called(1);

      when(() => api.get('/receipts/a%2Fb'))
          .thenAnswer((_) async => receiptJson);
      expect((await repo.get('a/b')).merchant, 'Highlands Coffee');
    });

    test('RemoteReceiptScanner uses the repository', () async {
      when(() => api.post('/receipts/scan', body: any(named: 'body')))
          .thenThrow(const ApiException('ocr_unavailable', statusCode: 503));
      final scanner = RemoteReceiptScanner(repo);
      expect(
        () => scanner.scan(ReceiptPhoto(path: 'x.jpg', bytes: Uint8List(3))),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('parseReceiptText (ML Kit fallback)', () {
    final today = DateTime(2026, 11, 22, 10);

    test('typical Vietnamese receipt', () {
      const text = '''
HIGHLANDS COFFEE
Đ/c: 12 Lê Lợi, Q1, TP.HCM
ĐT: 0283 822 1234
HÓA ĐƠN BÁN HÀNG
Ngày: 20/11/2026 08:15
Phin Sữa Đá     2   35.000   70.000
Bánh mì que     1   35.000   35.000
Tạm tính                     105.000
Giảm giá                      10.000
Tổng cộng                     95.000
Tiền khách đưa               100.000
Tiền thừa                      5.000
''';
      final draft = parseReceiptText(text, today: today);
      expect(draft.merchant, 'HIGHLANDS COFFEE');
      expect(draft.purchasedAt, DateTime(2026, 11, 20));
      expect(draft.total, 95000);
      expect(draft.ocrSource, OcrSource.mlkit);
      expect(draft.items, isEmpty);
      expect(draft.rawText, text);
    });

    test('total on the next line, unaccented text, short year', () {
      const text =
          'Circle K\nNgay 21-11-26\nTONG THANH TOAN\n45,000 VND\nCASH 50,000';
      final draft = parseReceiptText(text, today: today);
      expect(draft.merchant, 'Circle K');
      expect(draft.purchasedAt, DateTime(2026, 11, 21));
      expect(draft.total, 45000);
    });

    test('no total line → biggest amount; phone numbers and times ignored', () {
      const text =
          'Tiệm tạp hóa Bà Năm\nHotline 0912345678\n12:30\nGạo 120.000\nĐường 25.000';
      final draft = parseReceiptText(text, today: today);
      expect(draft.total, 120000);
    });

    test('future or invalid dates are ignored; nothing readable', () {
      expect(
        parseReceiptText(
          'Shop ABC\n30/12/2026\nTổng 10.000',
          today: today,
        ).purchasedAt,
        isNull,
      );
      expect(
        parseReceiptText('Shop ABC\n31/02/2026', today: today).purchasedAt,
        isNull,
      );
      final empty = parseReceiptText('123\n456', today: today);
      expect(empty.merchant, isNull);
      expect(empty.total, isNull);
    });

    test('amountsIn', () {
      expect(amountsIn('Tổng 1.250.000đ'), [1250000]);
      expect(amountsIn('2 x 35.000 = 70.000'), [35000, 70000]);
      expect(amountsIn('20/11/2026 08:15'), isEmpty);
      expect(amountsIn('0912345678'), isEmpty);
    });
  });

  group('compressForStorage', () {
    test('big photo → JPEG ≤ 600 px and ≤ 300 KB', () {
      final photo = img.Image(width: 1280, height: 1706);
      for (var y = 0; y < photo.height; y++) {
        for (var x = 0; x < photo.width; x++) {
          photo.setPixelRgb(x, y, (x * 7) % 256, (y * 3) % 256, (x + y) % 256);
        }
      }
      final out = compressForStorage(img.encodeJpg(photo, quality: 90))!;
      final decoded = img.decodeJpg(out)!;
      expect(decoded.height, storedImageMaxSide);
      expect(decoded.width, lessThan(storedImageMaxSide));
      expect(out.length, lessThanOrEqualTo(storedImageMaxBytes));
      expect(out.sublist(0, 3), [0xff, 0xd8, 0xff]);
    });

    test('small images keep their size; garbage → null', () {
      final small = img.encodePng(img.Image(width: 200, height: 100));
      final out = compressForStorage(small)!;
      expect(img.decodeJpg(out)!.width, 200);
      expect(compressForStorage(Uint8List.fromList([1, 2, 3])), isNull);
    });
  });
}
