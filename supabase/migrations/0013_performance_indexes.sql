-- Performance: indexes for the storefront's most common queries, and RLS
-- policies that evaluate auth.uid() / is_admin() once per query instead of
-- once per row (Supabase's recommended "(select ...)" pattern). Behaviour and
-- permissions are unchanged. Safe to run more than once.

-- Home "Bestsellers"/listing: active products, newest first.
create index if not exists idx_products_active_created
  on products (created_at desc) where is_active;

-- Home "Deals of the Day": featured active products, newest first.
create index if not exists idx_products_featured_created
  on products (created_at desc) where is_active and is_featured;

-- Category pages / similar products: newest first within a category.
create index if not exists idx_products_category_created
  on products (category_id, created_at desc) where is_active;

-- Search box (name ILIKE '%text%') uses a trigram index instead of scanning
-- every product.
create extension if not exists pg_trgm with schema extensions;
create index if not exists idx_products_name_trgm
  on products using gin (name extensions.gin_trgm_ops);

-- Product photos in display order.
create index if not exists idx_product_images_product_sort
  on product_images (product_id, sort_order);

-- "My Orders", newest first.
create index if not exists idx_orders_user_created
  on orders (user_id, created_at desc);

-- Approved reviews on a product page, newest first.
create index if not exists idx_reviews_product_created
  on reviews (product_id, created_at desc) where is_approved;

-- RLS: same rules, evaluated once per query.
alter policy "categories_public_read" on categories using (is_active or (select is_admin()));
alter policy "brands_public_read" on brands using (is_active or (select is_admin()));
alter policy "products_public_read" on products using (is_active or (select is_admin()));
alter policy "cart_owner_select" on cart using (user_id = (select auth.uid()) or (select is_admin()));
alter policy "cart_owner_insert" on cart with check (user_id = (select auth.uid()));
alter policy "cart_owner_update" on cart using (user_id = (select auth.uid()));
alter policy "cart_owner_delete" on cart using (user_id = (select auth.uid()));
alter policy "wishlist_owner_select" on wishlist using (user_id = (select auth.uid()) or (select is_admin()));
alter policy "wishlist_owner_insert" on wishlist with check (user_id = (select auth.uid()));
alter policy "wishlist_owner_delete" on wishlist using (user_id = (select auth.uid()));
alter policy "addresses_owner_select" on addresses using (user_id = (select auth.uid()) or (select is_admin()));
alter policy "orders_owner_select" on orders using (user_id = (select auth.uid()) or (select is_admin()));

analyze products;
analyze product_images;
