import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/state_views.dart';
import '../../../../../shared/models/cart_item.dart';
import '../../../../../shared/widgets/product_card.dart';
import '../../../../../shared/widgets/shop_widgets.dart';
import '../providers/cart_providers.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartAsync = ref.watch(cartControllerProvider);
    final subtotal = ref.watch(cartSubtotalProvider);
    final mrpTotal = ref.watch(cartMrpTotalProvider);
    final count = ref.watch(cartItemCountProvider);

    return Scaffold(
      appBar: AppBar(title: Text(count == 0 ? 'My Cart' : 'My Cart ($count)')),
      body: cartAsync.when(
        data: (items) => items.isEmpty
            ? _EmptyCart(onShop: () => context.go('/home'))
            : ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                children: [
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppColors.offerLight, borderRadius: BorderRadius.circular(12)),
                    child: const Row(
                      children: [
                        Icon(Icons.payments_outlined, color: AppColors.offer),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Cash on Delivery available on this order',
                            style: TextStyle(color: AppColors.offer, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final item in items) _CartTile(item: item),
                  const SizedBox(height: 4),
                  PriceDetails(itemCount: count, mrpTotal: mrpTotal, subtotal: subtotal),
                  const _SafetyNote(),
                ],
              ),
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: 'Could not load your cart', onRetry: () => ref.invalidate(cartControllerProvider)),
      ),
      bottomNavigationBar: cartAsync.maybeWhen(
        data: (items) => items.isEmpty
            ? null
            : Container(
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, -2))],
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(formatCurrency(subtotal), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                              if (mrpTotal > subtotal)
                                Text(
                                  'You save ${formatCurrency(mrpTotal - subtotal)}',
                                  style: const TextStyle(color: AppColors.offer, fontSize: 12, fontWeight: FontWeight.w600),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 180,
                          child: ElevatedButton(
                            onPressed: () => context.push('/checkout'),
                            child: const Text('Place Order', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        orElse: () => null,
      ),
    );
  }
}

class _CartTile extends ConsumerWidget {
  const _CartTile({required this.item});

  final CartItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = item.product;
    final controller = ref.read(cartControllerProvider.notifier);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
      child: Column(
        children: [
          InkWell(
            onTap: () => context.push('/product/${item.productId}'),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(width: 90, height: 90, child: ProductImage(url: product?.primaryImageUrl)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (product?.brand != null)
                        Text(product!.brand!.name, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                      Text(product?.name ?? 'Product', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                      if (item.variantAttributes.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final e in item.variantAttributes.entries)
                              TagChip(label: '${e.key}: ${e.value}', color: AppColors.textPrimary, background: const Color(0xFFF1F1F3)),
                          ],
                        ),
                      ],
                      const SizedBox(height: 6),
                      if (product != null) PriceRow(product: product),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 20),
          Row(
            children: [
              Container(
                decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                child: Row(
                  children: [
                    _StepperButton(
                      icon: item.quantity == 1 ? Icons.delete_outline : Icons.remove,
                      onTap: () => controller.updateQuantity(item.id, item.quantity - 1),
                    ),
                    SizedBox(
                      width: 36,
                      child: Center(child: Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.bold))),
                    ),
                    _StepperButton(icon: Icons.add, onTap: () => controller.updateQuantity(item.id, item.quantity + 1)),
                  ],
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => controller.remove(item.id),
                icon: const Icon(Icons.close, size: 16, color: AppColors.textSecondary),
                label: const Text('Remove', style: TextStyle(color: AppColors.textSecondary)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(padding: const EdgeInsets.all(8), child: Icon(icon, size: 18, color: AppColors.primary)),
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.onShop});
  final VoidCallback onShop;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: const BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
              child: const Icon(Icons.shopping_cart_outlined, size: 56, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
            const Text('Your cart is empty', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('Add items you love and they will show up here.', style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 20),
            SizedBox(width: 200, child: ElevatedButton(onPressed: onShop, child: const Text('Start Shopping'))),
          ],
        ),
      ),
    );
  }
}

class _SafetyNote extends StatelessWidget {
  const _SafetyNote();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          Icon(Icons.verified_user_outlined, color: AppColors.textSecondary, size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Prices and stock are checked again when you place the order.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
