import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/drink_entry.dart';
import '../state/app_state.dart';
import '../theme/brand.dart';
import '../util/format.dart';
import '../widgets/buddy.dart';
import '../widgets/common.dart';
import '../widgets/cup_icon.dart';
import '../widgets/pills.dart';
import '../widgets/water_orb.dart';

/// The home tab: the water bubble with the buddy, the cup buttons,
/// and today's list of drinks.
///
/// Milestone 1: the list shows dummy data and the buttons don't add yet.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onOpenPond});

  /// Switches to the Pond tab (used from Week 10).
  final VoidCallback onOpenPond;

  /// Milestone 2 makes the cup buttons and "Custom amount" work.
  void _comingSoon(BuildContext context) {
    showToast(context, 'Adding drinks comes in Milestone 2.');
  }

  String _message(AppState s) {
    final name = s.buddy.name;
    final p = s.progress;
    if (p >= 1) return '$name is fully hydrated and beaming!';
    if (p == 0) return '$name is thirsty. Start with a glass of water!';
    if (p < 0.25) return 'Nice start! $name is perking up.';
    if (p < 0.5) return "Keep going, you're building momentum.";
    if (p < 0.75) return 'Over halfway! $name is loving it.';
    return 'Almost there, just ${formatMl(s.goalMl - s.todayMl)} ml to go!';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final spec = s.buddy;
    final width = MediaQuery.sizeOf(context).width;
    final orb = math.min(width - 40, 330.0);
    final progress = s.progress;
    final message = _message(s);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          ScreenHeader(
            title: 'Today',
            subtitle: greeting(DateTime.now()),
            trailing: const [StreakPill(), DropsPill()],
          ),
          Center(
            child: WaterOrb(
              level: progress,
              size: orb,
              child: BuddyView(
                spec: spec,
                size: orb * 0.52,
                mood: progress,
                accessory: s.accessory,
              ),
            ),
          ),
          Center(child: _BuddyName(name: spec.name)),
          const SizedBox(height: Brand.gap4),
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: s.todayMl.toDouble()),
              duration: Brand.slow,
              curve: Curves.easeOutCubic,
              builder: (context, v, _) =>
                  Text('${formatMl(v.round())} ml', style: Brand.display(42)),
            ),
          ),
          const SizedBox(height: 2),
          Center(
            child: Text(
              'of ${formatMl(s.goalMl)} ml goal · ${(progress * 100).round()}%',
              style: Brand.body(15, color: Brand.inkSoft),
            ),
          ),
          const SizedBox(height: Brand.gap3),
          AnimatedSwitcher(
            duration: Brand.medium,
            child: Text(
              message,
              key: ValueKey(message),
              textAlign: TextAlign.center,
              style: Brand.body(15),
            ),
          ),
          const SizedBox(height: Brand.gap5),
          Row(
            children: [
              for (final (i, type) in const [
                CupType.cup,
                CupType.glass,
                CupType.bottle,
              ].indexed)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: i == 0 ? 0 : 6,
                      right: i == 2 ? 0 : 6,
                    ),
                    child: _CupButton(
                      type: type,
                      onTap: (_) => _comingSoon(context),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Brand.gap2),
          Center(
            child: TextButton.icon(
              onPressed: () => _comingSoon(context),
              icon: const Icon(Icons.add_rounded, color: Brand.water),
              label: Text(
                'Custom amount',
                style: Brand.display(16, color: Brand.water),
              ),
            ),
          ),
          const SizedBox(height: Brand.gap3),
          _DrinksCard(entries: s.todayEntries),
        ],
      ),
    );
  }
}

class _BuddyName extends StatelessWidget {
  const _BuddyName({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Brand.surface,
        borderRadius: BorderRadius.circular(99),
        boxShadow: Brand.shadowCard,
      ),
      child: Text(name, style: Brand.display(16)),
    );
  }
}

class _CupButton extends StatelessWidget {
  const _CupButton({required this.type, required this.onTap});

  final String type;
  final void Function(Offset from) onTap;

  @override
  Widget build(BuildContext context) {
    final ml = CupType.sizes[type]!;
    return Builder(
      builder: (ctx) => Pressable3D(
        face: Brand.surface,
        lip: Brand.line,
        height: 108,
        radius: 22,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        border: Border.all(color: Brand.line, width: 2),
        onPressed: () {
          final box = ctx.findRenderObject() as RenderBox?;
          final from = box == null
              ? Offset.zero
              : box.localToGlobal(box.size.topCenter(Offset.zero));
          onTap(from);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CupIcon(ml: ml, size: 38),
            const SizedBox(height: 6),
            Text('$ml ml', style: Brand.display(16)),
            Text(
              CupType.label(type),
              style: Brand.body(12, color: Brand.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

/// READ: today's drinks, newest first.
class _DrinksCard extends StatelessWidget {
  const _DrinksCard({required this.entries});

  final List<DrinkEntry> entries;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: "Today's drinks",
      trailing: Text(
        entries.isEmpty ? '' : '${entries.length}',
        style: Brand.display(17, color: Brand.inkSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Dummy data for Milestone 1',
            style: Brand.body(12, color: Brand.inkSoft),
          ),
          const SizedBox(height: Brand.gap2),
          for (final e in entries) _DrinkRow(entry: e),
        ],
      ),
    );
  }
}

class _DrinkRow extends StatelessWidget {
  const _DrinkRow({required this.entry});

  final DrinkEntry entry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Brand.foam,
              shape: BoxShape.circle,
            ),
            child: CupIcon(
              ml: CupType.sizes[entry.cupType] ?? entry.amountMl,
              size: 22,
            ),
          ),
          const SizedBox(width: Brand.gap3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatMl(entry.amountMl)} ml',
                  style: Brand.display(16),
                ),
                Text(
                  '${CupType.label(entry.cupType)} · '
                  '${formatTime(entry.loggedAt)}',
                  style: Brand.body(13, color: Brand.inkSoft),
                ),
              ],
            ),
          ),
          if (entry.dropsEarned > 0)
            Text(
              '+${entry.dropsEarned}',
              style: Brand.display(15, color: Brand.water),
            ),
        ],
      ),
    );
  }
}