import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../models/product.dart';

/// Green rating pill ("4.3 ★") with an optional review count beside it.
class RatingPill extends StatelessWidget {
  const RatingPill({super.key, required this.rating, this.count, this.compact = false});

  final num rating;
  final int? count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (rating <= 0) {
      return Text('New arrival', style: TextStyle(fontSize: compact ? 11 : 12, color: AppColors.textSecondary));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 5 : 7, vertical: 2),
          decoration: BoxDecoration(color: AppColors.offer, borderRadius: BorderRadius.circular(4)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                rating.toStringAsFixed(1),
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: compact ? 11 : 13),
              ),
              const SizedBox(width: 2),
              Icon(Icons.star_rounded, color: Colors.white, size: compact ? 11 : 14),
            ],
          ),
        ),
        if (count != null && count! > 0) ...[
          const SizedBox(width: 6),
          Text(
            compactCount(count!),
            style: TextStyle(fontSize: compact ? 11 : 13, color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }
}

/// Price + struck-through MRP + green "% off", in one row.
class PriceRow extends StatelessWidget {
  const PriceRow({super.key, required this.product, this.large = false});

  final Product product;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 6,
      children: [
        Text(
          formatCurrency(product.price),
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: large ? 26 : 15, color: AppColors.textPrimary),
        ),
        if (product.isOnSale) ...[
          Padding(
            padding: EdgeInsets.only(bottom: large ? 4 : 1),
            child: Text(
              formatCurrency(product.compareAtPrice!),
              style: TextStyle(
                fontSize: large ? 15 : 11,
                color: AppColors.textSecondary,
                decoration: TextDecoration.lineThrough,
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(bottom: large ? 4 : 1),
            child: Text(
              '${product.discountPercent}% off',
              style: TextStyle(fontSize: large ? 15 : 11, color: AppColors.offer, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ],
    );
  }
}

/// Small rounded tag, e.g. "Cash on Delivery" or "Bestseller".
class TagChip extends StatelessWidget {
  const TagChip({super.key, required this.label, this.icon, this.color = AppColors.offer, this.background});

  final String label;
  final IconData? icon;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 11, color: color), const SizedBox(width: 3)],
          Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// White rounded section card used on product, cart and checkout pages.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.child, this.title, this.trailing, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final String? title;
  final Widget? trailing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: padding,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Row(
              children: [
                Expanded(child: Text(title!, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

/// "Price Details" breakdown used by cart and checkout.
class PriceDetails extends StatelessWidget {
  const PriceDetails({
    super.key,
    required this.itemCount,
    required this.mrpTotal,
    required this.subtotal,
    this.couponDiscount = 0,
    this.deliveryFee,
  });

  final int itemCount;
  final num mrpTotal;
  final num subtotal;
  final num couponDiscount;

  /// Null means "chosen at checkout".
  final num? deliveryFee;

  num get total => subtotal - couponDiscount + (deliveryFee ?? 0);
  num get savings => (mrpTotal - subtotal) + couponDiscount;

  @override
  Widget build(BuildContext context) {
    final mrpDiscount = mrpTotal - subtotal;
    return SectionCard(
      title: 'Price Details ($itemCount item${itemCount == 1 ? '' : 's'})',
      child: Column(
        children: [
          _row('Total MRP', formatCurrency(mrpTotal)),
          if (mrpDiscount > 0) _row('Discount on MRP', '-${formatCurrency(mrpDiscount)}', color: AppColors.offer),
          if (couponDiscount > 0) _row('Coupon discount', '-${formatCurrency(couponDiscount)}', color: AppColors.offer),
          _row('Delivery fee', deliveryFee == null ? 'Calculated at checkout' : formatCurrency(deliveryFee!),
              color: deliveryFee == null ? AppColors.textSecondary : null),
          const Divider(height: 24),
          _row(deliveryFee == null ? 'Subtotal' : 'Order Total', formatCurrency(total), bold: true),
          if (savings > 0) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
              decoration: BoxDecoration(color: AppColors.offerLight, borderRadius: BorderRadius.circular(8)),
              child: Text(
                'You save ${formatCurrency(savings)} on this order',
                style: const TextStyle(color: AppColors.offer, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false, Color? color}) {
    final style = TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, fontSize: bold ? 16 : 14);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: style.copyWith(color: bold ? AppColors.textPrimary : AppColors.textSecondary)),
          Text(value, style: style.copyWith(color: color)),
        ],
      ),
    );
  }
}
