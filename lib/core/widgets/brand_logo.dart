import 'package:flutter/material.dart';

/// Tanzishkhan Brands logo.
///
/// [BrandLogo.full] shows the TK monogram with the "TANZISHKHAN BRANDS"
/// wordmark; [BrandLogo.mark] shows only the TK monogram for tight spaces.
class BrandLogo extends StatelessWidget {
  const BrandLogo.full({super.key, this.height = 80}) : _asset = _fullAsset;
  const BrandLogo.mark({super.key, this.height = 32}) : _asset = _markAsset;

  static const _fullAsset = 'assets/images/logo.png';
  static const _markAsset = 'assets/images/logo_mark.png';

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
