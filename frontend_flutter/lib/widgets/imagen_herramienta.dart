import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ImagenHerramienta extends StatelessWidget {
  final String assetPath;
  final double size;
  final double borderRadius;
  final Color fallbackColor;
  final Color fondo;

  const ImagenHerramienta({
    super.key,
    required this.assetPath,
    this.size = 64,
    this.borderRadius = 12,
    this.fallbackColor = AppColores.naranja,
    this.fondo = const Color(0xFFF3F1ED),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: ClipRRect(
        borderRadius:
            BorderRadius.circular((borderRadius - 4).clamp(0, 999).toDouble()),
        child: Image.asset(
          assetPath,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
            Icons.handyman_outlined,
            size: size * 0.42,
            color: fallbackColor,
          ),
        ),
      ),
    );
  }
}
