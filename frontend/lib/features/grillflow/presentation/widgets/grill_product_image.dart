import 'package:flutter/material.dart';

import '../../../../core/utils/url_helper.dart';
import '../../data/grill_item_library.dart';

class GrillProductImage extends StatelessWidget {
  final String? imageUrl;
  final BoxFit fit;
  final Widget? placeholder;

  const GrillProductImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url == null || url.isEmpty) {
      return placeholder ?? _defaultPlaceholder();
    }

    final assetPath = grillProductImageAssetPath(url);
    if (assetPath != null) {
      return Image.asset(
        assetPath,
        fit: fit,
        errorBuilder: (_, __, ___) => placeholder ?? _defaultPlaceholder(),
      );
    }

    final networkUrl = normalizeUrl(url);
    if (networkUrl.isEmpty) {
      return placeholder ?? _defaultPlaceholder();
    }

    return Image.network(
      networkUrl,
      fit: fit,
      errorBuilder: (_, __, ___) => placeholder ?? _defaultPlaceholder(),
    );
  }

  Widget _defaultPlaceholder() {
    return Container(
      color: const Color(0xFF1F2833),
      alignment: Alignment.center,
      child: const Icon(Icons.restaurant, color: Colors.white24, size: 32),
    );
  }
}
