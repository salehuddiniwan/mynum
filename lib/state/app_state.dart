import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/catalog.dart';
import '../models/drink_entry.dart';
import '../models/pond_friend.dart';

/// What happened when a drink was saved, so the screen can react
/// (show "+5 drops", or open the celebration screen).
class DrinkResult {
  const DrinkResult({required this.drops, required this.goalBonus});

  final int drops;
  final int goalBonus;

  bool get reachedGoal => goalBonus > 0;
  int get total => drops + goalBonus;
}

/// A day as 'yyyy-mm-dd', used to group drinks by day.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// All of the app's data and rules. Screens read from it and call its
/// methods; every change is saved to the phone and redraws the screens.
class AppState extends ChangeNotifier {
  AppState(this._prefs) {
    _load();
  }

  static const _storageKey = 'mynum.state.v1';
  static const freeBuddies = {'dewy', 'minty'};

  final SharedPreferences _prefs;

  // ── Saved data ─────────────────────────────────────────────────────────
  bool onboarded = false;
  int goalMl = 2000;
  List<DrinkEntry> entries = [];
  int drops = 0;
  String buddyId = 'dewy';
  Set<String> unlockedBuddies = {...freeBuddies};
  Set<String> ownedItems = {};
  String? accessory;

  /// Days ('yyyy-mm-dd') on which the daily goal was reached.
  Set<String> goalDays = {};
  List<PondFriend> pond = [];

  // ── Reading data ───────────────────────────────────────────────────────
  BuddySpec get buddy => buddyById(buddyId);
  String get todayKey => dayKey(DateTime.now());

  List<DrinkEntry> entriesOn(DateTime day) {
    final key = dayKey(day);
    return entries.where((e) => dayKey(e.loggedAt) == key).toList();
  }

  int mlOn(DateTime day) =>
      entriesOn(day).fold(0, (sum, e) => sum + e.amountMl);

  int get todayMl => mlOn(DateTime.now());

  /// Today's progress from 0.0 to 1.0.
  double get progress =>
      goalMl <= 0 ? 0 : (todayMl / goalMl).clamp(0.0, 1.0).toDouble();

  /// Today's drinks, newest first.
  List<DrinkEntry> get todayEntries =>
      entriesOn(DateTime.now()).reversed.toList();

  /// FILTER: drinks from the last [days] days, newest first.
  /// Pass a [cupType] to keep only that kind of cup (null = all kinds).
  List<DrinkEntry> history({String? cupType, int days = 7}) {
    final today = dateOnly(DateTime.now());
    final from = DateTime(today.year, today.month, today.day - (days - 1));
    return entries
        .where((e) => !e.loggedAt.isBefore(from))
        .where((e) => cupType == null || e.cupType == cupType)
        .toList()
        .reversed
        .toList();
  }

  bool get goalMetToday => goalDays.contains(todayKey);

  bool get canSendToPond => goalMetToday && !pond.any((p) => p.day == todayKey);

  /// Days in a row the goal was reached, counting back from today
  /// (or from yesterday if today's goal isn't done yet).
  int get streak {
    var day = dateOnly(DateTime.now());
    if (!goalDays.contains(dayKey(day))) {
      day = DateTime(day.year, day.month, day.day - 1);
    }
    var n = 0;
    while (goalDays.contains(dayKey(day))) {
      n++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return n;
  }

  int get bestStreak {
    final days = goalDays.map(DateTime.parse).toList()..sort();
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final d in days) {
      final next = prev == null
          ? null
          : DateTime(prev.year, prev.month, prev.day + 1);
      run = (next != null && next == d) ? run + 1 : 1;
      best = math.max(best, run);
      prev = d;
    }
    return best;
  }

  /// Total ml for each of the last [n] days, oldest first.
  List<({DateTime day, int ml})> lastDays(int n) {
    final today = dateOnly(DateTime.now());
    return [
      for (var i = n - 1; i >= 0; i--)
        (
          day: DateTime(today.year, today.month, today.day - i),
          ml: mlOn(DateTime(today.year, today.month, today.day - i)),
        ),
    ];
  }

  // ── Drinks: create, update, delete ─────────────────────────────────────

  /// 1 drop per 50 ml, but only for the part of a drink under the goal.
  int _dropsFor(int before, int after) =>
      (math.min(after, goalMl) ~/ 50) - (math.min(before, goalMl) ~/ 50);

  /// Pays the one-time daily bonus the moment today's goal is reached.
  int _goalBonus() {
    if (todayMl < goalMl || goalDays.contains(todayKey)) return 0;
    goalDays.add(todayKey);
    final bonus = 50 + 10 * math.min<int>(streak - 1, 5);
    drops += bonus;
    return bonus;
  }

  void _replace(DrinkEntry entry) {
    final i = entries.indexWhere((e) => e.id == entry.id);
    if (i != -1) entries[i] = entry;
  }

  /// CREATE: logs a new drink and saves it.
  DrinkResult addDrink(int amountMl, String cupType) {
    final now = DateTime.now();
    final before = todayMl;
    final earned = _dropsFor(before, before + amountMl);
    final entry = DrinkEntry(
      id: '${now.microsecondsSinceEpoch}-${entries.length}',
      amountMl: amountMl,
      cupType: cupType,
      loggedAt: now,
      dropsEarned: earned,
    );
    entries.add(entry);
    drops += earned;
    final bonus = _goalBonus();
    if (bonus > 0) _replace(entry.copyWith(reachedGoal: true));
    _save();
    return DrinkResult(drops: earned, goalBonus: bonus);
  }

  /// UPDATE: changes a drink's amount and cup type and saves it.
  DrinkResult updateDrink(
    DrinkEntry old, {
    required int amountMl,
    required String cupType,
  }) {
    final others = mlOn(old.loggedAt) - old.amountMl;
    final earned = _dropsFor(others, others + amountMl);
    drops = math.max(0, drops - old.dropsEarned + earned);
    final updated = old.copyWith(
      amountMl: amountMl,
      cupType: cupType,
      dropsEarned: earned,
    );
    _replace(updated);
    var bonus = 0;
    if (dayKey(old.loggedAt) == todayKey) {
      bonus = _goalBonus();
      if (bonus > 0) _replace(updated.copyWith(reachedGoal: true));
    }
    _save();
    return DrinkResult(drops: earned, goalBonus: bonus);
  }

  /// DELETE: removes a drink and takes back the drops it earned.
  void deleteDrink(DrinkEntry entry) {
    entries.removeWhere((e) => e.id == entry.id);
    drops = math.max(0, drops - entry.dropsEarned);
    _save();
  }

  /// Puts a deleted drink back (the Undo button).
  void restoreDrink(DrinkEntry entry) {
    if (entries.any((e) => e.id == entry.id)) return;
    entries.add(entry);
    entries.sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    drops += entry.dropsEarned;
    _save();
  }

  // ── Pond, shop and buddies ─────────────────────────────────────────────
  void sendToPond() {
    if (!canSendToPond) return;
    pond.add(PondFriend(buddyId, todayKey));
    _save();
  }

  void selectBuddy(String id) {
    if (!unlockedBuddies.contains(id)) return;
    buddyId = id;
    _save();
  }

  /// Unlocks and selects a buddy. Returns false if there aren't enough drops.
  bool unlockBuddy(BuddySpec spec) {
    if (unlockedBuddies.contains(spec.id)) {
      selectBuddy(spec.id);
      return true;
    }
    if (drops < spec.price) return false;
    drops -= spec.price;
    unlockedBuddies.add(spec.id);
    buddyId = spec.id;
    _save();
    return true;
  }

  /// Buys an item. Accessories are worn straight away.
  bool buyItem(ShopItem item) {
    if (ownedItems.contains(item.id) || drops < item.price) return false;
    drops -= item.price;
    ownedItems.add(item.id);
    if (item.kind == ItemKind.accessory) accessory = item.id;
    _save();
    return true;
  }

  void toggleAccessory(String id) {
    if (!ownedItems.contains(id)) return;
    accessory = accessory == id ? null : id;
    _save();
  }

  // ── Settings ───────────────────────────────────────────────────────────
  void setGoal(int ml) {
    goalMl = ml.clamp(500, 5000);
    _save();
  }

  void completeOnboarding() {
    onboarded = true;
    _save();
  }

  void resetAll() {
    onboarded = false;
    goalMl = 2000;
    entries = [];
    drops = 0;
    buddyId = 'dewy';
    unlockedBuddies = {...freeBuddies};
    ownedItems = {};
    accessory = null;
    goalDays = {};
    pond = [];
    _save();
  }

  // ── Saving and loading ─────────────────────────────────────────────────

  /// SAVE: redraws listening screens, then writes everything to the phone
  /// as one JSON string using shared_preferences.
  void _save() {
    notifyListeners();
    _prefs.setString(
      _storageKey,
      jsonEncode({
        'onboarded': onboarded,
        'goalMl': goalMl,
        'entries': [for (final e in entries) e.toJson()],
        'drops': drops,
        'buddyId': buddyId,
        'unlockedBuddies': unlockedBuddies.toList(),
        'ownedItems': ownedItems.toList(),
        'accessory': accessory,
        'goalDays': goalDays.toList(),
        'pond': [for (final p in pond) p.toJson()],
      }),
    );
  }

  /// LOAD: reads the saved JSON when the app starts.
  void _load() {
    final raw = _prefs.getString(_storageKey);
    if (raw == null) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      onboarded = j['onboarded'] as bool? ?? false;
      goalMl = j['goalMl'] as int? ?? 2000;
      entries = [
        for (final e in (j['entries'] as List? ?? const []))
          DrinkEntry.fromJson(e as Map<String, dynamic>),
      ];
      drops = j['drops'] as int? ?? 0;
      buddyId = j['buddyId'] as String? ?? 'dewy';
      unlockedBuddies = {
        ...freeBuddies,
        ...((j['unlockedBuddies'] as List?)?.cast<String>() ?? const []),
      };
      ownedItems = {
        ...((j['ownedItems'] as List?)?.cast<String>() ?? const []),
      };
      accessory = j['accessory'] as String?;
      goalDays = {...((j['goalDays'] as List?)?.cast<String>() ?? const [])};
      pond = [
        for (final p in (j['pond'] as List? ?? const []))
          PondFriend.fromJson(p as Map<String, dynamic>),
      ];
    } catch (_) {
      // Corrupt data: start fresh instead of crashing.
    }
  }
}

/// Makes [AppState] available to every screen. `AppScope.of(context)`
/// also rebuilds the screen whenever the state changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  /// Reads the state and rebuilds the caller when it changes.
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Reads the state without listening (use inside button callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
