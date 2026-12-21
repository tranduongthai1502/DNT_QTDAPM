class VietQRGenerator {
  static const String bankId = String.fromEnvironment('VIETQR_BANK_ID');
  static const String accountNumber = String.fromEnvironment(
    'VIETQR_ACCOUNT_NUMBER',
  );
  static const String accountName = String.fromEnvironment(
    'VIETQR_ACCOUNT_NAME',
  );
  static bool get isConfigured =>
      bankId.isNotEmpty && accountNumber.isNotEmpty && accountName.isNotEmpty;

  static String getTransferContent(String orderId) =>
      orderId.startsWith('FF-') ? orderId : 'FF $orderId';

  /// Generates the standard VietQR image URL compatible with all Vietnamese banking apps
  static String getQuickImageUrl({
    required num amount,
    required String orderId,
    String? memo,
  }) {
    if (!isConfigured) throw StateError('Chưa cấu hình tài khoản nhận VietQR.');
    final info = Uri.encodeComponent(memo ?? getTransferContent(orderId));
    final name = Uri.encodeComponent(accountName);
    return 'https://img.vietqr.io/image/$bankId-$accountNumber-compact.png?amount=${amount.toInt()}&addInfo=$info&accountName=$name';
  }
}
