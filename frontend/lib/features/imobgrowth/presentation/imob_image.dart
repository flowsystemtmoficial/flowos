import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Foto da rede guardada no aparelho: abre na hora na segunda vez e gasta menos dados.
class ImobImage extends StatelessWidget {
  final String url;
  final double? width;
  final double? height;

  /// Largura em que a foto é decodificada, para não gastar memória com o original.
  final int? cacheWidth;

  /// O que mostrar se a foto não carregar.
  final Widget fallback;

  const ImobImage(this.url, {super.key, this.width, this.height, this.cacheWidth, required this.fallback});

  @override
  Widget build(BuildContext context) => CachedNetworkImage(
        imageUrl: url,
        width: width,
        height: height,
        memCacheWidth: cacheWidth,
        fit: BoxFit.cover,
        fadeInDuration: const Duration(milliseconds: 150),
        fadeOutDuration: Duration.zero,
        useOldImageOnUrlChange: true,
        errorWidget: (_, _, _) => fallback,
      );
}
