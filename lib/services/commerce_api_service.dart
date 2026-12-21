import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../models/order_model.dart';

class CommerceApiException implements Exception {
  final String message;
  const CommerceApiException(this.message);
  @override
  String toString() => message;
}

class CommerceApiService {
  static const _baseUrl = String.fromEnvironment('OTP_API_BASE_URL');

  static Future<OrderModel> _post(
    String endpoint,
    Map<String, dynamic> data,
  ) async {
    if (_baseUrl.isEmpty) {
      throw const CommerceApiException(
        'Chưa cấu hình OTP_API_BASE_URL cho dịch vụ đơn hàng.',
      );
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const CommerceApiException('Vui lòng đăng nhập lại.');
    }
    try {
      final response = await http
          .post(
            Uri.parse('${_baseUrl.replaceFirst(RegExp(r"/$"), "")}/$endpoint'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${await user.getIdToken()}',
            },
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 30));
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const CommerceApiException('Phản hồi máy chủ không hợp lệ.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CommerceApiException(
          decoded['message']?.toString() ?? 'Không thể xử lý đơn hàng.',
        );
      }
      final order = decoded['order'];
      if (order is! Map<String, dynamic>) {
        throw const CommerceApiException('Máy chủ không trả về đơn hàng.');
      }
      return OrderModel.fromMap(order);
    } on CommerceApiException {
      rethrow;
    } catch (_) {
      throw const CommerceApiException(
        'Không kết nối được dịch vụ đơn hàng. Vui lòng thử lại.',
      );
    }
  }

  static Future<OrderModel> createOrder({
    required String requestId,
    required String userName,
    required String userPhone,
    required String shippingAddress,
    required String note,
    required List<OrderItemModel> items,
    required PaymentMethod paymentMethod,
    required String deliveryPartner,
  }) => _post('createOrder', {
    'requestId': requestId,
    'userName': userName,
    'userPhone': userPhone,
    'shippingAddress': shippingAddress,
    'note': note,
    'items': items
        .map((item) => {'productId': item.productId, 'quantity': item.quantity})
        .toList(),
    'paymentMethod': paymentMethod.name,
    'deliveryPartner': deliveryPartner,
  });

  static Future<OrderModel> advanceOrder(String orderId) =>
      _post('advanceOrder', {'orderId': orderId});

  static Future<OrderModel> cancelOrder(String orderId) =>
      _post('cancelOrder', {'orderId': orderId});

  static Future<OrderModel> confirmPayment(
    String orderId,
    String bankReference,
  ) => _post('confirmPayment', {
    'orderId': orderId,
    'bankReference': bankReference,
  });

  static Future<void> manageUser({
    required String targetUid,
    required String action,
    String? role,
    bool? disabled,
  }) async {
    if (_baseUrl.isEmpty) {
      throw const CommerceApiException('Chưa cấu hình OTP_API_BASE_URL.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const CommerceApiException('Vui lòng đăng nhập lại.');
    }
    final payload = <String, dynamic>{'targetUid': targetUid, 'action': action};
    if (role != null) payload['role'] = role;
    if (disabled != null) payload['disabled'] = disabled;
    try {
      final response = await http
          .post(
            Uri.parse('${_baseUrl.replaceFirst(RegExp(r"/$"), "")}/manageUser'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${await user.getIdToken()}',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 30));
      final decoded = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CommerceApiException(
          decoded is Map
              ? decoded['message']?.toString() ??
                    'Không cập nhật được tài khoản.'
              : 'Không cập nhật được tài khoản.',
        );
      }
    } on CommerceApiException {
      rethrow;
    } catch (_) {
      throw const CommerceApiException(
        'Không kết nối được dịch vụ tài khoản. Vui lòng thử lại.',
      );
    }
  }
}
