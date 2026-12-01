import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// Placeholder so the tab bar works from day one.
/// Saleh's Milestone 1 pull request replaces this whole file.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onOpenPond});

  /// Switches to the Pond tab (used from Week 10).
  final VoidCallback onOpenPond;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text(
          'Today\ncoming soon',
          textAlign: TextAlign.center,
          style: Brand.display(26, color: Brand.inkSoft),
        ),
      ),
    );
  }
}