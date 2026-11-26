import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/widgets/state_views.dart';
import '../../../../../shared/widgets/product_card.dart';
import '../../../home/presentation/providers/home_providers.dart';
import '../../../home/presentation/screens/home_screen.dart' show productGridDelegate;
import '../../../wishlist/presentation/providers/wishlist_providers.dart';
import '../providers/search_providers.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key, this.categoryId});

  final String? categoryId;

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final current = ref.read(searchQueryProvider);
      _controller.text = current.text ?? '';
      if (widget.categoryId != null) {
        ref.read(searchQueryProvider.notifier).state = SearchQuery(categoryId: widget.categoryId);
        _controller.clear();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setQuery({String? text, String? categoryId}) {
    ref.read(searchQueryProvider.notifier).state = SearchQuery(text: text, categoryId: categoryId);
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final results = ref.watch(searchResultsProvider);
    final wishlisted = ref.watch(wishlistedProductIdsProvider);
    final categories = ref.watch(categoriesProvider).value ?? [];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        flexibleSpace: Container(decoration: const BoxDecoration(gradient: AppColors.headerGradient)),
        titleSpacing: 12,
        automaticallyImplyLeading: context.canPop(),
        title: TextField(
          controller: _controller,
          autofocus: widget.categoryId == null,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search for products, brands and more',
            prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
            suffixIcon: _controller.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, color: AppColors.textSecondary),
                    onPressed: () {
                      _controller.clear();
                      _setQuery(categoryId: query.categoryId);
                    },
                  ),
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
          ),
          onChanged: (_) => setState(() {}),
          onSubmitted: (v) => _setQuery(text: v, categoryId: query.categoryId),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Container(
            color: AppColors.surface,
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              children: [
                _FilterChip(label: 'All', selected: query.categoryId == null, onTap: () => _setQuery(text: query.text)),
                for (final c in categories)
                  _FilterChip(
                    label: c.name,
                    selected: query.categoryId == c.id,
                    onTap: () => _setQuery(text: query.text, categoryId: c.id),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: results.when(
        data: (products) => products.isEmpty
            ? const EmptyView(message: 'No products found. Try another search.', icon: Icons.search_off)
            : CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                      child: Text(
                        '${products.length} product${products.length == 1 ? '' : 's'}${(query.text ?? '').isNotEmpty ? ' for "${query.text}"' : ''}',
                        style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 24),
                    sliver: SliverGrid(
                      gridDelegate: productGridDelegate,
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final p = products[i];
                          return ProductCard(
                            product: p,
                            onTap: () => context.push('/product/${p.id}'),
                            isWishlisted: wishlisted.contains(p.id),
                            onWishlistToggle: () => ref.read(wishlistControllerProvider.notifier).toggle(p.id),
                          );
                        },
                        childCount: products.length,
                      ),
                    ),
                  ),
                ],
              ),
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: 'Something went wrong', onRetry: () => ref.invalidate(searchResultsProvider)),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.primaryLight : AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? AppColors.primary : AppColors.border),
          ),
          child: Text(
            label,
            style: TextStyle(fontSize: 13, color: selected ? AppColors.primary : AppColors.textPrimary, fontWeight: FontWeight.w500),
          ),
        ),
      ),
    );
  }
}
