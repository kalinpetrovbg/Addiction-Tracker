import 'package:addiction_tracker/habit_store.dart';
import 'package:addiction_tracker/main.dart'
    show
        HabitForm,
        categoryAccent,
        categoryIcon,
        formatStreakDuration,
        habitAdditionalText,
        habitTitle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'Streak statistics display meaningful durations from the first second',
    () {
      expect(formatStreakDuration(const Duration(seconds: 45)), '45s');
      expect(
        formatStreakDuration(const Duration(minutes: 24, seconds: 45)),
        '24m 45s',
      );
      expect(
        formatStreakDuration(const Duration(hours: 8, minutes: 12)),
        '8h 12m',
      );
      expect(formatStreakDuration(const Duration(days: 3, hours: 2)), '3d 2h');
    },
  );

  testWidgets('Already tracked categories cannot be added again', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: HabitForm(
            initialCategory: 'Smoking',
            trackedCategories: {'Alcohol'},
          ),
        ),
      ),
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.text('Alcohol (tracked)'), findsWidgets);
    final items = tester.widgetList<DropdownMenuItem<String>>(
      find.byType(DropdownMenuItem<String>),
    );
    expect(
      items
          .where((item) => item.value == 'Alcohol')
          .every((item) => !item.enabled),
      isTrue,
    );
    expect(
      items
          .where((item) => item.value == 'Custom')
          .every((item) => item.enabled),
      isTrue,
    );
  });

  testWidgets('Adding a habit updates its header when the category changes', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: HabitForm(initialCategory: 'Alcohol')),
      ),
    );
    expect(find.text('Track Alcohol'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(categoryIcon('Alcohol'))).color,
      categoryAccent('Alcohol'),
    );

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gaming').last);
    await tester.pumpAndSettle();

    expect(find.text('Track Gaming'), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(categoryIcon('Gaming'))).color,
      categoryAccent('Gaming'),
    );
  });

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
