import 'package:flutter_test/flutter_test.dart';
import 'package:freshfarm/core/utils/vietqr_generator.dart';

void main() {
  test('transfer content does not repeat an existing order prefix', () {
    expect(
      VietQRGenerator.getTransferContent('FF-20261222-ABC123'),
      'FF-20261222-ABC123',
    );
    expect(VietQRGenerator.getTransferContent('ORDER-123'), 'FF ORDER-123');
  });
}
