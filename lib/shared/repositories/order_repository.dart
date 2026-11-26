import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import '../../core/constants/supabase_tables.dart';
import '../models/order.dart';

/// Payment options supported by the `place_order` database function.
enum PaymentMethod {
  cod('cod', 'Cash on Delivery'),
  upi('upi', 'UPI');

  const PaymentMethod(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static String labelFor(String provider) =>
      PaymentMethod.values.where((m) => m.dbValue == provider).map((m) => m.label).firstOrNull ?? provider;
}

const _orderSelect = '*, order_items(*), shipping_address:addresses!shipping_address_id(*), payments(*)';

class OrderRepository {
  OrderRepository(this._client);

  final SupabaseClient _client;

  Future<List<Order>> fetchOrders(String userId) async {
    final rows = await _client
        .from(SupabaseTables.orders)
        .select(_orderSelect)
        .eq('user_id', userId)
        .order('placed_at', ascending: false);
    return rows.map(Order.fromJson).toList();
  }

  Future<List<Order>> fetchAllOrders({OrderStatus? status, int limit = 50}) async {
    var query = _client.from(SupabaseTables.orders).select(_orderSelect);
    if (status != null) query = query.eq('status', status.name);
    final rows = await query.order('placed_at', ascending: false).limit(limit);
    return rows.map(Order.fromJson).toList();
  }

  Future<Order> fetchOrder(String id) async {
    final row = await _client.from(SupabaseTables.orders).select(_orderSelect).eq('id', id).single();
    return Order.fromJson(row);
  }

  /// Places the order through the `place_order` database function, which
  /// recomputes prices/coupon/delivery fee server-side, checks and reserves
  /// stock, creates the order, items and a *pending* payment atomically, and
  /// clears the cart. COD is collected on delivery; UPI is verified by admin.
  Future<Order> placeOrder({
    required String shippingAddressId,
    required String? shippingMethodId,
    required PaymentMethod paymentMethod,
    String? couponCode,
    String? upiTransactionRef,
  }) async {
    final row = await _client.rpc('place_order', params: {
      'p_shipping_address_id': shippingAddressId,
      'p_shipping_method_id': shippingMethodId,
      'p_coupon_code': (couponCode == null || couponCode.trim().isEmpty) ? null : couponCode.trim(),
      'p_payment_provider': paymentMethod.dbValue,
      'p_payment_transaction_ref': upiTransactionRef,
    });
    final orderId = (row as Map<String, dynamic>)['id'] as String;
    return fetchOrder(orderId);
  }

  Future<void> updateStatus(String orderId, OrderStatus status) async {
    await _client.from(SupabaseTables.orders).update({'status': status.name}).eq('id', orderId);
  }
}

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  return OrderRepository(SupabaseConfig.client);
});
