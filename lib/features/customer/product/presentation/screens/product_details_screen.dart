import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/state_views.dart';
import '../../../../../shared/models/product.dart';
import '../../../../../shared/repositories/storefront_repository.dart';
import '../../../../../shared/widgets/product_card.dart';
import '../../../../../shared/widgets/share_product.dart';
import '../../../../../shared/widgets/shop_widgets.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';

class ProductDetailsScreen extends ConsumerStatefulWidget {
  const ProductDetailsScreen({super.key, required this.productId});

  final String productId;

  @override
  ConsumerState<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends ConsumerState<ProductDetailsScreen> {
  final _pageController = PageController();
  int _imageIndex = 0;
  bool _busy = false;

  /// Selected value per variant attribute, e.g. {Size: 38, Color: black}.
  final Map<String, String> _selected = {};

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Attribute name -> distinct values, in first-seen order.
  Map<String, List<String>> _options(List<ProductVariant> variants) {
    final result = <String, List<String>>{};
    for (final v in variants) {
      v.attributes.forEach((key, value) {
        final list = result.putIfAbsent(key, () => []);
        final s = '$value';
        if (!list.contains(s)) list.add(s);
      });
    }
    return result;
  }

  ProductVariant? _match(List<ProductVariant> variants) {
    for (final v in variants) {
      if (v.attributes.length == _selected.length && v.attributes.entries.every((e) => _selected[e.key] == '${e.value}')) {
        return v;
      }
    }
    return null;
  }

  Future<void> _addToCart(Product product, List<ProductVariant> variants, {required bool buyNow}) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    Map<String, dynamic> variant = const {};
    if (variants.isNotEmpty) {
      final options = _options(variants);
      final missing = options.keys.where((k) => !_selected.containsKey(k)).toList();
      if (missing.isNotEmpty) {
        messenger.showSnackBar(SnackBar(content: Text('Please select ${missing.join(' and ')}')));
        return;
      }
      final match = _match(variants);
      if (match == null || !match.inStock) {
        messenger.showSnackBar(const SnackBar(content: Text('This option is out of stock')));
        return;
      }
      variant = match.attributes;
    }

    setState(() => _busy = true);
    try {
      await ref.read(cartControllerProvider.notifier).add(product.id, variant: variant);
      if (buyNow) {
        router.push('/checkout');
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: const Text('Added to cart'),
            action: SnackBarAction(label: 'GO TO CART', onPressed: () => router.go('/cart')),
          ),
        );
      }
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not add to cart. Please try again.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(productProvider(widget.productId));
    final variants = ref.watch(productVariantsProvider(widget.productId)).value ?? const <ProductVariant>[];

    return Scaffold(
      body: productAsync.when(
        data: (product) => _buildBody(context, product, variants),
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: 'Could not load product', onRetry: () => ref.invalidate(productProvider(widget.productId))),
      ),
      bottomNavigationBar: productAsync.maybeWhen(
        data: (product) => Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, -2))],
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _addToCart(product, variants, buyNow: false),
                      icon: const Icon(Icons.shopping_cart_outlined, size: 20),
                      label: const Text('Add to Cart', style: TextStyle(fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary, width: 1.3),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _busy ? null : () => _addToCart(product, variants, buyNow: true),
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.bolt_rounded, size: 22),
                      label: const Text('Buy Now', style: TextStyle(fontWeight: FontWeight.bold)),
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

  Widget _buildBody(BuildContext context, Product product, List<ProductVariant> variants) {
    final wishlisted = ref.watch(wishlistedProductIdsProvider).contains(product.id);
    final similar = ref.watch(similarProductsProvider(product));
    final shipping = ref.watch(shippingMethodsProvider).value ?? const <ShippingMethod>[];
    final cartCount = ref.watch(cartItemCountProvider);
    final images = product.images;
    final options = _options(variants);
    final match = variants.isEmpty ? null : _match(variants);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          foregroundColor: AppColors.textPrimary,
          title: Text(product.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
          actions: [
            IconButton(
              tooltip: 'Share',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => showShareProductSheet(context, product),
            ),
            IconButton(
              icon: Icon(wishlisted ? Icons.favorite : Icons.favorite_border, color: wishlisted ? AppColors.primary : null),
              onPressed: () => ref.read(wishlistControllerProvider.notifier).toggle(product.id),
            ),
            IconButton(
              icon: Badge(label: Text('$cartCount'), isLabelVisible: cartCount > 0, child: const Icon(Icons.shopping_cart_outlined)),
              onPressed: () => context.go('/cart'),
            ),
          ],
        ),
        SliverToBoxAdapter(
          child: Container(
            color: AppColors.surface,
            child: Column(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) => SizedBox(
                    height: constraints.maxWidth.clamp(0, 460).toDouble(),
                    child: images.isEmpty
                        ? const ProductImage(url: null)
                        : PageView.builder(
                            controller: _pageController,
                            itemCount: images.length,
                            onPageChanged: (i) => setState(() => _imageIndex = i),
                            itemBuilder: (context, i) => ProductImage(url: images[i].imageUrl, fit: BoxFit.contain),
                          ),
                  ),
                ),
                if (images.length > 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        images.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _imageIndex ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _imageIndex ? AppColors.primary : AppColors.border,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Container(
            color: AppColors.surface,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (product.brand != null)
                  Text(product.brand!.name, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(product.name, style: const TextStyle(fontSize: 18, height: 1.3)),
                const SizedBox(height: 10),
                RatingPill(rating: product.ratingAvg, count: product.ratingCount),
                const SizedBox(height: 14),
                if (product.isOnSale)
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4)),
                    child: const Text('Limited time deal', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                PriceRow(product: product, large: true),
                const SizedBox(height: 4),
                const Text('Inclusive of all taxes', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                if (product.isOnSale) ...[
                  const SizedBox(height: 4),
                  Text(
                    'You save ${formatCurrency(product.compareAtPrice! - product.price)}',
                    style: const TextStyle(color: AppColors.offer, fontWeight: FontWeight.w600),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => shareProductOnWhatsApp(context, product),
                        icon: const Icon(Icons.chat_rounded, color: Color(0xFF25D366), size: 20),
                        label: const Text('Share on WhatsApp'),
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () => showShareProductSheet(context, product),
                      icon: const Icon(Icons.share_outlined, size: 20),
                      label: const Text('Share'),
                      style: OutlinedButton.styleFrom(minimumSize: const Size(110, 44)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (options.isNotEmpty)
          SliverToBoxAdapter(
            child: _sectionBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final entry in options.entries) ...[
                    Text(
                      _selected[entry.key] == null ? 'Select ${entry.key}' : '${entry.key}: ${_selected[entry.key]}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final value in entry.value)
                          _OptionChip(
                            label: value,
                            selected: _selected[entry.key] == value,
                            onTap: () => setState(() => _selected[entry.key] = value),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_selected.length == options.length)
                    Text(
                      match == null || !match.inStock
                          ? 'Out of stock in this option'
                          : match.quantity <= 5
                              ? 'Hurry, only ${match.quantity} left!'
                              : 'In stock',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: match == null || !match.inStock
                            ? AppColors.error
                            : match.quantity <= 5
                                ? AppColors.warning
                                : AppColors.offer,
                      ),
                    ),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: _sectionBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Delivery & Services', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 12),
                for (final m in shipping)
                  _serviceRow(
                    Icons.local_shipping_outlined,
                    '${m.name}: ${formatCurrency(m.price)}',
                    'Get it by ${formatShortDay(m.latest)}',
                  ),
                _serviceRow(Icons.payments_outlined, 'Cash on Delivery available', 'Pay when your order arrives'),
                _serviceRow(Icons.qr_code_2_rounded, 'Pay with UPI', 'Use any UPI app at checkout'),
                _serviceRow(Icons.verified_user_outlined, 'Secure checkout', 'Prices and stock are verified when you order'),
              ],
            ),
          ),
        ),
        if (product.description != null && product.description!.trim().isNotEmpty)
          SliverToBoxAdapter(
            child: _sectionBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Product Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  const SizedBox(height: 8),
                  Text(product.description!, style: const TextStyle(color: Color(0xFF4A4A4F), height: 1.55)),
                  if (product.category != null) ...[
                    const SizedBox(height: 12),
                    Text('Category: ${product.category!.name}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: similar.maybeWhen(
            data: (list) => list.isEmpty
                ? const SizedBox.shrink()
                : _sectionBox(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text('Similar Products', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 340,
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            scrollDirection: Axis.horizontal,
                            itemCount: list.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 8),
                            itemBuilder: (context, i) => SizedBox(
                              width: 170,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  border: Border.all(color: AppColors.border),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: ProductCard(product: list[i], onTap: () => context.pushReplacement('/product/${list[i].id}')),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            orElse: () => const SizedBox.shrink(),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  Widget _sectionBox({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) {
    return Container(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 10),
      padding: padding,
      child: child,
    );
  }

  Widget _serviceRow(IconData icon, String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: AppColors.primaryLight, borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text(subtitle, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        constraints: const BoxConstraints(minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryLight : AppColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? AppColors.primary : AppColors.border, width: selected ? 1.6 : 1),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w600, color: selected ? AppColors.primary : AppColors.textPrimary),
        ),
      ),
    );
  }
}
