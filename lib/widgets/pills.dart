import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/brand.dart';
import 'common.dart';

/// The 💧 drops counter shown at the top of most screens.
class DropsPill extends StatelessWidget {
  const DropsPill({super.key});

  @override
  Widget build(BuildContext context) => StatPill(
    icon: Icons.water_drop_rounded,
    color: Brand.water,
    value: AppScope.of(context).drops,
  );
}

/// The 🔥 streak counter on the Today screen.
class StreakPill extends StatelessWidget {
  const StreakPill({super.key});

  @override
  Widget build(BuildContext context) => StatPill(
    icon: Icons.local_fire_department_rounded,
    color: Brand.flame,
    value: AppScope.of(context).streak,
  );
}
