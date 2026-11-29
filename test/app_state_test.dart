import 'package:flutter_test/flutter_test.dart';
import 'package:mynum/data/catalog.dart';
import 'package:mynum/models/drink_entry.dart';
import 'package:mynum/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = AppState(await SharedPreferences.getInstance());
  });

  test('adding a drink stores all of its fields', () {
    state.setGoal(1000);
    final result = state.addDrink(250, CupType.glass);

    final drink = state.todayEntries.single;
    expect(drink.amountMl, 250);
    expect(drink.cupType, CupType.glass);
    expect(drink.dropsEarned, 5);
    expect(drink.reachedGoal, isFalse);
    expect(result.drops, 5);
    expect(state.drops, 5);
  });

  test('reaching the goal pays a bonus once and flags that drink', () {
    state.setGoal(1000);
    state.addDrink(500, CupType.bottle);
    final result = state.addDrink(500, CupType.bottle);

    expect(result.reachedGoal, isTrue);
    expect(result.goalBonus, 50);
    expect(state.todayEntries.first.reachedGoal, isTrue);
    expect(state.streak, 1);

    final again = state.addDrink(500, CupType.bottle);
    expect(again.goalBonus, 0);
    expect(again.drops, 0, reason: 'no drops after the goal');
  });

  test('editing a drink changes it and its drops', () {
    state.addDrink(250, CupType.glass);
    final before = state.todayEntries.single;

    state.updateDrink(before, amountMl: 500, cupType: CupType.bottle);

    final after = state.todayEntries.single;
    expect(after.id, before.id);
    expect(after.amountMl, 500);
    expect(after.cupType, CupType.bottle);
    expect(after.dropsEarned, 10);
    expect(state.drops, 10);
  });

  test('deleting takes back the drops, and undo puts the drink back', () {
    state.addDrink(250, CupType.glass);
    final drink = state.todayEntries.single;

    state.deleteDrink(drink);
    expect(state.todayEntries, isEmpty);
    expect(state.drops, 0);

    state.restoreDrink(drink);
    expect(state.todayEntries.single.id, drink.id);
    expect(state.drops, 5);
  });

  test('history can be filtered by cup type', () {
    state.addDrink(150, CupType.cup);
    state.addDrink(250, CupType.glass);
    state.addDrink(150, CupType.cup);

    expect(state.history().length, 3);
    expect(state.history(cupType: CupType.cup).length, 2);
    expect(state.history(cupType: CupType.bottle), isEmpty);
  });

  test('the buddy can visit the pond once per goal day', () {
    state.setGoal(500);
    state.addDrink(500, CupType.bottle);
    state.sendToPond();
    state.sendToPond();
    expect(state.pond.length, 1);
    expect(state.canSendToPond, isFalse);
  });

  test('shop purchases need enough drops', () {
    final crown = itemById('crown');
    expect(state.buyItem(crown), isFalse);
    state.drops = 200;
    expect(state.buyItem(crown), isTrue);
    expect(state.accessory, 'crown');
    expect(state.drops, 50);
  });

  test('everything is still there after restarting the app', () async {
    state.setGoal(1500);
    state.addDrink(300, CupType.other);

    final restarted = AppState(await SharedPreferences.getInstance());
    expect(restarted.goalMl, 1500);
    expect(restarted.todayMl, 300);
    expect(restarted.todayEntries.single.cupType, CupType.other);
  });
}
