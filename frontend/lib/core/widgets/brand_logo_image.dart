import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../utils/url_helper.dart';

bool isSvgUrl(String url) {
  final path = url.split('?').first.split('#').first.toLowerCase();
  return path.endsWith('.svg');
}

/// Imagem de logo/marca que aceita SVG (via flutter_svg) e PNG/JPG/WebP (Image.network).
/// Em qualquer falha de carregamento mostra [errorWidget] (ou um ícone de imagem quebrada).
class BrandLogoImage extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? errorWidget;

  const BrandLogoImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.errorWidget,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = normalizeUrl(url);
    final fallback = errorWidget ?? const Icon(Icons.broken_image_outlined, color: Colors.white38);
    if (normalized.isEmpty) return fallback;

    if (isSvgUrl(normalized)) {
      return SvgPicture.network(
        normalized,
        width: width,
        height: height,
        fit: fit,
        placeholderBuilder: (_) => SizedBox(width: width, height: height),
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return Image.network(
      normalized,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
