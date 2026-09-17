import 'package:flutter/material.dart';

class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.height = 150, this.markOnly = false});
  final double height;
  final bool markOnly;
  @override
  Widget build(BuildContext context) => Center(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.asset(
        'assets/branding/autisense_${markOnly ? 'mark' : 'logo_full'}.png',
        height: height,
        fit: BoxFit.contain,
        semanticLabel: markOnly
            ? 'AutiSense'
            : 'AutiSense. Support. Screen, Guide.',
      ),
    ),
  );
}
