import 'package:flutter/material.dart';

import '../../../../core/widgets/brand_logo.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.white,
      body: Center(child: BrandLogo.full(height: 140)),
    );
  }
}
