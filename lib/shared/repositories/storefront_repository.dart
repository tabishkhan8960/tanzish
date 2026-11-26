import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/supabase_config.dart';
import '../../core/constants/supabase_tables.dart';

/// A delivery option from the `shipping_methods` table (Standard, Express...).
class ShippingMethod {
  const ShippingMethod({
    required this.id,
    required this.name,
    this.description,
    required this.price,
    required this.minDays,
    required this.maxDays,
  });

  final String id;
  final String name;
  final String? description;
  final num price;
  final int minDays;
  final int maxDays;

  factory ShippingMethod.fromJson(Map<String, dynamic> json) => ShippingMethod(
        id: json['id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
        price: json['price'] as num,
        minDays: json['min_days'] as int,
        maxDays: json['max_days'] as int,
      );

  DateTime get earliest => DateTime.now().add(Duration(days: minDays));
  DateTime get latest => DateTime.now().add(Duration(days: maxDays));
}

/// One stock-tracked variant of a product, e.g. {Size: 38, Color: black} x 3.
class ProductVariant {
  const ProductVariant({required this.attributes, required this.quantity});

  final Map<String, dynamic> attributes;
  final int quantity;

  bool get inStock => quantity > 0;

  factory ProductVariant.fromJson(Map<String, dynamic> json) => ProductVariant(
        attributes: Map<String, dynamic>.from(json['variant_attributes'] as Map? ?? {}),
        quantity: json['quantity'] as int? ?? 0,
      );
}

class StorefrontRepository {
  StorefrontRepository(this._client);

  final SupabaseClient _client;

  Future<List<ShippingMethod>> fetchShippingMethods() async {
    final rows = await _client.from(SupabaseTables.shippingMethods).select().eq('is_active', true).order('sort_order');
    return rows.map(ShippingMethod.fromJson).toList();
  }

  /// Variants with at least one attribute. Rows with `{}` are base-product
  /// stock and don't produce a selector.
  Future<List<ProductVariant>> fetchVariants(String productId) async {
    final rows = await _client.from(SupabaseTables.inventory).select('variant_attributes, quantity').eq('product_id', productId);
    return rows.map(ProductVariant.fromJson).where((v) => v.attributes.isNotEmpty).toList();
  }

  Future<String?> fetchUpiId() async {
    final row = await _client.from(SupabaseTables.settings).select('value').eq('key', 'upi_id').maybeSingle();
    return row?['value'] as String?;
  }
}

final storefrontRepositoryProvider = Provider<StorefrontRepository>((ref) {
  return StorefrontRepository(SupabaseConfig.client);
});

final shippingMethodsProvider = FutureProvider<List<ShippingMethod>>((ref) {
  return ref.watch(storefrontRepositoryProvider).fetchShippingMethods();
});

final productVariantsProvider = FutureProvider.family<List<ProductVariant>, String>((ref, productId) {
  return ref.watch(storefrontRepositoryProvider).fetchVariants(productId);
});

final upiIdProvider = FutureProvider<String?>((ref) {
  return ref.watch(storefrontRepositoryProvider).fetchUpiId();
});
