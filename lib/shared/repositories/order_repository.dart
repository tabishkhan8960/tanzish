import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import '../../core/constants/supabase_tables.dart';
import '../models/order.dart';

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

  /// Marks a pending payment (typically a manual UPI submission) as paid
  /// after an admin has checked the UTR against their bank/UPI app, and
  /// bumps the order out of `pending` if it's still sitting there.
  Future<void> verifyPayment(String paymentId, String orderId) async {
    await _client.from(SupabaseTables.payments).update({
      'status': 'paid',
      'paid_at': DateTime.now().toIso8601String(),
    }).eq('id', paymentId);

    final order = await _client.from(SupabaseTables.orders).select('status').eq('id', orderId).single();
    if (order['status'] == 'pending') {
      await _client.from(SupabaseTables.orders).update({'status': 'confirmed'}).eq('id', orderId);
    }
  }

  Future<void> updateStatus(String orderId, OrderStatus status) async {
    await _client.from(SupabaseTables.orders).update({'status': status.name}).eq('id', orderId);
  }
}

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  return OrderRepository(SupabaseConfig.client);
});
