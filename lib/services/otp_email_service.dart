import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class OtpDispatchResult {
  final String message;
  final DateTime expiresAt;

  const OtpDispatchResult({
    required this.message,
    required this.expiresAt,
  });
}

class OtpValidationException implements Exception {
  final String message;
  const OtpValidationException(this.message);
  @override
  String toString() => message;
}

/// OTP codes and email credentials never leave the external OTP API.
class OtpEmailService {
  static const String _baseUrl = String.fromEnvironment('OTP_API_BASE_URL');

  static Future<Map<String, dynamic>> _post(
    String functionName,
    Map<String, dynamic> data, {
    bool authenticated = false,
  }) async {
    if (_baseUrl.isEmpty) {
      throw const OtpValidationException(
        'Chưa cấu hình địa chỉ API OTP. Hãy chạy ứng dụng với OTP_API_BASE_URL.',
      );
    }
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authenticated) {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw const OtpValidationException('Vui lòng đăng nhập lại.');
      }
      headers['Authorization'] = 'Bearer ${await user.getIdToken()}';
    }
    try {
      final response = await http
          .post(
            Uri.parse('${_baseUrl.replaceFirst(RegExp(r"/$"), "")}/$functionName'),
            headers: headers,
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 30));
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic>) {
        throw const OtpValidationException('Phản hồi máy chủ không hợp lệ.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw OtpValidationException(
          body['message']?.toString() ??
              'Không thể xử lý OTP. Vui lòng thử lại.',
        );
      }
      return body;
    } on OtpValidationException {
      rethrow;
    } catch (_) {
      throw const OtpValidationException(
        'Không kết nối được dịch vụ OTP. Vui lòng thử lại sau.',
      );
    }
  }

  static Future<OtpDispatchResult> sendRegistrationOtp({
    required String name,
    required String role,
    String? farmName,
  }) async {
    final body = await _post('sendRegistrationOtp', {
      'name': name,
      'role': role,
      'farmName': farmName ?? '',
    }, authenticated: true);
    return _sentResult(body);
  }

  static Future<void> verifyRegistrationOtp(String code) async {
    await _post('verifyRegistrationOtp', {'code': code}, authenticated: true);
  }

  static Future<OtpDispatchResult> sendResetOtp(String email) async {
    final body = await _post('sendResetOtp', {'email': email});
    return _sentResult(body);
  }

  static Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    await _post('resetPasswordWithOtp', {
      'email': email,
      'code': code,
      'newPassword': newPassword,
    });
  }

  static OtpDispatchResult _sentResult(Map<String, dynamic> body) {
    final expiresAt = DateTime.tryParse(body['expiresAt']?.toString() ?? '');
    return OtpDispatchResult(
      message:
          body['message']?.toString() ??
          'Nếu email hợp lệ, mã OTP đã được gửi.',
      expiresAt: expiresAt ?? DateTime.now().add(const Duration(minutes: 5)),
    );
  }
}
