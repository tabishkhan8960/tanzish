import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../models/product.dart';
import 'product_card.dart';

/// Public link to a product page.
///
/// On the web build this is the site the shopper is on (e.g. the Vercel
/// domain). Mobile builds have no site of their own, so they use
/// PUBLIC_SHOP_URL from .env when set; without it the share text has no link.
String? productShareLink(Product product) {
  final String base;
  if (kIsWeb) {
    base = Uri.base.origin + (Uri.base.path.endsWith('/') ? Uri.base.path : '${Uri.base.path}/');
  } else {
    final configured = dotenv.maybeGet('PUBLIC_SHOP_URL');
    if (configured == null || configured.isEmpty) return null;
    base = configured.endsWith('/') ? configured : '$configured/';
  }
  return '$base#/product/${product.id}';
}

String productShareText(Product product) {
  final deal = product.isOnSale ? ' (${product.discountPercent}% off)' : '';
  return 'Check out ${product.name} on ShopHub for ${formatCurrency(product.price)}$deal!';
}

/// Opens the "Share this product" sheet: WhatsApp, Facebook, X, Telegram,
/// Email, Copy link, and the device's own share menu.
Future<void> showShareProductSheet(BuildContext context, Product product) {
  return showModalBottomSheet(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (_) => _ShareSheet(product: product),
  );
}

/// Opens WhatsApp straight away with the product message.
Future<void> shareProductOnWhatsApp(BuildContext context, Product product) {
  return _openShareUrl(context, product, _whatsAppUrl(product));
}

Uri _whatsAppUrl(Product p) {
  final link = productShareLink(p);
  return Uri.parse('https://wa.me/?text=${Uri.encodeComponent([productShareText(p), ?link].join('\n'))}');
}

Future<void> _openShareUrl(BuildContext context, Product product, Uri url) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await launchUrl(url, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
  if (!ok) messenger.showSnackBar(const SnackBar(content: Text('Could not open that app. Try "Copy link" instead.')));
}

class _ShareSheet extends StatelessWidget {
  const _ShareSheet({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final link = productShareLink(product);
    final text = productShareText(product);
    final enc = Uri.encodeComponent;

    final options = <_ShareOption>[
      _ShareOption('WhatsApp', Icons.chat_rounded, const Color(0xFF25D366), () => _whatsAppUrl(product)),
      if (link != null)
        _ShareOption('Facebook', Icons.facebook, const Color(0xFF1877F2),
            () => Uri.parse('https://www.facebook.com/sharer/sharer.php?u=${enc(link)}')),
      _ShareOption('X', Icons.alternate_email_rounded, const Color(0xFF111111),
          () => Uri.parse('https://twitter.com/intent/tweet?text=${enc(text)}${link == null ? '' : '&url=${enc(link)}'}')),
      _ShareOption('Telegram', Icons.send_rounded, const Color(0xFF229ED9),
          () => Uri.parse('https://t.me/share/url?url=${enc(link ?? '')}&text=${enc(text)}')),
      _ShareOption('Email', Icons.mail_outline_rounded, const Color(0xFFEA4335),
          () => Uri.parse('mailto:?subject=${enc(product.name)}&body=${enc([text, ?link].join('\n\n'))}')),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Share this product', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 14),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(width: 56, height: 56, child: ProductImage(url: product.primaryImageUrl)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(formatCurrency(product.price), style: const TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 16,
              children: [
                for (final o in options)
                  _ShareButton(
                    option: o,
                    onTap: () async {
                      Navigator.of(context).pop();
                      await _openShareUrl(context, product, o.url());
                    },
                  ),
                if (link != null)
                  _ShareButton(
                    option: _ShareOption('Copy link', Icons.link_rounded, AppColors.textSecondary, () => Uri()),
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: link));
                      if (context.mounted) {
                        Navigator.of(context).pop();
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copied')));
                      }
                    },
                  ),
                _ShareButton(
                  option: _ShareOption('More', Icons.more_horiz_rounded, AppColors.textSecondary, () => Uri()),
                  onTap: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    Navigator.of(context).pop();
                    try {
                      await SharePlus.instance.share(ShareParams(text: [text, ?link].join('\n'), subject: product.name));
                    } catch (_) {
                      // Desktop browsers often lack a system share menu.
                      if (link != null) {
                        await Clipboard.setData(ClipboardData(text: link));
                        messenger.showSnackBar(const SnackBar(content: Text('Sharing is not supported here, so the link was copied')));
                      }
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareOption {
  const _ShareOption(this.label, this.icon, this.color, this.url);
  final String label;
  final IconData icon;
  final Color color;
  final Uri Function() url;
}

class _ShareButton extends StatelessWidget {
  const _ShareButton({required this.option, required this.onTap});
  final _ShareOption option;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Column(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: option.color.withValues(alpha: 0.12),
              child: Icon(option.icon, color: option.color, size: 26),
            ),
            const SizedBox(height: 6),
            Text(option.label, style: const TextStyle(fontSize: 12), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Small round share button for overlaying on product images.
class ShareIconButton extends StatelessWidget {
  const ShareIconButton({super.key, required this.product, this.size = 18});
  final Product product;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 1,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => showShareProductSheet(context, product),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(Icons.share_outlined, size: size, color: AppColors.textSecondary),
        ),
      ),
    );
  }
}
