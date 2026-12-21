import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/order_model.dart';
import '../../../models/product_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/order_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/freshfarm_image.dart';
import '../customer/supplier_chat_screen.dart';

class SupplierInventoryScreen extends StatefulWidget {
  const SupplierInventoryScreen({super.key});

  @override
  State<SupplierInventoryScreen> createState() =>
      _SupplierInventoryScreenState();
}

class _SupplierInventoryScreenState extends State<SupplierInventoryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _inventorySearchQuery = '';
  bool _onlyLowStock = false;
  String _orderSearchQuery = '';
  OrderStatus? _selectedOrderStatusFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prodProv = Provider.of<ProductProvider>(context);
    final orderProv = Provider.of<OrderProvider>(context);

    final activeOrders = orderProv.orders
        .where(
          (o) =>
              o.status != OrderStatus.delivered &&
              o.status != OrderStatus.cancelled,
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kho Hàng & Phân Phối (NCC)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Đăng xuất',
            onPressed: () => context.read<AuthProvider>().signOut(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.accent,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold),
          tabs: [
            Tab(
              icon: const Icon(Icons.inventory_2_outlined, size: 18),
              text: 'Tồn kho (${prodProv.products.length})',
            ),
            Tab(
              icon: const Icon(Icons.local_shipping_outlined, size: 18),
              text: 'Đơn hàng (${activeOrders.length})',
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // TAB 1: INVENTORY MANAGEMENT & RESTOCKING
                _buildInventoryTab(prodProv),

                // TAB 2: DISPATCH ORDERS WITH LOGISTICS & COLD STORAGE
                _buildDispatchTab(orderProv),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 1: INVENTORY MANAGEMENT
  // ==========================================
  Widget _buildInventoryTab(ProductProvider prodProv) {
    final filtered = prodProv.products.where((p) {
      if (_onlyLowStock && p.stockQuantity >= 45) return false;
      if (_inventorySearchQuery.isEmpty) return true;
      final q = _inventorySearchQuery.toLowerCase();
      return p.name.toLowerCase().contains(q) ||
          p.batchId.toLowerCase().contains(q) ||
          p.farmName.toLowerCase().contains(q);
    }).toList();

    final lowStockCount = prodProv.products
        .where((p) => p.stockQuantity < 45)
        .length;
    final totalStock = prodProv.products.fold<int>(
      0,
      (sum, product) => sum + product.stockQuantity,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Inventory summary
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(
                      Icons.inventory_2_outlined,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const Text(
                      'Tổng quan kho phân phối',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceVariant,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Dữ liệu sản phẩm',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 24,
                  runSpacing: 12,
                  children: [
                    _statItem(
                      'Loại nông sản',
                      '${prodProv.products.length}',
                      AppColors.primary,
                    ),
                    _statItem(
                      'Tổng số lượng',
                      '$totalStock',
                      AppColors.primary,
                    ),
                    _statItem(
                      'Sắp hết hàng',
                      '$lowStockCount mặt hàng',
                      lowStockCount > 0 ? AppColors.warning : AppColors.success,
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Search Box
          TextField(
            onChanged: (val) => setState(() => _inventorySearchQuery = val),
            decoration: InputDecoration(
              hintText: 'Tìm theo tên nông sản, mã lô hàng, nông trại...',
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
            ),
          ),

          const SizedBox(height: 12),

          FilterChip(
            avatar: const Icon(Icons.warning_amber_rounded, size: 18),
            label: Text('Chỉ xem hàng sắp hết ($lowStockCount)'),
            selected: _onlyLowStock,
            onSelected: (value) => setState(() => _onlyLowStock = value),
          ),
          const SizedBox(height: 10),
          Text(
            '${filtered.length} mặt hàng phù hợp',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),

          // Inventory List
          if (filtered.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Không tìm thấy mặt hàng phù hợp.')),
              ),
            ),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filtered.length,
            itemBuilder: (context, index) {
              final p = filtered[index];
              final isLowStock = p.stockQuantity < 45;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isLowStock ? AppColors.warning : AppColors.border,
                    width: isLowStock ? 1.5 : 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: FreshFarmImage(
                          imageUrl: p.imageUrl,
                          width: 55,
                          height: 55,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Lô: ${p.batchId} • ${p.farmName}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Text(
                                  'Tồn kho: ',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  '${p.stockQuantity} ${p.unit}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: isLowStock
                                        ? AppColors.warning
                                        : AppColors.success,
                                  ),
                                ),
                                if (isLowStock) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.warning.withOpacity(
                                        0.15,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'Sắp hết',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: AppColors.warning,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Quick Restock Button
                      IconButton(
                        tooltip: 'Nhập thêm hàng',
                        icon: const Icon(
                          Icons.add_box_outlined,
                          color: AppColors.primary,
                        ),
                        onPressed: () =>
                            _showRestockDialog(context, prodProv, p),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // ==========================================
  // TAB 2: DISPATCH ORDERS
  // ==========================================
  Widget _buildDispatchTab(OrderProvider orderProv) {
    final filteredOrders = orderProv.orders.where((o) {
      final query = _orderSearchQuery.toLowerCase();
      if (query.isNotEmpty &&
          !o.id.toLowerCase().contains(query) &&
          !o.userName.toLowerCase().contains(query) &&
          !o.deliveryTrackingCode.toLowerCase().contains(query)) {
        return false;
      }
      if (_selectedOrderStatusFilter == null) return true;
      return o.status == _selectedOrderStatusFilter;
    }).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 24,
            runSpacing: 12,
            children: [
              _statItem(
                'Tổng đơn',
                '${orderProv.orders.length}',
                AppColors.primary,
              ),
              _statItem(
                'Chờ xác nhận',
                '${orderProv.orders.where((o) => o.status == OrderStatus.pending).length}',
                AppColors.warning,
              ),
              _statItem(
                'Đang xử lý',
                '${orderProv.orders.where((o) => o.status != OrderStatus.pending && o.status != OrderStatus.delivered && o.status != OrderStatus.cancelled).length}',
                AppColors.primary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            onChanged: (value) =>
                setState(() => _orderSearchQuery = value.trim()),
            decoration: const InputDecoration(
              labelText: 'Tìm mã đơn, khách hàng hoặc mã vận đơn',
              prefixIcon: Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          // Filter Chips for Orders
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Tất cả'),
                  selected: _selectedOrderStatusFilter == null,
                  onSelected: (_) =>
                      setState(() => _selectedOrderStatusFilter = null),
                ),
                const SizedBox(width: 6),
                ...OrderStatus.values.map((status) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(status.displayName),
                      selected: _selectedOrderStatusFilter == status,
                      onSelected: (sel) => setState(
                        () => _selectedOrderStatusFilter = sel ? status : null,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),

          const SizedBox(height: 12),

          if (filteredOrders.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Không có đơn hàng phù hợp bộ lọc.')),
              ),
            ),

          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: filteredOrders.length,
            itemBuilder: (context, index) {
              final order = filteredOrders[index];
              final nextState = order.status.nextState;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            order.id,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                              fontSize: 13,
                            ),
                          ),
                          StatusBadge(status: order.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Khách: ${order.userName} (${order.userPhone})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Đ/C: ${order.shippingAddress}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${order.items.length} món • Tổng: ${CurrencyFormatter.format(order.finalAmount)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (order.note.isNotEmpty)
                        Text(
                          'Ghi chú: ${order.note}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SupplierChatScreen(order: order),
                          ),
                        ),
                        icon: const Icon(Icons.chat_bubble_outline, size: 16),
                        label: const Text('Trả lời khách hàng'),
                      ),
                      const Divider(height: 16, color: AppColors.divider),
                      // State Machine Advancement Button
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Đơn vị dự kiến: ${order.deliveryPartner}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                if (order.deliveryTrackingCode.isNotEmpty)
                                  Text(
                                    'Mã vận đơn: ${order.deliveryTrackingCode}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFF0288D1),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (nextState != null)
                            ElevatedButton.icon(
                              onPressed: () async {
                                try {
                                  await orderProv.advanceOrderStatus(order.id);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Đơn ${order.id} chuyển sang: ${nextState.displayName}',
                                      ),
                                      backgroundColor: AppColors.primary,
                                    ),
                                  );
                                } catch (error) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('$error'),
                                        backgroundColor: AppColors.error,
                                      ),
                                    );
                                  }
                                }
                              },
                              icon: const Icon(Icons.arrow_forward, size: 14),
                              label: Text(
                                'Duyệt: ${nextState.displayName}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                visualDensity: VisualDensity.compact,
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                              ),
                            )
                          else
                            const Text(
                              'Đơn đã hoàn tất',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.success,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  void _showRestockDialog(
    BuildContext context,
    ProductProvider prodProv,
    ProductModel product,
  ) {
    final qtyCtrl = TextEditingController(text: '50');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Nhập kho thêm ${product.name}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Số lượng tồn hiện tại: ${product.stockQuantity} ${product.unit}',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Số lượng nhập thêm (${product.unit})',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () async {
              final added = int.tryParse(qtyCtrl.text) ?? 0;
              if (added > 0) {
                try {
                  await prodProv.restockProduct(product.id, added);
                  if (!ctx.mounted || !context.mounted) return;
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Đã nhập thêm $added ${product.unit} cho ${product.name}!',
                      ),
                      backgroundColor: AppColors.success,
                    ),
                  );
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('$error'),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  }
                }
              }
            },
            child: const Text('Xác nhận nhập kho'),
          ),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}
