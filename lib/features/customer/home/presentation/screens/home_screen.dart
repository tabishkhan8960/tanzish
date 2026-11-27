import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/brand_logo.dart';
import '../../../../../core/widgets/state_views.dart';
import '../../../../../shared/models/product.dart';
import '../../../../../shared/widgets/product_card.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../checkout/presentation/providers/checkout_providers.dart';
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../providers/home_providers.dart';

/// Shared grid sizing so cards stay phone-sized on wide web windows too.
const productGridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
  maxCrossAxisExtent: 230,
  mainAxisExtent: 340,
  mainAxisSpacing: 8,
  crossAxisSpacing: 8,
);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final featured = ref.watch(featuredProductsProvider);
    final trending = ref.watch(trendingProductsProvider);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(categoriesProvider);
          ref.invalidate(featuredProductsProvider);
          ref.invalidate(trendingProductsProvider);
        },
        child: CustomScrollView(
          slivers: [
            const _HomeHeader(),
            const SliverToBoxAdapter(child: _CategoryStrip()),
            const SliverToBoxAdapter(child: _PromoCarousel()),
            const SliverToBoxAdapter(child: _TrustStrip()),
            SliverToBoxAdapter(
              child: trending.maybeWhen(
                data: (list) {
                  final deals = list.where((p) => p.isOnSale).toList()
                    ..sort((a, b) => (b.discountPercent ?? 0).compareTo(a.discountPercent ?? 0));
                  return deals.isEmpty ? const SizedBox.shrink() : _DealsOfTheDay(products: deals.take(10).toList());
                },
                orElse: () => const SizedBox.shrink(),
              ),
            ),
            SliverToBoxAdapter(
              child: featured.maybeWhen(
                data: (list) => list.isEmpty
                    ? const SizedBox.shrink()
                    : _HorizontalProducts(title: 'Bestsellers', subtitle: 'Most loved by shoppers', products: list),
                orElse: () => const SizedBox.shrink(),
              ),
            ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 20, 12, 10),
                child: Text('Products For You', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ),
            trending.when(
              data: (list) => list.isEmpty
                  ? const SliverToBoxAdapter(child: EmptyView(message: 'No products yet, check back soon'))
                  : SliverPadding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                      sliver: SliverGrid(
                        gridDelegate: productGridDelegate,
                        delegate: SliverChildBuilderDelegate(
                          (context, i) => _GridCard(product: list[i]),
                          childCount: list.length,
                        ),
                      ),
                    ),
              loading: () => const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(32), child: LoadingView())),
              error: (e, _) => SliverToBoxAdapter(
                child: ErrorView(message: 'Could not load products', onRetry: () => ref.invalidate(trendingProductsProvider)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridCard extends ConsumerWidget {
  const _GridCard({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wishlisted = ref.watch(wishlistedProductIdsProvider).contains(product.id);
    return ProductCard(
      product: product,
      onTap: () => context.push('/product/${product.id}'),
      isWishlisted: wishlisted,
      onWishlistToggle: () => ref.read(wishlistControllerProvider.notifier).toggle(product.id),
    );
  }
}

// ---------------------------------------------------------------------------
// Header: brand row, search bar, deliver-to strip
// ---------------------------------------------------------------------------

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartCount = ref.watch(cartItemCountProvider);
    final addresses = ref.watch(addressesProvider).value ?? [];
    final address = addresses.isEmpty ? null : addresses.first;

    return SliverAppBar(
      pinned: true,
      floating: true,
      automaticallyImplyLeading: false,
      backgroundColor: AppColors.primary,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      toolbarHeight: 56,
      titleSpacing: 12,
      flexibleSpace: Container(decoration: const BoxDecoration(gradient: AppColors.headerGradient)),
      title: const Row(
        children: [
          BrandLogo.markLight(height: 30),
          SizedBox(width: 8),
          Text('TANZISHKHAN', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 18, letterSpacing: 2)),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.notifications_none_rounded, color: Colors.white),
          onPressed: () => context.push('/notifications'),
        ),
        IconButton(
          icon: Badge(
            label: Text('$cartCount'),
            isLabelVisible: cartCount > 0,
            backgroundColor: AppColors.rating,
            textColor: AppColors.textPrimary,
            child: const Icon(Icons.shopping_cart_outlined, color: Colors.white),
          ),
          onPressed: () => context.go('/cart'),
        ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(96),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => context.go('/search'),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                    child: Row(
                      children: [
                        Icon(Icons.search, color: AppColors.textSecondary),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text('Search for products, brands and more', style: TextStyle(color: AppColors.textSecondary)),
                        ),
                        Icon(Icons.qr_code_scanner_rounded, color: AppColors.textSecondary, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            InkWell(
              onTap: () => context.push('/addresses'),
              child: Container(
                width: double.infinity,
                color: Colors.black.withValues(alpha: 0.12),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_outlined, color: Colors.white, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        address == null ? 'Add a delivery address' : 'Deliver to ${address.fullName} · ${address.city}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Category circles
// ---------------------------------------------------------------------------

class _CategoryStrip extends ConsumerWidget {
  const _CategoryStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    return Container(
      color: AppColors.surface,
      height: 112,
      child: categories.when(
        data: (list) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
          scrollDirection: Axis.horizontal,
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (context, i) {
            final c = list[i];
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push('/search?categoryId=${c.id}'),
              child: SizedBox(
                width: 68,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.35), width: 1.5),
                      ),
                      child: CircleAvatar(
                        radius: 28,
                        backgroundColor: AppColors.primaryLight,
                        backgroundImage: c.imageUrl != null ? CachedNetworkImageProvider(optimizedImageUrl(c.imageUrl!, 200), maxWidth: 200) : null,
                        child: c.imageUrl == null ? const Icon(Icons.category_outlined, color: AppColors.primary) : null,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => const Center(child: Text('Could not load categories')),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Auto-sliding promo banners
// ---------------------------------------------------------------------------

class _Promo {
  const _Promo(this.title, this.subtitle, this.cta, this.icon, this.colors);
  final String title;
  final String subtitle;
  final String cta;
  final IconData icon;
  final List<Color> colors;
}

const _promos = [
  _Promo('Mega Savings Week', 'Top brands at their lowest prices', 'Shop Deals', Icons.local_offer_rounded,
      [Color(0xFF7B2FF7), Color(0xFFF107A3)]),
  _Promo('Pay on Delivery', 'Cash on Delivery on every order', 'Start Shopping', Icons.payments_rounded,
      [Color(0xFF0F9D58), Color(0xFF0B7A6E)]),
  _Promo('Express Delivery', 'Get it in 1-2 days at checkout', 'Explore', Icons.local_shipping_rounded,
      [Color(0xFFFF8A00), Color(0xFFE52E71)]),
];

class _PromoCarousel extends StatefulWidget {
  const _PromoCarousel();

  @override
  State<_PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<_PromoCarousel> {
  final _controller = PageController(viewportFraction: 0.92);
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_controller.hasClients) return;
      final next = (_page + 1) % _promos.length;
      _controller.animateToPage(next, duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          SizedBox(
            height: 150,
            child: PageView.builder(
              controller: _controller,
              itemCount: _promos.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) {
                final p = _promos[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Material(
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.go('/search'),
                      child: Ink(
                        decoration: BoxDecoration(gradient: LinearGradient(colors: p.colors)),
                        child: Stack(
                          children: [
                            Positioned(
                              right: -18,
                              bottom: -18,
                              child: Icon(p.icon, size: 150, color: Colors.white.withValues(alpha: 0.18)),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(p.title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 4),
                                  Text(p.subtitle, style: const TextStyle(color: Colors.white, fontSize: 14)),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                                    child: Text(p.cta, style: TextStyle(color: p.colors.last, fontWeight: FontWeight.bold, fontSize: 12)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              _promos.length,
              (i) => AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _page ? AppColors.primary : AppColors.border,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Trust strip
// ---------------------------------------------------------------------------

class _TrustStrip extends StatelessWidget {
  const _TrustStrip();

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.payments_outlined, 'Cash on\nDelivery'),
      (Icons.verified_user_outlined, 'Secure\nCheckout'),
      (Icons.local_shipping_outlined, 'Express\n1-2 Days'),
      (Icons.sell_outlined, 'Best\nPrices'),
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          for (final (icon, label) in items)
            Expanded(
              child: Column(
                children: [
                  Icon(icon, color: AppColors.primary, size: 24),
                  const SizedBox(height: 4),
                  Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Deals of the day (with countdown to midnight) + horizontal rails
// ---------------------------------------------------------------------------

class _DealsOfTheDay extends StatefulWidget {
  const _DealsOfTheDay({required this.products});
  final List<Product> products;

  @override
  State<_DealsOfTheDay> createState() => _DealsOfTheDayState();
}

class _DealsOfTheDayState extends State<_DealsOfTheDay> {
  late Timer _timer;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    setState(() => _left = midnight.difference(now));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final countdown = '${_two(_left.inHours)}h : ${_two(_left.inMinutes % 60)}m : ${_two(_left.inSeconds % 60)}s';
    return _HorizontalProducts(
      title: 'Deals of the Day',
      products: widget.products,
      background: const Color(0xFFFFF1F3),
      titleTrailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(6)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.timer_outlined, color: Colors.white, size: 14),
            const SizedBox(width: 4),
            Text(countdown, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()])),
          ],
        ),
      ),
    );
  }
}

class _HorizontalProducts extends StatelessWidget {
  const _HorizontalProducts({
    required this.title,
    required this.products,
    this.subtitle,
    this.titleTrailing,
    this.background = AppColors.surface,
  });

  final String title;
  final String? subtitle;
  final List<Product> products;
  final Widget? titleTrailing;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      color: background,
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      if (subtitle != null) Text(subtitle!, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
                ?titleTrailing,
                TextButton(onPressed: () => context.go('/search'), child: const Text('View all')),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 340,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => SizedBox(width: 170, child: _GridCard(product: products[i])),
            ),
          ),
        ],
      ),
    );
  }
}
