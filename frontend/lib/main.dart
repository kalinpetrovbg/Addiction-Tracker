import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'habit_store.dart';

const ink = Color(0xff18372e);
const green = Color(0xff317760);
const background = Color(0xfff5f7f3);
const categories = [
  'Alcohol',
  'Smoking',
  'Vaping',
  'Gambling',
  'Sugar',
  'Caffeine',
  'Social media',
  'Gaming',
  'Fast food',
  'Pornography',
  'Compulsive Shopping',
  'Custom',
];

String categoryLabel(String category) => switch (category) {
  'Social media' => 'Social Media',
  'Fast food' => 'Fast Food',
  'Custom' => 'Custom Habit',
  _ => category,
};

String habitTitle(Habit habit) =>
    habit.category == 'Custom' ? habit.name : categoryLabel(habit.category);

String habitAdditionalText(Habit habit) {
  if (habit.category == 'Custom') return '';
  final text = habit.name.trim();
  return text.toLowerCase() == habitTitle(habit).toLowerCase() ? '' : text;
}

IconData categoryIcon(String category) => switch (category) {
  'Alcohol' => Icons.local_bar_outlined,
  'Smoking' => Icons.smoke_free_outlined,
  'Vaping' => Icons.air_outlined,
  'Gambling' => Icons.casino_outlined,
  'Sugar' => Icons.icecream_outlined,
  'Caffeine' => Icons.coffee_outlined,
  'Social media' => Icons.phone_iphone_outlined,
  'Gaming' => Icons.sports_esports_outlined,
  'Fast food' => Icons.fastfood_outlined,
  'Pornography' => Icons.visibility_off_outlined,
  'Compulsive Shopping' => Icons.shopping_bag_outlined,
  'Custom' => Icons.add,
  _ => Icons.self_improvement_outlined,
};

Color categoryAccent(String category) => switch (category) {
  'Alcohol' => const Color(0xffb76b17),
  'Smoking' => const Color(0xff64748b),
  'Vaping' => const Color(0xff8653b7),
  'Gambling' => const Color(0xff197a60),
  'Sugar' => const Color(0xffb93c77),
  'Caffeine' => const Color(0xff99613e),
  'Social media' => const Color(0xff2e75b6),
  'Gaming' => const Color(0xff5558b8),
  'Fast food' => const Color(0xffcf5d2f),
  'Pornography' => const Color(0xffae455a),
  'Compulsive Shopping' => const Color(0xff14818c),
  _ => green,
};

const milestones = [1, 7, 30, 90, 100, 180, 365, 1000];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AddictionTracker());
}

class AddictionTracker extends StatelessWidget {
  const AddictionTracker({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AddictionTracker',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: background,
      useMaterial3: true,
      fontFamily: 'Roboto',
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: const TrackerHome(),
  );
}

class TrackerHome extends StatefulWidget {
  const TrackerHome({super.key});

  @override
  State<TrackerHome> createState() => _TrackerHomeState();
}

class _TrackerHomeState extends State<TrackerHome> {
  HabitStore? store;
  List<Habit> habits = [];
  DateTime now = DateTime.now();
  Timer? timer;
  Object? error;
  bool loading = true;
  bool busy = false;
  int page = 0;
  String? selectedCategory;

  bool get canAdd => !loading && !busy && error == null;

  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => now = DateTime.now());
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      store ??= await HabitStore.open();
      final records = await store!.list();
      if (mounted) setState(() => habits = records);
    } catch (exception) {
      if (mounted) setState(() => error = exception);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> mutate(Future<void> Function() action, String message) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      final records = await store!.list();
      if (!mounted) return;
      setState(() => habits = records);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save your changes. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> addHabit({String? category}) async {
    if (!canAdd) return;
    final tracked = habits
        .where((habit) => habit.category != 'Custom')
        .map((habit) => habit.category)
        .toSet();
    final available = categories.where((item) => !tracked.contains(item));
    final requested = category ?? selectedCategory ?? 'Alcohol';
    final initialCategory = available.contains(requested)
        ? requested
        : available.first;
    final result = await showDialog<HabitDraft>(
      context: context,
      builder: (_) => HabitForm(
        initialCategory: initialCategory,
        trackedCategories: tracked,
      ),
    );
    if (result == null || !mounted) return;
    if (selectedCategory != null) {
      setState(() => selectedCategory = result.category);
    }
    await mutate(
      () => store!.add(
        name: result.name,
        category: result.category,
        startedAt: result.start,
        dailyCostCents: result.dailyCostCents,
        motivation: result.motivation,
      ),
      'Your new journey has started.',
    );
  }

  void selectPage(int index, {bool closeDrawer = false}) {
    if (closeDrawer) Navigator.of(context).pop();
    setState(() {
      page = index;
      selectedCategory = null;
    });
  }

  Future<void> selectCategory(
    String category, {
    bool closeDrawer = false,
  }) async {
    if (closeDrawer) Navigator.of(context).pop();
    setState(() {
      page = 0;
      selectedCategory = category;
    });
    if (!habits.any((habit) => habit.category == category)) {
      await addHabit(category: category);
    }
  }

  Future<void> resetHabit(Habit habit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start again?'),
        content: const Text(
          'Your previous progress will stay in your history. A setback does not erase the effort you have made.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restart counter'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await mutate(
        () => store!.reset(habit, DateTime.now()),
        'A fresh start. Your progress is still yours.',
      );
    }
  }

  Future<void> deleteHabit(Habit habit) async {
    final title = habitTitle(habit);
    final additionalText = habitAdditionalText(habit);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delete $title${additionalText.isEmpty ? '' : ' — $additionalText'}?',
        ),
        content: const Text(
          'This removes this habit and its recorded streaks from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await mutate(() => store!.delete(habit), 'Habit deleted.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 840;
    return Scaffold(
      drawer: wide
          ? null
          : Drawer(child: SafeArea(child: _sidebar(wide: false))),
      appBar: wide
          ? null
          : AppBar(
              title: const Text(
                'AddictionTracker',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              backgroundColor: background,
              actions: [
                IconButton(
                  onPressed: canAdd ? addHabit : null,
                  icon: const Icon(Icons.add_circle_outline),
                  tooltip: 'Add habit',
                ),
              ],
            ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: page,
              onDestinationSelected: selectPage,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.space_dashboard_outlined),
                  label: 'Journey',
                ),
                NavigationDestination(
                  icon: Icon(Icons.insights_outlined),
                  label: 'Statistics',
                ),
                NavigationDestination(
                  icon: Icon(Icons.emoji_events_outlined),
                  label: 'Milestones',
                ),
              ],
            ),
      body: Row(
        children: [
          if (wide) SizedBox(width: 254, child: _sidebar(wide: true)),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Could not open your local database.'),
                        TextButton(
                          onPressed: load,
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
                  )
                : SafeArea(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(wide ? 40 : 18),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1050),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _header(wide),
                              const SizedBox(height: 26),
                              if (page == 0) ..._journey(),
                              if (page == 1) ..._statistics(),
                              if (page == 2) ..._milestones(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _sidebar({required bool wide}) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(right: BorderSide(color: Color(0xffe6ebe3))),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 24, 12, 16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: ink,
                child: Icon(Icons.spa_outlined, color: Colors.white),
              ),
              SizedBox(width: 11),
              Flexible(
                child: Text(
                  'AddictionTracker',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final (index, label, icon) in [
                (0, 'My journey', Icons.space_dashboard_outlined),
                (1, 'Statistics', Icons.insights_outlined),
                (2, 'Milestones', Icons.emoji_events_outlined),
              ])
                _sidebarItem(
                  label: label,
                  icon: icon,
                  selected: page == index && selectedCategory == null,
                  onTap: () => selectPage(index, closeDrawer: !wide),
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 12, 12, 5),
                child: Text(
                  'ADDICTIONS',
                  style: TextStyle(
                    color: Color(0xff687970),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              for (final category in categories)
                _categorySidebarItem(category, wide: wide),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 12, 12, 18),
          child: Row(
            children: [
              Icon(Icons.lock_outline, size: 18, color: green),
              SizedBox(width: 8),
              Text(
                'Stored on this device',
                style: TextStyle(fontSize: 12, color: green),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _categorySidebarItem(String category, {required bool wide}) {
    final isTracked = habits.any((habit) => habit.category == category);
    return _sidebarItem(
      label: categoryLabel(category),
      icon: categoryIcon(category),
      selected: selectedCategory == category && page == 0,
      trailing: isTracked
          ? const Tooltip(
              message: 'Tracking active',
              child: Icon(Icons.check_circle, size: 18, color: green),
            )
          : const Icon(Icons.add, size: 16, color: Color(0xff87988e)),
      onTap: canAdd ? () => selectCategory(category, closeDrawer: !wide) : null,
    );
  }

  Widget _sidebarItem({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback? onTap,
    Widget? trailing,
  }) => ListTile(
    leading: Icon(icon, size: 20),
    title: Text(label, style: const TextStyle(fontSize: 14)),
    trailing: trailing,
    selected: selected,
    selectedTileColor: const Color(0xffe7f1e9),
    selectedColor: ink,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    minLeadingWidth: 18,
    horizontalTitleGap: 10,
    minTileHeight: 34,
    dense: true,
    visualDensity: VisualDensity.compact,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    onTap: onTap,
  );

  Widget _header(bool wide) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              selectedCategory == null
                  ? ['My journey', 'Statistics', 'Milestones'][page]
                  : categoryLabel(selectedCategory!),
              style: const TextStyle(
                fontSize: 34,
                height: 1.15,
                fontWeight: FontWeight.w800,
                color: ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              [
                'Every day is a new opportunity to grow.',
                'See how far you have come.',
                'Celebrate the small and big wins.',
              ][page],
              style: const TextStyle(fontSize: 15, color: Color(0xff687970)),
            ),
          ],
        ),
      ),
      if (wide)
        FilledButton.icon(
          onPressed: canAdd ? addHabit : null,
          icon: const Icon(Icons.add),
          label: const Text('New habit'),
        ),
    ],
  );

  List<Widget> _journey() {
    final visibleHabits = selectedCategory == null
        ? habits
        : habits.where((habit) => habit.category == selectedCategory).toList();
    final total = visibleHabits.fold<double>(
      0,
      (sum, habit) => sum + habit.saved(now),
    );
    final records = visibleHabits.fold<int>(
      0,
      (maxDays, habit) => habit.longest(now).inDays > maxDays
          ? habit.longest(now).inDays
          : maxDays,
    );
    return [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: ink,
          borderRadius: BorderRadius.circular(20),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 450 ? 3 : 2;
            final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
            return Wrap(
              spacing: 12,
              runSpacing: 20,
              children: [
                _heroMetric(
                  'ACTIVE HABITS',
                  '${visibleHabits.length}',
                  Icons.eco_outlined,
                  width,
                ),
                _heroMetric(
                  'TOTAL EST. SAVINGS',
                  '€${total.toStringAsFixed(2)}',
                  Icons.savings_outlined,
                  width,
                ),
                _heroMetric(
                  'LONGEST STREAK',
                  '$records ${records == 1 ? 'day' : 'days'}',
                  Icons.local_fire_department_outlined,
                  width,
                ),
              ],
            );
          },
        ),
      ),
      const SizedBox(height: 30),
      const Text(
        'Your habits',
        style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, color: ink),
      ),
      const SizedBox(height: 14),
      if (visibleHabits.isEmpty) _empty(),
      if (visibleHabits.isNotEmpty)
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 630;
            final width = twoColumns
                ? (constraints.maxWidth - 16) / 2
                : constraints.maxWidth;
            return Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                for (final habit in visibleHabits)
                  SizedBox(width: width, child: _habitCard(habit)),
              ],
            );
          },
        ),
    ];
  }

  Widget _heroMetric(String label, String value, IconData icon, double width) =>
      SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: const Color(0xffb8d5be), size: 24),
            const SizedBox(height: 12),
            Text(
              value,
              style: TextStyle(
                color: Colors.white,
                fontSize: width < 155 ? 23 : 30,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xffb8d5be),
                fontSize: 11,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      );

  Widget _empty() => Card(
    color: Colors.white,
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          children: [
            const CircleAvatar(
              radius: 29,
              backgroundColor: Color(0xffe7f1e9),
              child: Icon(Icons.spa_outlined, size: 29, color: green),
            ),
            const SizedBox(height: 18),
            const Text(
              'Begin your journey',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add a habit and choose when you last did it.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: busy ? null : addHabit,
              icon: const Icon(Icons.add),
              label: const Text('Add your first habit'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _habitCard(Habit habit) {
    final elapsed = habit.elapsed(now);
    final goal = milestones.where((day) => day > elapsed.inDays).firstOrNull;
    final accent = categoryAccent(habit.category);
    final textAccent = Color.lerp(accent, ink, 0.18)!;
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.25)),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(
                      accent.withValues(alpha: 0.045),
                      Colors.white,
                    ),
                    Color.alphaBlend(
                      accent.withValues(alpha: 0.18),
                      Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 45,
            right: 12,
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: Icon(
                  categoryIcon(habit.category),
                  size: 166,
                  color: accent.withValues(alpha: 0.19),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: accent.withValues(alpha: 0.16),
                      foregroundColor: textAccent,
                      child: Icon(categoryIcon(habit.category)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: _habitHeading(habit, fontSize: 19)),
                    PopupMenuButton<String>(
                      enabled: !busy,
                      onSelected: (value) => value == 'reset'
                          ? resetHabit(habit)
                          : deleteHabit(habit),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'reset',
                          child: Text('Restart counter'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Delete habit'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${elapsed.inDays}',
                        style: TextStyle(
                          fontSize: 54,
                          fontWeight: FontWeight.w800,
                          height: 1,
                          color: textAccent,
                        ),
                      ),
                      TextSpan(
                        text: elapsed.inDays == 1 ? ' day' : ' days',
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xff687970),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${elapsed.inHours % 24}h  ${elapsed.inMinutes % 60}m  ${elapsed.inSeconds % 60}s',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textAccent,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  goal == null
                      ? 'All milestones reached'
                      : 'Next milestone · $goal ${goal == 1 ? 'day' : 'days'}',
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                  value: goal == null
                      ? 1
                      : (elapsed.inSeconds / (goal * Duration.secondsPerDay))
                            .clamp(0, 1)
                            .toDouble(),
                  backgroundColor: accent.withValues(alpha: 0.14),
                  color: accent,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.savings_outlined, size: 19, color: textAccent),
                    const SizedBox(width: 8),
                    Text(
                      '€${habit.saved(now).toStringAsFixed(2)} estimated saved',
                      style: TextStyle(
                        color: textAccent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (habit.motivation.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    habit.motivation,
                    style: const TextStyle(color: Color(0xff687970)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _statistics() {
    if (habits.isEmpty) return [_empty()];
    final longest = habits.fold<Duration>(
      Duration.zero,
      (best, habit) => habit.longest(now) > best ? habit.longest(now) : best,
    );
    final achieved = habits.fold<int>(
      0,
      (total, habit) =>
          total +
          milestones.where((day) => habit.longest(now).inDays >= day).length,
    );
    final restarts = habits.fold<int>(
      0,
      (total, habit) => total + habit.pastStreaks.length,
    );
    return [
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 630 ? 3 : 2;
          final width = (constraints.maxWidth - 12 * (columns - 1)) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: width,
                child: _statisticsMetric(
                  'Longest streak',
                  formatStreakDuration(longest),
                  Icons.local_fire_department_outlined,
                  const Color(0xffb76b17),
                ),
              ),
              SizedBox(
                width: width,
                child: _statisticsMetric(
                  'Milestones earned',
                  '$achieved',
                  Icons.emoji_events_outlined,
                  green,
                ),
              ),
              SizedBox(
                width: columns == 2 ? constraints.maxWidth : width,
                child: _statisticsMetric(
                  'Recorded restarts',
                  '$restarts',
                  Icons.history,
                  const Color(0xff8653b7),
                ),
              ),
            ],
          );
        },
      ),
      const SizedBox(height: 20),
      _streakComparison(longest),
      const SizedBox(height: 28),
      const Text(
        'Habit breakdown',
        style: TextStyle(fontSize: 23, fontWeight: FontWeight.w700, color: ink),
      ),
      const SizedBox(height: 14),
      LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth >= 720
              ? (constraints.maxWidth - 16) / 2
              : constraints.maxWidth;
          return Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              for (final habit in habits)
                SizedBox(
                  width: width,
                  key: ValueKey(habit.id),
                  child: _statisticsCard(habit),
                ),
            ],
          );
        },
      ),
    ];
  }

  Widget _statisticsMetric(
    String label,
    String value,
    IconData icon,
    Color accent,
  ) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Color.alphaBlend(accent.withValues(alpha: 0.045), Colors.white),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: accent.withValues(alpha: 0.18)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          backgroundColor: accent.withValues(alpha: 0.13),
          foregroundColor: accent,
          child: Icon(icon, size: 22),
        ),
        const SizedBox(height: 14),
        Text(
          value,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: ink,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xff687970),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );

  Widget _streakComparison(Duration longest) => Card(
    color: Colors.white,
    elevation: 0,
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xffe5ebe4)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Streak comparison',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Current progress compared with your personal best.',
            style: TextStyle(color: Color(0xff687970)),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              _chartLegend('Current streak', green),
              _chartLegend('Personal best', green.withValues(alpha: 0.22)),
            ],
          ),
          const SizedBox(height: 22),
          for (final habit in habits) ...[
            _comparisonRow(habit, longest),
            const SizedBox(height: 17),
          ],
        ],
      ),
    ),
  );

  Widget _chartLegend(String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(
        label,
        style: const TextStyle(fontSize: 12, color: Color(0xff687970)),
      ),
    ],
  );

  Widget _comparisonRow(Habit habit, Duration maximum) {
    final accent = categoryAccent(habit.category);
    final current = habit.elapsed(now);
    final best = habit.longest(now);
    final maxMilliseconds = maximum.inMilliseconds;
    double ratio(Duration value) => maxMilliseconds == 0
        ? 0
        : (value.inMilliseconds / maxMilliseconds).clamp(0, 1).toDouble();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 19,
          backgroundColor: accent.withValues(alpha: 0.12),
          foregroundColor: accent,
          child: Icon(categoryIcon(habit.category), size: 19),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                habitTitle(habit),
                style: const TextStyle(fontWeight: FontWeight.w700, color: ink),
              ),
              if (habitAdditionalText(habit).isNotEmpty)
                Text(
                  habitAdditionalText(habit),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xff687970),
                  ),
                ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Stack(
                  children: [
                    Container(
                      height: 10,
                      width: double.infinity,
                      color: const Color(0xffedf1ed),
                    ),
                    FractionallySizedBox(
                      widthFactor: ratio(best),
                      child: Container(
                        height: 10,
                        color: accent.withValues(alpha: 0.22),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: ratio(current),
                      child: Container(height: 10, color: accent),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 3,
                children: [
                  Text(
                    'Current ${formatStreakDuration(current)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color.lerp(accent, ink, 0.2),
                    ),
                  ),
                  Text(
                    'Best ${formatStreakDuration(best)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xff687970),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statisticsCard(Habit habit) {
    final accent = categoryAccent(habit.category);
    return Card(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: accent.withValues(alpha: 0.20)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 23,
                  backgroundColor: accent.withValues(alpha: 0.13),
                  foregroundColor: accent,
                  child: Icon(categoryIcon(habit.category), size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(child: _habitHeading(habit, fontSize: 20)),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _habitMetric(
                      'Current',
                      formatStreakDuration(habit.elapsed(now)),
                      accent,
                    ),
                  ),
                  Expanded(
                    child: _habitMetric(
                      'Personal best',
                      formatStreakDuration(habit.longest(now)),
                      accent,
                    ),
                  ),
                  Expanded(
                    child: _habitMetric(
                      'Restarts',
                      '${habit.pastStreaks.length}',
                      accent,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Recent streaks',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
            const SizedBox(height: 12),
            _streakHistoryChart(habit, accent),
            if (habit.dailyCostCents > 0) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.savings_outlined, size: 18, color: accent),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      '€${habit.saved(now).toStringAsFixed(2)} estimated saved',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            const Divider(height: 1, color: Color(0xffe5ebe4)),
            if (habit.pastStreaks.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 14),
                child: Text(
                  'First streak in progress',
                  style: TextStyle(color: Color(0xff687970), fontSize: 13),
                ),
              )
            else
              ExpansionTile(
                key: PageStorageKey('streak-history-${habit.id}'),
                tilePadding: EdgeInsets.zero,
                initiallyExpanded: habit.pastStreaks.length <= 2,
                title: const Text(
                  'Streak history',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${habit.pastStreaks.length} completed streak${habit.pastStreaks.length == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 12),
                ),
                children: [
                  for (final streak in habit.pastStreaks)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(Icons.history, size: 20, color: accent),
                      title: Text(
                        formatStreakDuration(streak.duration),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        formatStreakRange(streak),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _habitMetric(String label, String value, Color accent) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color.lerp(accent, ink, 0.2),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xff687970)),
        ),
      ],
    ),
  );

  Widget _streakHistoryChart(Habit habit, Color accent) {
    final points = [
      for (final streak in habit.pastStreaks.take(4).toList().reversed)
        (
          streak.duration,
          formatDate(streak.end).substring(0, 5),
          formatStreakRange(streak),
        ),
      (habit.elapsed(now), 'Now', 'Current streak'),
    ];
    final maximum = points.fold<int>(
      0,
      (longest, point) =>
          point.$1.inMilliseconds > longest ? point.$1.inMilliseconds : longest,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (index, point) in points.indexed)
          Expanded(
            child: Tooltip(
              message: '${point.$3}: ${formatStreakDuration(point.$1)}',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formatStreakDuration(point.$1),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      height: maximum == 0
                          ? 3
                          : 3 + 72 * point.$1.inMilliseconds / maximum,
                      width: 42,
                      decoration: BoxDecoration(
                        color: index == points.length - 1
                            ? accent
                            : accent.withValues(alpha: 0.24),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      point.$2,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xff687970),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _milestones() => [
    if (habits.isEmpty) _empty(),
    for (final habit in habits) ...[
      _habitHeading(habit),
      const SizedBox(height: 12),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final day in milestones)
            Chip(
              backgroundColor: habit.longest(now).inDays >= day
                  ? const Color(0xffdcefe1)
                  : Colors.white,
              avatar: Icon(
                habit.longest(now).inDays >= day
                    ? Icons.emoji_events
                    : Icons.lock_outline,
                color: habit.longest(now).inDays >= day ? green : Colors.grey,
                size: 20,
              ),
              label: Text('$day ${day == 1 ? 'day' : 'days'}'),
            ),
        ],
      ),
      const SizedBox(height: 22),
    ],
  ];

  Widget _habitHeading(Habit habit, {double fontSize = 21}) {
    final additionalText = habitAdditionalText(habit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          habitTitle(habit),
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        if (additionalText.isNotEmpty)
          Text(
            additionalText,
            style: const TextStyle(fontSize: 14, color: Color(0xff687970)),
          ),
      ],
    );
  }
}

String formatDate(DateTime date) {
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String formatStreakDuration(Duration duration) {
  if (duration.inDays > 0) {
    return '${duration.inDays}d ${duration.inHours % 24}h';
  }
  if (duration.inHours > 0) {
    return '${duration.inHours}h ${duration.inMinutes % 60}m';
  }
  if (duration.inMinutes > 0) {
    return '${duration.inMinutes}m ${duration.inSeconds % 60}s';
  }
  return '${duration.inSeconds}s';
}

String formatStreakRange(Streak streak) {
  String clock(DateTime value) {
    final local = value.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  final startDate = formatDate(streak.start);
  final endDate = formatDate(streak.end);
  final end = startDate == endDate
      ? clock(streak.end)
      : '$endDate · ${clock(streak.end)}';
  return '$startDate · ${clock(streak.start)} – $end';
}

class HabitDraft {
  const HabitDraft(
    this.name,
    this.category,
    this.start,
    this.dailyCostCents,
    this.motivation,
  );
  final String name;
  final String category;
  final DateTime start;
  final int dailyCostCents;
  final String motivation;
}

class HabitForm extends StatefulWidget {
  const HabitForm({
    super.key,
    this.initialCategory = 'Alcohol',
    this.trackedCategories = const {},
  });
  final String initialCategory;
  final Set<String> trackedCategories;
  @override
  State<HabitForm> createState() => _HabitFormState();
}

class _HabitFormState extends State<HabitForm> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final cost = TextEditingController();
  final motivation = TextEditingController();
  late String category = widget.initialCategory;
  DateTime start = DateTime.now();

  @override
  void dispose() {
    name.dispose();
    cost.dispose();
    motivation.dispose();
    super.dispose();
  }

  Future<void> selectStart() async {
    final date = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(1970),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(start),
    );
    if (time == null || !mounted) return;
    setState(
      () => start = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    iconPadding: const EdgeInsets.fromLTRB(24, 22, 24, 10),
    icon: Center(
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: categoryAccent(category).withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Icon(
          categoryIcon(category),
          size: 34,
          color: categoryAccent(category),
        ),
      ),
    ),
    titlePadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    title: Text(
      category == 'Custom'
          ? 'Add a custom habit'
          : 'Track ${categoryLabel(category)}',
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    content: SizedBox(
      width: 420,
      child: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: category,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final item in categories)
                    DropdownMenuItem(
                      value: item,
                      enabled: !widget.trackedCategories.contains(item),
                      child: Text(
                        widget.trackedCategories.contains(item)
                            ? '${categoryLabel(item)} (tracked)'
                            : categoryLabel(item),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => category = value!),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: name,
                maxLength: 80,
                decoration: InputDecoration(
                  labelText: category == 'Custom'
                      ? 'Habit Name'
                      : 'Additional Text (optional)',
                ),
                validator: (value) =>
                    category == 'Custom' && value!.trim().isEmpty
                    ? 'Enter a habit name'
                    : null,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('Last occurrence'),
                subtitle: Text(
                  '${formatDate(start)} · ${TimeOfDay.fromDateTime(start).format(context)}',
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: selectStart,
              ),
              if (start.isAfter(DateTime.now()))
                const Text(
                  'Choose a date in the past.',
                  style: TextStyle(color: Colors.red),
                ),
              const SizedBox(height: 14),
              TextFormField(
                controller: cost,
                decoration: const InputDecoration(
                  labelText: 'Usual daily cost (optional)',
                  prefixText: '€ ',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) return null;
                  final amount = double.tryParse(value.replaceAll(',', '.'));
                  return amount == null ||
                          !amount.isFinite ||
                          amount < 0 ||
                          amount > 100000
                      ? 'Enter a valid daily cost'
                      : null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: motivation,
                maxLength: 1000,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Why you want to stop (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!formKey.currentState!.validate() ||
              start.isAfter(DateTime.now())) {
            return;
          }
          final amount = double.tryParse(cost.text.replaceAll(',', '.')) ?? 0;
          Navigator.pop(
            context,
            HabitDraft(
              name.text.trim().isEmpty
                  ? categoryLabel(category)
                  : name.text.trim(),
              category,
              start,
              (amount * 100).round(),
              motivation.text,
            ),
          );
        },
        child: const Text('Start tracking'),
      ),
    ],
  );
}
