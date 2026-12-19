import 'package:addiction_tracker/habit_store.dart';
import 'package:addiction_tracker/main.dart'
    show habitAdditionalText, habitTitle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Existing predefined habit names appear as optional descriptions', () {
    Habit habit(String category, String name) => Habit(
      id: 1,
      name: name,
      category: category,
      startedAt: DateTime.utc(2026, 1, 1),
      dailyCostCents: 0,
      motivation: '',
      pastStreaks: [],
    );

    final named = habit('Smoking', '10 cigarettes per day');
    expect(habitTitle(named), 'Smoking');
    expect(habitAdditionalText(named), '10 cigarettes per day');

    final defaultName = habit('Social media', 'Social media');
    expect(habitTitle(defaultName), 'Social Media');
    expect(habitAdditionalText(defaultName), isEmpty);

    final custom = habit('Custom', 'Late-night snacking');
    expect(habitTitle(custom), 'Late-night snacking');
    expect(habitAdditionalText(custom), isEmpty);
  });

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
