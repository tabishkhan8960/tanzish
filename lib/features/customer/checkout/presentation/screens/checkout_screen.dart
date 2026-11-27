import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/app_text_field.dart';
import '../../../../../core/widgets/state_views.dart';
import '../../../../../shared/models/address.dart';
import '../../../../../shared/repositories/coupon_repository.dart';
import '../../../../../shared/repositories/order_repository.dart';
import '../../../../../shared/repositories/storefront_repository.dart';
import '../../../../../shared/widgets/address_form_sheet.dart';
import '../../../../../shared/widgets/product_card.dart';
import '../../../../../shared/widgets/shop_widgets.dart';
import '../../../../auth/data/auth_repository.dart';
import '../../../../auth/presentation/providers/auth_providers.dart';
import '../../../cart/presentation/providers/cart_providers.dart';
import '../../../orders/presentation/providers/orders_providers.dart';
import '../providers/checkout_providers.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _couponController = TextEditingController();
  final _guestFormKey = GlobalKey<FormState>();
  final _upiFormKey = GlobalKey<FormState>();
  final _guestName = TextEditingController();
  final _guestPhone = TextEditingController();
  final _guestEmail = TextEditingController();
  final _utrController = TextEditingController();

  PaymentMethod _payment = PaymentMethod.cod;
  String? _shippingMethodId;
  bool _placing = false;
  String? _couponError;

  @override
  void dispose() {
    for (final c in [_couponController, _guestName, _guestPhone, _guestEmail, _utrController]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _applyCoupon() async {
    final code = _couponController.text.trim();
    if (code.isEmpty) return;
    setState(() => _couponError = null);
    final coupon = await ref.read(couponRepositoryProvider).findByCode(code);
    if (coupon == null || !coupon.isActive) {
      setState(() => _couponError = 'Invalid or expired coupon');
      return;
    }
    ref.read(appliedCouponProvider.notifier).state = coupon;
  }

  void _reveal(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.1);
  }

  /// Default delivery option: the cheapest active one.
  ShippingMethod? _cheapest(List<ShippingMethod> methods) => methods.isEmpty ? null : methods.reduce((a, b) => b.price < a.price ? b : a);

  void _toast(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _placeOrder(List<ShippingMethod> methods) async {
    final userId = ref.read(currentUserIdProvider);
    final addresses = ref.read(addressesProvider).value ?? [];
    final addressId = ref.read(selectedAddressIdProvider) ?? (addresses.isEmpty ? null : addresses.first.id);
    final items = ref.read(cartControllerProvider).value ?? [];
    final isGuest = ref.read(isGuestProvider);
    final shippingId = _shippingMethodId ?? _cheapest(methods)?.id;

    if (userId == null || items.isEmpty) return;
    if (isGuest && !(_guestFormKey.currentState?.validate() ?? false)) {
      _reveal(_guestFormKey);
      _toast('Please check your contact details.');
      return;
    }
    if (addressId == null) {
      _toast('Please add a delivery address.');
      return;
    }
    if (_payment == PaymentMethod.upi && !(_upiFormKey.currentState?.validate() ?? false)) {
      _reveal(_upiFormKey);
      _toast('Please enter the UPI transaction ID after paying.');
      return;
    }

    setState(() => _placing = true);
    try {
      if (isGuest) {
        await ref
            .read(authRepositoryProvider)
            .saveGuestDetails(userId: userId, fullName: _guestName.text.trim(), phone: _guestPhone.text.trim(), email: _guestEmail.text.trim());
      }
      final order = await ref
          .read(orderRepositoryProvider)
          .placeOrder(
            shippingAddressId: addressId,
            shippingMethodId: shippingId,
            paymentMethod: _payment,
            couponCode: ref.read(appliedCouponProvider)?.code,
            upiTransactionRef: _payment == PaymentMethod.upi ? _utrController.text.trim() : null,
          );
      ref.read(appliedCouponProvider.notifier).state = null;
      ref.invalidate(cartControllerProvider);
      ref.invalidate(myOrdersProvider);
      if (mounted) context.go('/checkout/success?orderId=${order.id}');
    } on PostgrestException catch (e) {
      // place_order raises readable messages: out of stock, invalid coupon...
      debugPrint('place_order failed: ${e.code} ${e.message}');
      if (mounted) _toast(e.message.isNotEmpty ? e.message : 'Could not place order. Please try again.');
    } catch (e) {
      debugPrint('place_order failed: $e');
      if (mounted) _toast('Could not place order. Please try again.');
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final addressesAsync = ref.watch(addressesProvider);
    final selectedAddressId = ref.watch(selectedAddressIdProvider);
    final items = ref.watch(cartControllerProvider).value ?? [];
    final subtotal = ref.watch(cartSubtotalProvider);
    final mrpTotal = ref.watch(cartMrpTotalProvider);
    final count = ref.watch(cartItemCountProvider);
    final coupon = ref.watch(appliedCouponProvider);
    final couponDiscount = coupon?.discountFor(subtotal) ?? 0;
    final userId = ref.watch(currentUserIdProvider);
    final isGuest = ref.watch(isGuestProvider);
    final methods = ref.watch(shippingMethodsProvider).value ?? const <ShippingMethod>[];
    final selectedMethod = methods.where((m) => m.id == _shippingMethodId).firstOrNull ?? _cheapest(methods);
    final deliveryFee = selectedMethod?.price ?? 0;
    final total = subtotal - couponDiscount + deliveryFee;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: items.isEmpty
          ? const EmptyView(message: 'Your cart is empty', icon: Icons.shopping_cart_outlined)
          // Not a ListView: a lazy list disposes off-screen sections, which
          // destroyed the contact form's state once the user scrolled down to
          // Place Order, so validation failed even with every field filled.
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Steps(),
                  const SizedBox(height: 10),
                  if (isGuest)
                    SectionCard(
                      title: 'How would you like to check out?',
                      child: Form(
                        key: _guestFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text('Have an account? Log in to track orders and save addresses.',
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => context.push('/sign-in?from=/checkout'),
                                    icon: const Icon(Icons.login_rounded, size: 18),
                                    label: const Text('Log in'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => context.push('/sign-up?from=/checkout'),
                                    icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                                    label: const Text('Sign up'),
                                  ),
                                ),
                              ],
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              child: Row(
                                children: [
                                  Expanded(child: Divider()),
                                  Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 10),
                                    child: Text('OR CONTINUE AS GUEST',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
                                  ),
                                  Expanded(child: Divider()),
                                ],
                              ),
                            ),
                            AppTextField(
                              controller: _guestName,
                              hint: 'Full name',
                              prefixIcon: Icons.person_outline,
                              textInputAction: TextInputAction.next,
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your name' : null,
                            ),
                            const SizedBox(height: 10),
                            AppTextField(
                              controller: _guestPhone,
                              hint: 'Mobile number',
                              prefixIcon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              validator: (v) {
                                final digits = (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                                return digits.length < 7 ? 'Enter a valid mobile number' : null;
                              },
                            ),
                            const SizedBox(height: 10),
                            AppTextField(
                              controller: _guestEmail,
                              hint: 'Email (for order updates)',
                              prefixIcon: Icons.mail_outline,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.done,
                              validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : 'Enter a valid email',
                            ),
                          ],
                        ),
                      ),
                    ),
                  SectionCard(
                    title: 'Delivery Address',
                    trailing: TextButton.icon(
                      onPressed: userId == null
                          ? null
                          : () async {
                              await showAddressFormSheet(context, ref, userId: userId);
                              ref.invalidate(addressesProvider);
                            },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add New'),
                    ),
                    child: addressesAsync.when(
                      data: (addresses) => addresses.isEmpty
                          ? const Text('No saved address yet. Add one to continue.', style: TextStyle(color: AppColors.textSecondary))
                          : RadioGroup<String>(
                              groupValue: selectedAddressId ?? addresses.first.id,
                              onChanged: (v) => ref.read(selectedAddressIdProvider.notifier).state = v,
                              child: Column(children: [for (final a in addresses) _AddressTile(address: a)]),
                            ),
                      loading: () => const LoadingView(),
                      error: (e, _) => const Text('Could not load addresses'),
                    ),
                  ),
                  if (methods.isNotEmpty)
                    SectionCard(
                      title: 'Delivery Option',
                      child: RadioGroup<String>(
                        groupValue: selectedMethod?.id,
                        onChanged: (v) => setState(() => _shippingMethodId = v),
                        child: Column(
                          children: [
                            for (final m in methods)
                              _OptionTile(
                                value: m.id,
                                selected: m.id == selectedMethod?.id,
                                icon: Icons.local_shipping_outlined,
                                title: m.name,
                                subtitle: 'Get it by ${formatShortDay(m.latest)}',
                                trailing: Text(formatCurrency(m.price), style: const TextStyle(fontWeight: FontWeight.bold)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  SectionCard(
                    title: 'Payment Method',
                    child: RadioGroup<PaymentMethod>(
                      groupValue: _payment,
                      onChanged: (v) => setState(() => _payment = v ?? PaymentMethod.cod),
                      child: Column(
                        children: [
                          _OptionTile(
                            value: PaymentMethod.cod,
                            selected: _payment == PaymentMethod.cod,
                            icon: Icons.payments_outlined,
                            title: 'Cash on Delivery',
                            subtitle: 'Pay with cash or UPI when your order arrives',
                            trailing: const TagChip(label: 'Recommended'),
                          ),
                          _OptionTile(
                            value: PaymentMethod.upi,
                            selected: _payment == PaymentMethod.upi,
                            icon: Icons.qr_code_2_rounded,
                            title: 'UPI (pay now)',
                            subtitle: 'Pay with any UPI app, then enter the transaction ID',
                          ),
                          if (_payment == PaymentMethod.upi) _UpiPanel(formKey: _upiFormKey, controller: _utrController, amount: total),
                        ],
                      ),
                    ),
                  ),
                  SectionCard(
                    title: 'Apply Coupon',
                    child: coupon != null
                        ? Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: AppColors.offerLight, borderRadius: BorderRadius.circular(8)),
                            child: Row(
                              children: [
                                const Icon(Icons.local_offer, color: AppColors.offer, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${coupon.code} applied: -${formatCurrency(couponDiscount)}',
                                    style: const TextStyle(color: AppColors.offer, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                TextButton(onPressed: () => ref.read(appliedCouponProvider.notifier).state = null, child: const Text('Remove')),
                              ],
                            ),
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _couponController,
                                  textCapitalization: TextCapitalization.characters,
                                  decoration: InputDecoration(
                                    hintText: 'Enter coupon code',
                                    prefixIcon: const Icon(Icons.local_offer_outlined),
                                    errorText: _couponError,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              SizedBox(
                                width: 96,
                                child: OutlinedButton(onPressed: _applyCoupon, child: const Text('Apply')),
                              ),
                            ],
                          ),
                  ),
                  SectionCard(
                    title: 'Order Summary',
                    child: Column(
                      children: [
                        for (final item in items)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: SizedBox(width: 48, height: 48, child: ProductImage(url: item.product?.primaryImageUrl)),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item.product?.name ?? 'Product', maxLines: 1, overflow: TextOverflow.ellipsis),
                                      Text(
                                        ['Qty ${item.quantity}', for (final e in item.variantAttributes.entries) '${e.key}: ${e.value}'].join(' · '),
                                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(formatCurrency(item.lineTotal), style: const TextStyle(fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  PriceDetails(itemCount: count, mrpTotal: mrpTotal, subtotal: subtotal, couponDiscount: couponDiscount, deliveryFee: deliveryFee),
                ],
              ),
            ),
      bottomNavigationBar: items.isEmpty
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
                            Text(formatCurrency(total), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                            Text(
                              _payment == PaymentMethod.cod ? 'Pay on delivery' : 'Paid via UPI',
                              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 190,
                        child: ElevatedButton(
                          onPressed: _placing ? null : () => _placeOrder(methods),
                          child: _placing
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                              : const Text('Place Order', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) {
    Widget step(String label, bool done) => Column(
      children: [
        CircleAvatar(
          radius: 12,
          backgroundColor: done ? AppColors.primary : AppColors.border,
          child: Icon(done ? Icons.check : Icons.circle, size: done ? 14 : 8, color: Colors.white),
        ),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 11, fontWeight: done ? FontWeight.w600 : FontWeight.normal)),
      ],
    );
    Widget line(bool done) => Expanded(
      child: Container(height: 2, margin: const EdgeInsets.only(bottom: 18), color: done ? AppColors.primary : AppColors.border),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [step('Cart', true), line(true), step('Checkout', true), line(false), step('Done', false)]),
    );
  }
}

class _AddressTile extends ConsumerWidget {
  const _AddressTile({required this.address});
  final Address address;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RadioListTile<String>(
      value: address.id,
      contentPadding: EdgeInsets.zero,
      title: Row(
        children: [
          Flexible(
            child: Text(address.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          if (address.isDefault) ...[const SizedBox(width: 6), const TagChip(label: 'Default', color: AppColors.primary)],
        ],
      ),
      subtitle: Text([address.formatted, if (address.phone != null && address.phone!.isNotEmpty) 'Phone: ${address.phone}'].join('\n')),
    );
  }
}

class _OptionTile<T> extends StatelessWidget {
  const _OptionTile({required this.value, required this.selected, required this.icon, required this.title, required this.subtitle, this.trailing});

  final T value;
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: selected ? AppColors.primaryLight : AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: selected ? AppColors.primary : AppColors.border),
      ),
      child: RadioListTile<T>(
        value: value,
        contentPadding: const EdgeInsets.only(right: 12),
        secondary: trailing,
        title: Row(
          children: [
            Icon(icon, size: 20, color: selected ? AppColors.primary : AppColors.textSecondary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}

class _UpiPanel extends ConsumerWidget {
  const _UpiPanel({required this.formKey, required this.controller, required this.amount});
  final GlobalKey<FormState> formKey;
  final TextEditingController controller;
  final num amount;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upiId = ref.watch(upiIdProvider).value;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFF7F7F9), borderRadius: BorderRadius.circular(10)),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('1. Pay ${formatCurrency(amount)} to this UPI ID:', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: SelectableText(
                    upiId ?? 'Loading...',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary),
                  ),
                ),
                if (upiId != null)
                  IconButton(
                    tooltip: 'Copy',
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: upiId));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('UPI ID copied')));
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            const Text('2. Enter the UPI transaction ID (UTR) from your payment app:', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            AppTextField(
              controller: controller,
              hint: '12-digit UTR / transaction ID',
              prefixIcon: Icons.receipt_long_outlined,
              validator: (v) => (v == null || v.trim().length < 6) ? 'Enter the transaction ID' : null,
            ),
            const SizedBox(height: 6),
            const Text(
              'We confirm your payment after verifying it. Your order shows as payment pending until then.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
