import 'package:flutter/material.dart';

class ImagenHerramienta extends StatelessWidget {
  final String assetPath;
  final double size;
  final double borderRadius;
  final Color fallbackColor;

  const ImagenHerramienta({
    super.key,
    required this.assetPath,
    this.size = 64,
    this.borderRadius = 10,
    this.fallbackColor = const Color(0xFFF96302),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.06),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius - 2),
        child: Image.asset(
          assetPath,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Icon(
            Icons.build,
            size: size * 0.45,
            color: fallbackColor,
          ),
        ),
      ),
    );
  }
}
