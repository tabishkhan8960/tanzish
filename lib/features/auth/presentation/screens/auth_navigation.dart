import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../customer/cart/presentation/providers/cart_providers.dart';
import '../../../customer/wishlist/presentation/providers/wishlist_providers.dart';

/// `/sign-in?from=/checkout` style location.
String authLocation(String path, String? from) =>
    from == null ? path : Uri(path: path, queryParameters: {'from': from}).toString();

/// After a successful log-in/sign-up: reload the cart (guest items were just
/// copied into the account) and return to where the shopper came from.
void finishAuth(BuildContext context, WidgetRef ref, String? from) {
  ref.invalidate(cartControllerProvider);
  ref.invalidate(wishlistControllerProvider);
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(from ?? '/home');
  }
}

/// Close button on the auth screens.
void leaveAuth(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/home');
  }
}
