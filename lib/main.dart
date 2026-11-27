import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/env_config.dart';
import 'core/config/supabase_config.dart';
import 'core/router/app_router.dart';
import 'features/auth/data/auth_repository.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await EnvConfig.load();
  await SupabaseConfig.initialize();
  runApp(const ProviderScope(child: ShopHubApp()));
  // Not awaited: the shop renders right away (catalog reads don't need a
  // session); cart and wishlist load as soon as the guest session exists.
  unawaited(AuthRepository(SupabaseConfig.client).ensureSession());
}

class ShopHubApp extends ConsumerWidget {
  const ShopHubApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(goRouterProvider);

    return MaterialApp.router(
      title: 'Tanzishkhan Brands',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
