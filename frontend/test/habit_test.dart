import 'package:addiction_tracker/habit_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Restarted streaks retain savings and personal records', () {
    final start = DateTime.utc(2026, 1, 1);
    final reset = start.add(const Duration(days: 7));
    final habit = Habit(
      id: 1,
      name: 'Smoking',
      category: 'Smoking',
      startedAt: reset,
      dailyCostCents: 500,
      motivation: '',
      pastStreaks: [Streak(start, reset)],
    );
    final now = reset.add(const Duration(days: 2, hours: 12));
    expect(habit.elapsed(now), const Duration(days: 2, hours: 12));
    expect(habit.longest(now), const Duration(days: 7));
    expect(habit.saved(now), 47.5);
  });
}
