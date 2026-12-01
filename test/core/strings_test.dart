import 'package:flutter_test/flutter_test.dart';
import 'package:smart_jars/core/exceptions.dart';
import 'package:smart_jars/core/strings.dart';

void main() {
  test('errorMessage translates known codes', () {
    expect(
      S.errorMessage(const ApiException('phone_taken', statusCode: 409)),
      'Số điện thoại này đã được đăng ký.',
    );
    expect(
      S.errorMessage(const AuthException('invalid_credentials')),
      'Số điện thoại hoặc mật khẩu không đúng.',
    );
    expect(S.errorMessage(const NetworkException()), contains('kết nối mạng'));
  });

  test('errorMessage translates the jar error codes', () {
    const generic = 'Đã có lỗi xảy ra. Vui lòng thử lại.';
    for (final code in [
      'jar_name_taken',
      'jar_not_empty',
      'jar_not_found',
      'plan_percent_not_100',
      'plan_not_found',
      'same_source_target',
      'insufficient_balance',
    ]) {
      final message = S.errorMessage(ApiException(code, statusCode: 400));
      expect(message, isNot(generic), reason: code);
    }
    expect(
      S.errorMessage(const ApiException('jar_not_empty', statusCode: 409)),
      contains('còn tiền'),
    );
  });

  test('errorMessage falls back to a generic message', () {
    expect(
      S.errorMessage(const AppException('something_new')),
      'Đã có lỗi xảy ra. Vui lòng thử lại.',
    );
    expect(
      S.errorMessage(StateError('x')),
      'Đã có lỗi xảy ra. Vui lòng thử lại.',
    );
  });

  test('errorMessage translates the Phase 3 codes', () {
    const generic = 'Đã có lỗi xảy ra. Vui lòng thử lại.';
    for (final code in [
      'bank_already_linked',
      'linked_bank_limit',
      'linked_bank_not_found',
      'jar_not_savings',
      'transaction_not_found',
    ]) {
      final message = S.errorMessage(ApiException(code, statusCode: 400));
      expect(message, isNot(generic), reason: code);
    }
  });

  test('failure reasons and statuses', () {
    expect(S.failureReason('bank_limit_exceeded'), contains('50.000.000 đ'));
    expect(S.failureReason('other'), isNotEmpty);
    expect(S.txStatus('success'), 'Thành công');
    expect(S.txStatus('failed'), 'Thất bại');
    expect(S.txStatus('refundRequested'), contains('hoàn'));
  });

  group('receiptSaveError', () {
    ApiException invalid(String message) =>
        ApiException('validation_error', statusCode: 422, message: message);

    test('names the invalid field in Vietnamese', () {
      expect(
        S.receiptSaveError(
          invalid(
            'merchant: Too small: expected string to have >=1 characters',
          ),
        ),
        'Tên cửa hàng không hợp lệ.',
      );
      expect(
        S.receiptSaveError(invalid('total: Too big')),
        'Tổng tiền không hợp lệ.',
      );
      expect(
        S.receiptSaveError(invalid('purchasedAt: must not be in the future')),
        'Ngày mua không được sau hôm nay.',
      );
      expect(
        S.receiptSaveError(invalid('discount: must not exceed subtotal')),
        'Giảm giá không được lớn hơn tạm tính.',
      );
      expect(
        S.receiptSaveError(invalid('items.2.name: Too small')),
        'Món thứ 3: tên món không hợp lệ.',
      );
      expect(
        S.receiptSaveError(invalid('items.0: Invalid input')),
        'Món thứ 1 không hợp lệ.',
      );
    });

    test('never shows the raw detail; falls back to the generic message', () {
      const generic = 'Dữ liệu không hợp lệ.';
      final secret = invalid(
        'rawText: contains 0912345678 and card 4111111111111111',
      );
      expect(S.receiptSaveError(secret), 'Nội dung đọc được không hợp lệ.');
      expect(S.receiptSaveError(secret), isNot(contains('0912345678')));
      expect(S.receiptSaveError(invalid('password: secret123')), generic);
      expect(S.receiptSaveError(invalid('no field here')), generic);
      expect(
        S.receiptSaveError(
          const ApiException('validation_error', statusCode: 422),
        ),
        generic,
      );
      // Other errors keep their usual message.
      expect(
        S.receiptSaveError(
          const ApiException('image_too_large', statusCode: 422),
        ),
        S.errorMessage(const AppException('image_too_large')),
      );
      expect(
        S.receiptSaveError(
          const ApiException('insufficient_balance', statusCode: 400),
        ),
        S.errorMessage(const AppException('insufficient_balance')),
      );
    });
  });
}
