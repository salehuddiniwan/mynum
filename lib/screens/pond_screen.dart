import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// Placeholder so the tab bar works from day one.
/// Syedi's Milestone 1 pull request replaces this whole file.
class PondScreen extends StatelessWidget {
  const PondScreen({super.key, required this.onOpenShop});

  /// Switches to the Shop tab.
  final VoidCallback onOpenShop;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text(
          'Pond\ncoming soon',
          textAlign: TextAlign.center,
          style: Brand.display(26, color: Brand.inkSoft),
        ),
      ),
    );
  }
}