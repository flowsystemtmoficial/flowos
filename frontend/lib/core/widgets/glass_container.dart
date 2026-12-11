import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// GlassContainer - Componente de otimização de renderização PWA para Web.
/// Remove BackdropFilter na Web para evitar sobrecarga de GPU no celular.
class GlassContainer extends StatelessWidget {
  final BorderRadiusGeometry borderRadius;
  final BoxBorder? border;
  final List<BoxShadow>? boxShadow;
  final Color mobileWebBgColor;
  final Color nativeBgColor;
  final double blurSigma;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const GlassContainer({
    super.key,
    required this.borderRadius,
    this.border,
    this.boxShadow,
    required this.mobileWebBgColor,
    required this.nativeBgColor,
    required this.blurSigma,
    required this.child,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Container(
        padding: padding,
        decoration: BoxDecoration(
          color: mobileWebBgColor,
          borderRadius: borderRadius,
          border: border,
          boxShadow: boxShadow,
        ),
        child: child,
      );
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: nativeBgColor,
            borderRadius: borderRadius,
            border: border,
            boxShadow: boxShadow,
          ),
          child: child,
        ),
      ),
    );
  }
}
