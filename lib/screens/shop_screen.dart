import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// Placeholder so the tab bar works from day one.
/// Syedi's Milestone 1 pull request replaces this whole file.
class ShopScreen extends StatelessWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text(
          'Shop\ncoming soon',
          textAlign: TextAlign.center,
          style: Brand.display(26, color: Brand.inkSoft),
        ),
      ),
    );
  }
}