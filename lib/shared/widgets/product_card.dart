import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../models/product.dart';
import 'share_product.dart';
import 'shop_widgets.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.isWishlisted = false,
    this.onWishlistToggle,
  });

  final Product product;
  final VoidCallback onTap;
  final bool isWishlisted;
  final VoidCallback? onWishlistToggle;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ProductImage(url: product.primaryImageUrl),
                  if (product.isFeatured)
                    const Positioned(
                      top: 8,
                      left: 0,
                      child: _Ribbon(label: 'Bestseller'),
                    ),
                  if (onWishlistToggle != null)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.white,
                        shape: const CircleBorder(),
                        elevation: 1,
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onWishlistToggle,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              isWishlisted ? Icons.favorite : Icons.favorite_border,
                              color: isWishlisted ? AppColors.primary : AppColors.textSecondary,
                              size: 18,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: onWishlistToggle != null ? 44 : 6,
                    right: 6,
                    child: ShareIconButton(product: product),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (product.brand != null)
                    Text(
                      product.brand!.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                    ),
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, height: 1.25),
                  ),
                  const SizedBox(height: 6),
                  PriceRow(product: product),
                  const SizedBox(height: 6),
                  RatingPill(rating: product.ratingAvg, count: product.ratingCount, compact: true),
                  const SizedBox(height: 6),
                  const TagChip(label: 'Cash on Delivery', icon: Icons.payments_outlined),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ribbon extends StatelessWidget {
  const _Ribbon({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: const BoxDecoration(
        color: AppColors.secondary,
        borderRadius: BorderRadius.only(topRight: Radius.circular(4), bottomRight: Radius.circular(4)),
      ),
      child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }
}

/// Network product image with a neutral placeholder; shared by cards, cart
/// and checkout so missing images look the same everywhere.
class ProductImage extends StatelessWidget {
  const ProductImage({super.key, this.url, this.fit = BoxFit.cover});
  final String? url;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return Container(
        color: const Color(0xFFF1F1F3),
        child: const Icon(Icons.image_outlined, color: AppColors.textSecondary),
      );
    }
    // Download and decode the image at the size it is shown, not its full
    // resolution: smaller files, less memory, smoother scrolling on phones.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = imageWidthBucket(constraints.maxWidth * MediaQuery.devicePixelRatioOf(context));
        return CachedNetworkImage(
          imageUrl: optimizedImageUrl(url!, width),
          memCacheWidth: width,
          fit: fit,
          fadeInDuration: const Duration(milliseconds: 150),
          placeholder: (context, _) => Container(color: const Color(0xFFF1F1F3)),
          errorWidget: (context, _, _) => Container(
            color: const Color(0xFFF1F1F3),
            child: const Icon(Icons.broken_image_outlined, color: AppColors.textSecondary),
          ),
        );
      },
    );
  }
}

/// Rounds a pixel width up to a few fixed sizes, so the same image shown in
/// slightly different places reuses one download and one cache entry.
int imageWidthBucket(double pixels) {
  if (!pixels.isFinite || pixels <= 0) return 800;
  for (final b in const [200, 400, 600, 800, 1200]) {
    if (pixels <= b) return b;
  }
  return 1600;
}

/// Asks image CDNs for a resized, modern-format (WebP/AVIF) version.
/// Unsplash does this through URL parameters; other URLs are returned as-is.
String optimizedImageUrl(String url, int width) {
  final uri = Uri.tryParse(url);
  if (uri == null || uri.host != 'images.unsplash.com') return url;
  return uri.replace(queryParameters: {
    ...uri.queryParameters,
    'w': '$width',
    'q': '75',
    'auto': 'format',
  }).toString();
}
