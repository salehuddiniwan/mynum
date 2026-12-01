import 'package:flutter/material.dart';

import '../theme/brand.dart';

/// Placeholder so the tab bar works from day one.
/// Imran's Milestone 1 pull request replaces this whole file.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text(
          'Stats\ncoming soon',
          textAlign: TextAlign.center,
          style: Brand.display(26, color: Brand.inkSoft),
        ),
      ),
    );
  }
}