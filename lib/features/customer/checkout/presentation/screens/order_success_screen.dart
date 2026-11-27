import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../shared/models/order.dart';
import '../../../../../shared/models/payment.dart';
import '../../../../../shared/repositories/order_repository.dart';
import '../../../../../shared/widgets/shop_widgets.dart';
import '../../../orders/presentation/providers/orders_providers.dart';

class OrderSuccessScreen extends ConsumerWidget {
  const OrderSuccessScreen({super.key, this.orderId});

  final String? orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = orderId == null ? null : ref.watch(orderDetailProvider(orderId!)).value;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.elasticOut,
                    builder: (context, v, child) => Transform.scale(scale: v, child: child),
                    child: Container(
                      height: 96,
                      width: 96,
                      decoration: const BoxDecoration(color: AppColors.offer, shape: BoxShape.circle),
                      child: const Icon(Icons.check_rounded, color: Colors.white, size: 60),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Order placed!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800), textAlign: TextAlign.center),
                const SizedBox(height: 6),
                const Text(
                  'Thank you for shopping with Tanzishkhan Brands. We will notify you when it ships.',
                  style: TextStyle(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (order != null) _OrderCard(order: order),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => order == null ? context.go('/orders') : context.go('/orders/${order.id}'),
                  child: const Text('View Order'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => context.go('/home'), child: const Text('Continue Shopping')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final payment = order.payments.isEmpty ? null : order.payments.first;
    final isCod = payment?.provider == PaymentMethod.cod.dbValue;
    return SectionCard(
      child: Column(
        children: [
          _row('Order number', order.orderNumber, bold: true),
          _row('Items', '${order.items.fold<int>(0, (s, i) => s + i.quantity)}'),
          _row('Order total', formatCurrency(order.total), bold: true),
          if (payment != null) _row('Payment', PaymentMethod.labelFor(payment.provider)),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isCod ? AppColors.offerLight : const Color(0xFFFFF6E5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(isCod ? Icons.payments_outlined : Icons.hourglass_top_rounded, color: isCod ? AppColors.offer : AppColors.warning),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isCod
                        ? 'Keep ${formatCurrency(order.total)} ready. Pay in cash or UPI when your order arrives.'
                        : payment?.status == PaymentStatus.paid
                            ? 'Payment received.'
                            : 'We are verifying your UPI payment. Your order is confirmed once it is verified.',
                    style: TextStyle(fontWeight: FontWeight.w600, color: isCod ? AppColors.offer : const Color(0xFF9A6200)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.w500)),
        ],
      ),
    );
  }
}
