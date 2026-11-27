import 'package:flutter/material.dart';

/// Tanzishkhan Brands logo.
///
/// [BrandLogo.full] — TK monogram with the "TANZISHKHAN BRANDS" wordmark.
/// [BrandLogo.mark] — TK monogram only, for tight spaces.
/// [BrandLogo.markLight] — white/gold monogram for dark or coloured headers.
class BrandLogo extends StatelessWidget {
  const BrandLogo.full({super.key, this.height = 80}) : _asset = 'assets/images/logo.png';
  const BrandLogo.mark({super.key, this.height = 32}) : _asset = 'assets/images/logo_mark.png';
  const BrandLogo.markLight({super.key, this.height = 32}) : _asset = 'assets/images/logo_mark_light.png';

  final double height;
  final String _asset;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      _asset,
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Tanzishkhan Brands',
    );
  }
}
