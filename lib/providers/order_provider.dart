import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/order_model.dart';
import '../services/commerce_api_service.dart';

class OrderProvider extends ChangeNotifier {
  List<OrderModel> _orders = [];
  bool _isLoading = false;
  String? _lastError;
  String? _currentUid;
  String? _currentRole;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _ordersSubscription;

  List<OrderModel> get orders => _orders;
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;

  void bindUser(String? uid, String? role) {
    if (_currentUid == uid && _currentRole == role) return;
    _currentUid = uid;
    _currentRole = role;
    unawaited(Future.microtask(() => _watchOrders(uid, role)));
  }

  Future<void> _watchOrders(String? uid, String? role) async {
    if (_currentUid != uid || _currentRole != role) return;
    await _ordersSubscription?.cancel();
    if (_currentUid != uid || _currentRole != role) return;
    _ordersSubscription = null;
    _orders = [];
    _lastError = null;
    _isLoading = uid != null;
    notifyListeners();
    if (uid == null) return;

    try {
      Query<Map<String, dynamic>> query = FirebaseFirestore.instance.collection(
        'orders',
      );
      if (role == 'customer') {
        query = query.where('userId', isEqualTo: uid);
      } else if (role != 'admin' && role != 'supplier') {
        _isLoading = false;
        notifyListeners();
        return;
      }
      _ordersSubscription = query.snapshots().listen(
        (snapshot) {
          if (_currentUid != uid) return;
          _orders =
              snapshot.docs
                  .map((doc) => OrderModel.fromMap(doc.data()))
                  .toList()
                ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          _lastError = null;
          _isLoading = false;
          notifyListeners();
        },
        onError: (Object error) {
          if (_currentUid != uid) return;
          _lastError = 'Không tải được đơn hàng: $error';
          _isLoading = false;
          notifyListeners();
        },
      );
    } catch (error) {
      if (_currentUid != uid) return;
      _lastError = 'Không tải được đơn hàng: $error';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadOrders() => _watchOrders(_currentUid, _currentRole);

  List<OrderModel> getOrdersByStatus(OrderStatus? status) => status == null
      ? _orders
      : _orders.where((order) => order.status == status).toList();

  List<OrderModel> getOrdersForUser(String userId) =>
      _orders.where((order) => order.userId == userId).toList();

  Future<OrderModel> createOrder({
    required String requestId,
    required String userName,
    required String userPhone,
    required String shippingAddress,
    required String note,
    required List<OrderItemModel> items,
    required PaymentMethod paymentMethod,
    required String deliveryPartner,
  }) async {
    final order = await CommerceApiService.createOrder(
      requestId: requestId,
      userName: userName,
      userPhone: userPhone,
      shippingAddress: shippingAddress,
      note: note,
      items: items,
      paymentMethod: paymentMethod,
      deliveryPartner: deliveryPartner,
    );
    _replaceOrder(order);
    return order;
  }

  Future<void> advanceOrderStatus(String orderId) async {
    _replaceOrder(await CommerceApiService.advanceOrder(orderId));
  }

  Future<void> cancelOrder(String orderId) async {
    _replaceOrder(await CommerceApiService.cancelOrder(orderId));
  }

  Future<void> confirmPayment(String orderId, String bankReference) async {
    _replaceOrder(
      await CommerceApiService.confirmPayment(orderId, bankReference),
    );
  }

  void _replaceOrder(OrderModel order) {
    final index = _orders.indexWhere((existing) => existing.id == order.id);
    if (index == -1) {
      _orders.insert(0, order);
    } else {
      _orders[index] = order;
    }
    notifyListeners();
  }

  double get totalRevenue => _orders
      .where((order) => order.status != OrderStatus.cancelled && order.isPaid)
      .fold(0.0, (total, order) => total + order.finalAmount);

  int get completedOrderCount =>
      _orders.where((order) => order.status == OrderStatus.delivered).length;
  int get pendingOrderCount =>
      _orders.where((order) => order.status == OrderStatus.pending).length;
  int get shippingOrderCount =>
      _orders.where((order) => order.status == OrderStatus.shipping).length;

  @override
  void dispose() {
    _ordersSubscription?.cancel();
    super.dispose();
  }
}
