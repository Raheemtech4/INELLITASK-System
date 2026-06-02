import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task_item.dart';
import '../services/app_settings_controller.dart';
import '../services/task_reminder_notifications.dart';
import '../services/task_voice_announcer.dart';
import '../widgets/intelli_task_brand.dart';

class SignedInPage extends StatefulWidget {
  const SignedInPage({
    super.key,
    required this.email,
    required this.name,
    required this.onBack,
    required this.onSignOut,
  });

  final String email;
  final String name;
  final VoidCallback onBack;
  final VoidCallback onSignOut;

  @override
  State<SignedInPage> createState() => _SignedInPageState();
}

class _SignedInPageState extends State<SignedInPage> {
  static const String _taskStoragePrefix = 'intellitask_tasks_';
  final List<TaskItem> _tasks = [];
  Timer? _deadlineRefreshTimer;
  final Set<String> _remindedTaskIds = <String>{};
  DateTime _selectedDate = DateTime.now();
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  int _selectedTabIndex = 0;
  TaskCategory? _taskCategoryFilter;
  TaskStatus? _taskStatusFilter;
  late final VoidCallback _settingsListener;

  String get _taskStorageKey =>
      '$_taskStoragePrefix${widget.email.toLowerCase()}';

  @override
  void initState() {
    super.initState();
    _settingsListener = () {
      unawaited(_syncScheduledRemindersFromSettings());
    };
    AppSettingsController.instance.addListener(_settingsListener);
    unawaited(_initializeSignedInState());
  }

  Future<void> _initializeSignedInState() async {
    await _restoreTasks();
    await _syncScheduledRemindersFromSettings();
    if (!mounted) return;

    _focusCalendarOnNearestTaskDate(alwaysFocus: true);
    _scheduleDeadlineRefresh();
    setState(() {});
  }

  @override
  void dispose() {
    AppSettingsController.instance.removeListener(_settingsListener);
    _deadlineRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _syncScheduledRemindersFromSettings() async {
    final notificationsEnabled =
        AppSettingsController.instance.value.notificationsEnabled;
    if (!notificationsEnabled) {
      await TaskReminderNotifications.instance.clearAll();
      return;
    }

    final permissionGranted = await TaskReminderNotifications.instance
        .ensurePermissions();
    if (!permissionGranted) {
      await TaskReminderNotifications.instance.clearAll();
      await AppSettingsController.instance.setNotificationsEnabled(false);
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Notification permission required. Please enable reminders from system settings.',
              ),
            ),
          );
      }
      return;
    }

    await TaskReminderNotifications.instance.rescheduleForTasks(_tasks);
  }

  Future<void> _restoreTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_taskStorageKey);
    if (raw == null || raw.isEmpty) return;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;

      final restored = <TaskItem>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final map = item.map((key, value) => MapEntry(key.toString(), value));
        restored.add(TaskItem.fromJson(map));
      }

      _tasks
        ..clear()
        ..addAll(restored);
      _tasks.sort((a, b) => a.dueAt.compareTo(b.dueAt));
      _syncReminderState();
    } catch (_) {}
  }

  Future<void> _persistTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode(
      _tasks.map((task) => task.toJson()).toList(growable: false),
    );
    await prefs.setString(_taskStorageKey, payload);
    await _syncScheduledRemindersFromSettings();
  }

  void _showDueTaskReminder(TaskItem task) {
    if (!mounted) return;
    if (!AppSettingsController.instance.value.notificationsEnabled) return;

    unawaited(
      TaskReminderNotifications.instance.showSimpleDueNow(
        taskId: task.id,
        taskTitle: task.title,
      ),
    );
  }

  void _fireDueTaskReminders() {
    if (!AppSettingsController.instance.value.notificationsEnabled) return;
    final now = DateTime.now();
    final dueTasks =
        _tasks
            .where(
              (task) =>
                  !task.isDone &&
                  !task.dueAt.isAfter(now) &&
                  !_remindedTaskIds.contains(task.id),
            )
            .toList()
          ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

    for (final task in dueTasks) {
      _remindedTaskIds.add(task.id);
      _showDueTaskReminder(task);
    }
  }

  Future<void> _openSettingsSheet() async {
    final settingsController = AppSettingsController.instance;
    var notificationsEnabled = settingsController.value.notificationsEnabled;
    var themeMode = settingsController.value.themeMode;
    var voicePreference = settingsController.value.voicePreference;
    var voiceSpeed = settingsController.value.voiceSpeed;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Settings',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Notifications'),
                        subtitle: const Text('Turn task reminders on or off'),
                        value: notificationsEnabled,
                        onChanged: (value) async {
                          setSheetState(() => notificationsEnabled = value);
                          await settingsController.setNotificationsEnabled(
                            value,
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Theme',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_rounded),
                            label: Text('Light'),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_rounded),
                            label: Text('Dark'),
                          ),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (selection) async {
                          final mode = selection.first;
                          setSheetState(() => themeMode = mode);
                          await settingsController.setThemeMode(mode);
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Voice Reminder',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<VoicePreference>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<VoicePreference>(
                            value: VoicePreference.auto,
                            icon: Icon(Icons.auto_awesome_rounded),
                            label: Text('Auto'),
                          ),
                          ButtonSegment<VoicePreference>(
                            value: VoicePreference.male,
                            icon: Icon(Icons.record_voice_over_rounded),
                            label: Text('Male'),
                          ),
                          ButtonSegment<VoicePreference>(
                            value: VoicePreference.female,
                            icon: Icon(Icons.record_voice_over_rounded),
                            label: Text('Female'),
                          ),
                          ButtonSegment<VoicePreference>(
                            value: VoicePreference.system,
                            icon: Icon(Icons.phone_iphone_rounded),
                            label: Text('Device'),
                          ),
                        ],
                        selected: {voicePreference},
                        onSelectionChanged: (selection) async {
                          final selected = selection.first;
                          setSheetState(() => voicePreference = selected);
                          await settingsController.setVoicePreference(selected);
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Voice speed',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                          Text(
                            '${voiceSpeed.toStringAsFixed(2)}x',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      Slider.adaptive(
                        value: voiceSpeed,
                        min: AppSettingsController.minVoiceSpeed,
                        max: AppSettingsController.maxVoiceSpeed,
                        divisions: 9,
                        label: '${voiceSpeed.toStringAsFixed(2)}x',
                        onChanged: (value) {
                          setSheetState(() => voiceSpeed = value);
                        },
                        onChangeEnd: (value) async {
                          await settingsController.setVoiceSpeed(value);
                        },
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            await settingsController.setVoiceSpeed(voiceSpeed);
                            final ok = await TaskVoiceAnnouncer.instance
                                .previewVoice();
                            if (!context.mounted || ok) return;
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                const SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  content: Text(
                                    'Voice preview unavailable on this device.',
                                  ),
                                ),
                              );
                          },
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Preview voice'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _syncReminderState() {
    final existingTaskIds = _tasks.map((task) => task.id).toSet();
    _remindedTaskIds.removeWhere((taskId) => !existingTaskIds.contains(taskId));

    for (final task in _tasks) {
      if (task.isDone || task.dueAt.isAfter(DateTime.now())) {
        _remindedTaskIds.remove(task.id);
      }
    }
  }

  int get _completedCount => _tasks
      .where((task) => _autoStatusForTask(task) == TaskStatus.completed)
      .length;
  int get _activeCount => _tasks
      .where((task) => _autoStatusForTask(task) == TaskStatus.active)
      .length;
  int get _incompleteCount => _tasks
      .where((task) => _autoStatusForTask(task) == TaskStatus.incomplete)
      .length;

  double get _completionProgress {
    if (_tasks.isEmpty) return 0;
    return _completedCount / _tasks.length;
  }

  double get _abilityProgress => _completionProgress;

  String _abilityLabel(double value) {
    if (value >= 0.8) return 'Excellent';
    if (value >= 0.55) return 'Good';
    if (value > 0) return 'Improving';
    return 'Start tasks to measure';
  }

  DateTime _weekStart(DateTime date) {
    final d = _dateOnly(date);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  double _completionRateBetween(
    DateTime startInclusive,
    DateTime endExclusive,
  ) {
    final tasksInRange = _tasks
        .where(
          (task) =>
              !task.dueAt.isBefore(startInclusive) &&
              task.dueAt.isBefore(endExclusive),
        )
        .toList();
    if (tasksInRange.isEmpty) return 0;

    final completed = tasksInRange
        .where((task) => _autoStatusForTask(task) == TaskStatus.completed)
        .length;
    return completed / tasksInRange.length;
  }

  double get _weeklyImprovementDelta {
    final now = DateTime.now();
    final thisWeekStart = _weekStart(now);
    final nextWeekStart = thisWeekStart.add(const Duration(days: 7));
    final prevWeekStart = thisWeekStart.subtract(const Duration(days: 7));

    final thisWeekRate = _completionRateBetween(thisWeekStart, nextWeekStart);
    final prevWeekRate = _completionRateBetween(prevWeekStart, thisWeekStart);

    return thisWeekRate - prevWeekRate;
  }

  DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  bool _isSameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  List<TaskItem> get _selectedDateTasks {
    final selected = _dateOnly(_selectedDate);
    final tasks = _tasks
        .where((task) => _isSameDate(_dateOnly(task.dueAt), selected))
        .toList();
    tasks.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return tasks;
  }

  int get _selectedDateCompletedCount => _selectedDateTasks
      .where((task) => _autoStatusForTask(task) == TaskStatus.completed)
      .length;

  int get _selectedDateRemainingCount => _selectedDateTasks
      .where((task) => _autoStatusForTask(task) != TaskStatus.completed)
      .length;

  Future<void> _addTask() async {
    final task = await showModalBottomSheet<TaskItem>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => const _AddTaskSheet(),
    );

    if (task == null || !mounted) return;

    setState(() {
      _tasks.add(task);
      _tasks.sort((a, b) => a.dueAt.compareTo(b.dueAt));
      _focusCalendarOnNearestTaskDate(alwaysFocus: true);
    });
    _scheduleDeadlineRefresh();
    unawaited(_persistTasks());
  }

  void _setTaskDone(TaskItem task, bool done) {
    setState(() {
      final index = _tasks.indexWhere((item) => item.id == task.id);
      if (index == -1) return;
      _tasks[index] = _tasks[index].copyWith(isDone: done);
    });
    _scheduleDeadlineRefresh();
    unawaited(_persistTasks());
  }

  void _setTaskActive(TaskItem task) {
    setState(() {
      final index = _tasks.indexWhere((item) => item.id == task.id);
      if (index == -1) return;
      final now = DateTime.now();
      final current = _tasks[index];
      final activeDueAt = current.dueAt.isAfter(now)
          ? current.dueAt
          : now.add(const Duration(hours: 1));
      _tasks[index] = current.copyWith(isDone: false, dueAt: activeDueAt);
      _tasks.sort((a, b) => a.dueAt.compareTo(b.dueAt));
      _focusCalendarOnNearestTaskDate(alwaysFocus: true);
    });
    _scheduleDeadlineRefresh();
    unawaited(_persistTasks());
  }

  Future<void> _extendTaskDeadline(TaskItem task) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: task.dueAt,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(task.dueAt),
      orientation: Orientation.portrait,
    );
    if (pickedTime == null || !mounted) return;

    final extendedDateTime = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );

    setState(() {
      final index = _tasks.indexWhere((item) => item.id == task.id);
      if (index == -1) return;
      _tasks[index] = _tasks[index].copyWith(
        dueAt: extendedDateTime,
        isDone: false,
      );
      _tasks.sort((a, b) => a.dueAt.compareTo(b.dueAt));
      _focusCalendarOnNearestTaskDate(alwaysFocus: true);
    });
    _scheduleDeadlineRefresh();
    unawaited(_persistTasks());
  }

  void _deleteTask(TaskItem task) {
    setState(() {
      _tasks.removeWhere((item) => item.id == task.id);
      _focusCalendarOnNearestTaskDate();
    });
    _scheduleDeadlineRefresh();
    unawaited(_persistTasks());
  }

  DateTime _nearestTaskDate() {
    final now = DateTime.now();
    TaskItem? nearestUpcoming;
    TaskItem? latestPast;

    for (final task in _tasks) {
      if (task.dueAt.isAfter(now)) {
        if (nearestUpcoming == null ||
            task.dueAt.isBefore(nearestUpcoming.dueAt)) {
          nearestUpcoming = task;
        }
      } else {
        if (latestPast == null || task.dueAt.isAfter(latestPast.dueAt)) {
          latestPast = task;
        }
      }
    }

    final candidate = nearestUpcoming ?? latestPast;
    if (candidate == null) return _dateOnly(DateTime.now());
    return _dateOnly(candidate.dueAt);
  }

  void _focusCalendarOnNearestTaskDate({bool alwaysFocus = false}) {
    if (_tasks.isEmpty) {
      _selectedDate = _dateOnly(DateTime.now());
      _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
      return;
    }

    final hasTasksOnSelectedDate = _tasks.any(
      (task) => _isSameDate(task.dueAt, _selectedDate),
    );
    if (!alwaysFocus && hasTasksOnSelectedDate) return;

    _selectedDate = _nearestTaskDate();
    _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
  }

  void _goToPreviousMonth() {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1);
      _selectedDate = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    });
  }

  void _goToNextMonth() {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1);
      _selectedDate = DateTime(_visibleMonth.year, _visibleMonth.month, 1);
    });
  }

  Widget _buildCalendarPanel(
    BuildContext context,
    ColorScheme scheme,
    MaterialLocalizations localizations,
  ) {
    final selectedDateTasks = _selectedDateTasks;
    final selectedDateLabel = localizations.formatMediumDate(_selectedDate);
    final markedDates = _tasks.map((task) => _dateOnly(task.dueAt)).toSet();

    return Container(
      decoration: _premiumSurfaceDecoration(scheme, accent: scheme.primary),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.calendar_month_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Task Calendar',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Tap a day to review your workload.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _MiniTaskCalendar(
              visibleMonth: _visibleMonth,
              selectedDate: _selectedDate,
              markedDates: markedDates,
              onPreviousMonth: _goToPreviousMonth,
              onNextMonth: _goToNextMonth,
              onDateSelected: (value) {
                setState(() {
                  _selectedDate = _dateOnly(value);
                  _visibleMonth = DateTime(value.year, value.month);
                });
              },
            ),
            const SizedBox(height: 10),
            Text(
              'Date: $selectedDateLabel',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MetricChip(
                  label: 'Done',
                  value: _selectedDateCompletedCount.toString(),
                  status: TaskStatus.completed,
                  icon: Icons.task_alt_rounded,
                ),
                _MetricChip(
                  label: 'Remaining',
                  value: _selectedDateRemainingCount.toString(),
                  status: TaskStatus.active,
                  icon: Icons.pending_actions_rounded,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (selectedDateTasks.isEmpty)
              Text(
                'No tasks on this date.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              )
            else
              ...selectedDateTasks.take(5).map((task) {
                final status = _autoStatusForTask(task);
                final statusColor = _statusForegroundColor(status, scheme);
                final dueTime = localizations.formatTimeOfDay(
                  TimeOfDay.fromDateTime(task.dueAt),
                );

                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Icon(Icons.circle, size: 10, color: statusColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${task.title} • $dueTime',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildAbilityPanel(BuildContext context, ColorScheme scheme) {
    final ability = _abilityProgress;
    final improvement = _weeklyImprovementDelta;
    final trendUp = improvement > 0.0001;
    final trendDown = improvement < -0.0001;
    final trendColor = trendUp
        ? scheme.primary
        : trendDown
        ? scheme.error
        : scheme.onSurfaceVariant;
    final trendIcon = trendUp
        ? Icons.trending_up_rounded
        : trendDown
        ? Icons.trending_down_rounded
        : Icons.trending_flat_rounded;
    final trendLabel = trendUp
        ? 'Improving this week'
        : trendDown
        ? 'Needs focus this week'
        : 'Stable this week';

    return Container(
      decoration: _premiumSurfaceDecoration(scheme, accent: scheme.secondary),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.secondary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    size: 18,
                    color: scheme.secondary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Abilities',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Live confidence view based on your current tasks.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: scheme.secondary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.workspace_premium_rounded,
                    size: 18,
                    color: scheme.secondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ability • ${_abilityLabel(ability)}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Text(
                  '${(ability * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    color: scheme.secondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: ability,
                minHeight: 10,
                color: scheme.secondary,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: trendColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: trendColor.withValues(alpha: 0.30)),
              ),
              child: Row(
                children: [
                  Icon(trendIcon, color: trendColor, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      trendLabel,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: trendColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${improvement >= 0 ? '+' : ''}${(improvement * 100).toStringAsFixed(0)}%',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: trendColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _scheduleDeadlineRefresh() {
    _deadlineRefreshTimer?.cancel();
    _syncReminderState();
    _fireDueTaskReminders();

    final now = DateTime.now();
    DateTime? nextDueAt;

    for (final task in _tasks) {
      if (task.isDone ||
          _remindedTaskIds.contains(task.id) ||
          !task.dueAt.isAfter(now)) {
        continue;
      }
      if (nextDueAt == null || task.dueAt.isBefore(nextDueAt)) {
        nextDueAt = task.dueAt;
      }
    }

    if (nextDueAt == null) return;

    _deadlineRefreshTimer = Timer(nextDueAt.difference(now), () {
      if (!mounted) return;
      _fireDueTaskReminders();
      setState(() {});
      _scheduleDeadlineRefresh();
    });
  }

  // ── Welcome Header ────────────────────────────────────────
  Widget _buildWelcomeHeader(
    BuildContext context,
    ColorScheme scheme,
    MaterialLocalizations localizations,
    bool isSmallPhone,
  ) {
    final initial = widget.name.isNotEmpty ? widget.name[0].toUpperCase() : '?';
    final headerText = scheme.brightness == Brightness.dark
        ? const Color(0xFFF7F9FF)
        : scheme.onPrimary;
    final headerMuted = scheme.brightness == Brightness.dark
        ? const Color(0xFFB7C4EA)
        : scheme.onPrimary.withValues(alpha: 0.8);
    final avatarFill = scheme.brightness == Brightness.dark
        ? const Color(0xFF18223A)
        : Colors.white.withValues(alpha: 0.22);
    final avatarBorder = scheme.brightness == Brightness.dark
        ? scheme.secondary.withValues(alpha: 0.44)
        : Colors.white.withValues(alpha: 0.5);
    final progressTrack = scheme.brightness == Brightness.dark
        ? scheme.onSurface.withValues(alpha: 0.22)
        : Colors.white.withValues(alpha: 0.25);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isSmallPhone ? 16 : 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [
            scheme.primaryContainer,
            Color.lerp(scheme.surfaceContainerHighest, scheme.primary, 0.18)!,
            Color.lerp(scheme.surfaceContainerHighest, scheme.secondary, 0.1)!,
          ],
          stops: const [0.0, 0.5, 1.0],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.2),
            blurRadius: 28,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back 👋',
                      style: TextStyle(
                        color: headerMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.name,
                      style: TextStyle(
                        color: headerText,
                        fontSize: isSmallPhone ? 20 : 23,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: avatarFill,
                  border: Border.all(color: avatarBorder, width: 2),
                ),
                child: Center(
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: headerText,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_rounded,
                color: Color(0xFFB7C4EA),
                size: 13,
              ),
              const SizedBox(width: 5),
              Text(
                localizations.formatFullDate(DateTime.now()),
                style: TextStyle(color: headerMuted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Overall Completion',
                style: TextStyle(
                  color: headerMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                '${(100 * _completionProgress).toStringAsFixed(0)}%',
                style: TextStyle(
                  color: headerText,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: _completionProgress,
              minHeight: 8,
              color: scheme.secondary,
              backgroundColor: progressTrack,
            ),
          ),
        ],
      ),
    );
  }

  // ── Stat Card ────────────────────────────────────────────────
  Widget _buildStatCard(
    BuildContext context,
    ColorScheme scheme,
    String label,
    int count,
    Color color,
    IconData icon, {
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 8),
              Text(
                '$count',
                style: TextStyle(
                  color: color,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Today's Tasks card ───────────────────────────────────────
  Widget _buildTodaySection(
    BuildContext context,
    ColorScheme scheme,
    MaterialLocalizations localizations,
    bool isSmallPhone,
  ) {
    final now = DateTime.now();
    final todayTasks = _tasks.where((t) => _isSameDate(t.dueAt, now)).toList()
      ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.today_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    "Today's Tasks",
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _selectedTabIndex = 2),
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'View All',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (todayTasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: scheme.onSurfaceVariant,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'No tasks scheduled for today',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...todayTasks.take(4).map((task) {
                final status = _autoStatusForTask(task);
                final dot = _statusContainerColor(status, scheme);
                final dueTime = localizations.formatTimeOfDay(
                  TimeOfDay.fromDateTime(task.dueAt),
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: dot,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          task.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        dueTime,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            if (todayTasks.length > 4)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '+${todayTasks.length - 4} more',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── Upcoming Tasks card ──────────────────────────────────────
  Widget _buildUpcomingSection(
    BuildContext context,
    ColorScheme scheme,
    MaterialLocalizations localizations,
  ) {
    final now = DateTime.now();
    final upcoming =
        _tasks
            .where((t) => t.dueAt.isAfter(now) && !_isSameDate(t.dueAt, now))
            .toList()
          ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    if (upcoming.isEmpty) return const SizedBox.shrink();

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.secondary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.upcoming_rounded,
                    size: 18,
                    color: scheme.secondary,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Upcoming',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...upcoming.take(3).map((task) {
              final dueDate = localizations.formatShortDate(task.dueAt);
              final dueTime = localizations.formatTimeOfDay(
                TimeOfDay.fromDateTime(task.dueAt),
              );
              final catColor = _categoryColor(
                _inferCategoryFromTitle(task.title),
              );
              final catIcon = _categoryIcon(
                _inferCategoryFromTitle(task.title),
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: catColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(catIcon, size: 18, color: catColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '$dueDate  •  $dueTime',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // ── Home Tab ─────────────────────────────────────────────────
  Widget _buildHomeTab(
    BuildContext context,
    ColorScheme scheme,
    MaterialLocalizations localizations,
    bool isSmallPhone,
  ) {
    final p = isSmallPhone ? 12.0 : 14.0;
    return ListView(
      padding: EdgeInsets.fromLTRB(p, p, p, 24),
      children: [
        _buildWelcomeHeader(context, scheme, localizations, isSmallPhone),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _buildStatCard(
                context,
                scheme,
                'Completed',
                _completedCount,
                _statusContainerColor(TaskStatus.completed, scheme),
                Icons.task_alt_rounded,
                onTap: () => setState(() {
                  _selectedTabIndex = 2;
                  _taskStatusFilter = TaskStatus.completed;
                  _taskCategoryFilter = null;
                }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildStatCard(
                context,
                scheme,
                'Active Tasks',
                _activeCount,
                _statusContainerColor(TaskStatus.active, scheme),
                Icons.pending_actions_rounded,
                onTap: () => setState(() {
                  _selectedTabIndex = 2;
                  _taskStatusFilter = TaskStatus.active;
                  _taskCategoryFilter = null;
                }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildStatCard(
                context,
                scheme,
                'Incomplete',
                _incompleteCount,
                _statusContainerColor(TaskStatus.incomplete, scheme),
                Icons.schedule_rounded,
                onTap: () => setState(() {
                  _selectedTabIndex = 2;
                  _taskStatusFilter = TaskStatus.incomplete;
                  _taskCategoryFilter = null;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _addTask,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.add_task_rounded, size: 20),
            label: const Text(
              'Add New Task',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _buildTodaySection(context, scheme, localizations, isSmallPhone),
        const SizedBox(height: 12),
        _buildUpcomingSection(context, scheme, localizations),
      ],
    );
  }

  // ── Calendar Tab ─────────────────────────────────────────────
  Widget _buildCalendarTab(
    BuildContext context,
    ColorScheme scheme,
    MaterialLocalizations localizations,
    bool isSmallPhone,
  ) {
    final p = isSmallPhone ? 12.0 : 14.0;
    return ListView(
      padding: EdgeInsets.fromLTRB(p, p, p, 24),
      children: [_buildCalendarPanel(context, scheme, localizations)],
    );
  }

  // ── Tasks Tab ────────────────────────────────────────────────
  Widget _buildTasksTab(
    BuildContext context,
    ColorScheme scheme,
    bool isSmallPhone,
  ) {
    // Apply status filter first
    final statusFiltered = _taskStatusFilter == null
        ? _tasks
        : _tasks
              .where((t) => _autoStatusForTask(t) == _taskStatusFilter)
              .toList();

    final grouped = _groupTasksByCategory(statusFiltered);
    final filtered = _taskCategoryFilter == null
        ? grouped
        : {
            if (grouped.containsKey(_taskCategoryFilter))
              _taskCategoryFilter!: grouped[_taskCategoryFilter]!,
          };
    final p = isSmallPhone ? 12.0 : 14.0;

    return ListView(
      padding: EdgeInsets.fromLTRB(p, p, p, 24),
      children: [
        // ── Status filter chips ──────────────────────────────────
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              FilterChip(
                label: const Text('All Status'),
                selected: _taskStatusFilter == null,
                onSelected: (_) => setState(() => _taskStatusFilter = null),
              ),
              const SizedBox(width: 6),
              ...TaskStatus.values.map((status) {
                final sel = _taskStatusFilter == status;
                final color = _statusContainerColor(status, scheme);
                final icon = status == TaskStatus.completed
                    ? Icons.task_alt_rounded
                    : status == TaskStatus.active
                    ? Icons.pending_actions_rounded
                    : Icons.schedule_rounded;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(_statusLabel(status)),
                    avatar: Icon(
                      icon,
                      size: 16,
                      color: sel ? Colors.white : color,
                    ),
                    selected: sel,
                    selectedColor: color,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      color: sel ? Colors.white : null,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) =>
                        setState(() => _taskStatusFilter = sel ? null : status),
                  ),
                );
              }),
            ],
          ),
        ),
        // ── Category filter chips ────────────────────────────────
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              FilterChip(
                label: const Text('All'),
                selected: _taskCategoryFilter == null,
                onSelected: (_) => setState(() => _taskCategoryFilter = null),
              ),
              const SizedBox(width: 6),
              ...TaskCategory.values.map((cat) {
                final sel = _taskCategoryFilter == cat;
                final color = _categoryColor(cat);
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(_categoryLabel(cat)),
                    avatar: Icon(
                      _categoryIcon(cat),
                      size: 16,
                      color: sel ? Colors.white : color,
                    ),
                    selected: sel,
                    selectedColor: color,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      color: sel ? Colors.white : null,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) =>
                        setState(() => _taskCategoryFilter = sel ? null : cat),
                  ),
                );
              }),
            ],
          ),
        ),
        if (_tasks.isEmpty)
          const SizedBox.shrink()
        else if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                Icon(
                  Icons.filter_list_off_rounded,
                  size: 44,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                Text(
                  'No ${_taskStatusFilter != null ? _statusLabel(_taskStatusFilter!) : ''}'
                  '${_taskStatusFilter != null && _taskCategoryFilter != null ? ' · ' : ''}'
                  '${_taskCategoryFilter != null ? _categoryLabel(_taskCategoryFilter!) : ''} tasks',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          )
        else
          ...filtered.entries.map(
            (entry) => _TaskCategorySection(
              category: entry.key,
              tasks: entry.value,
              onSetDone: _setTaskDone,
              onSetActive: _setTaskActive,
              onExtendDeadline: _extendTaskDeadline,
              onDelete: _deleteTask,
            ),
          ),
      ],
    );
  }

  // ── Insights Tab ─────────────────────────────────────────────
  Widget _buildInsightsTab(
    BuildContext context,
    ColorScheme scheme,
    bool isSmallPhone,
  ) {
    final p = isSmallPhone ? 12.0 : 14.0;
    return ListView(
      padding: EdgeInsets.fromLTRB(p, p, p, 24),
      children: [
        Container(
          decoration: _premiumSurfaceDecoration(scheme, accent: scheme.primary),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [scheme.primary, scheme.secondary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      widget.name.isNotEmpty
                          ? widget.name[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.name,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.email,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: widget.onSignOut,
                  icon: const Icon(Icons.logout_rounded, size: 16),
                  label: const Text('Sign out', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildAbilityPanel(context, scheme),
        const SizedBox(height: 12),
        _PerformanceGraphCard(tasks: _tasks),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final localizations = MaterialLocalizations.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isSmallPhone = screenWidth < 380;

    const tabLabels = ['Home', 'Calendar', 'Tasks', 'Insights'];

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
        ),
        title: const IntelliTaskBrand(compact: true, large: false),
        actions: [
          IconButton(
            onPressed: _openSettingsSheet,
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
          ),
          IconButton(
            onPressed: _addTask,
            icon: const Icon(Icons.add_task_rounded),
            tooltip: 'Add new task',
          ),
          if (_selectedTabIndex == 3)
            IconButton(
              onPressed: widget.onSignOut,
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Sign out',
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedTabIndex,
        onDestinationSelected: (i) => setState(() => _selectedTabIndex = i),
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: tabLabels[0],
          ),
          NavigationDestination(
            icon: const Icon(Icons.calendar_month_outlined),
            selectedIcon: const Icon(Icons.calendar_month_rounded),
            label: tabLabels[1],
          ),
          NavigationDestination(
            icon: const Icon(Icons.task_outlined),
            selectedIcon: const Icon(Icons.task_rounded),
            label: tabLabels[2],
          ),
          NavigationDestination(
            icon: const Icon(Icons.insights_outlined),
            selectedIcon: const Icon(Icons.insights_rounded),
            label: tabLabels[3],
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _selectedTabIndex,
          children: [
            _buildHomeTab(context, scheme, localizations, isSmallPhone),
            _buildCalendarTab(context, scheme, localizations, isSmallPhone),
            _buildTasksTab(context, scheme, isSmallPhone),
            _buildInsightsTab(context, scheme, isSmallPhone),
          ],
        ),
      ),
    );
  }
}

Map<TaskCategory, List<TaskItem>> _groupTasksByCategory(List<TaskItem> tasks) {
  final map = <TaskCategory, List<TaskItem>>{};
  for (final task in tasks) {
    final inferredCategory = _inferCategoryFromTitle(task.title);
    map.putIfAbsent(inferredCategory, () => []).add(task);
  }
  final ordered = <TaskCategory, List<TaskItem>>{};
  for (final category in TaskCategory.values) {
    final categoryTasks = map[category];
    if (categoryTasks == null || categoryTasks.isEmpty) continue;
    categoryTasks.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    ordered[category] = categoryTasks;
  }
  return ordered;
}

String _categoryLabel(TaskCategory category) {
  switch (category) {
    case TaskCategory.study:
      return 'Study';
    case TaskCategory.work:
      return 'Work';
    case TaskCategory.travel:
      return 'Travel';
    case TaskCategory.personal:
      return 'Personal';
    case TaskCategory.health:
      return 'Health';
    case TaskCategory.finance:
      return 'Finance';
    case TaskCategory.other:
      return 'Other';
  }
}

IconData _categoryIcon(TaskCategory category) {
  switch (category) {
    case TaskCategory.study:
      return Icons.school_outlined;
    case TaskCategory.work:
      return Icons.work_outline_rounded;
    case TaskCategory.travel:
      return Icons.flight_takeoff_rounded;
    case TaskCategory.personal:
      return Icons.person_outline_rounded;
    case TaskCategory.health:
      return Icons.health_and_safety_outlined;
    case TaskCategory.finance:
      return Icons.account_balance_wallet_outlined;
    case TaskCategory.other:
      return Icons.category_outlined;
  }
}

Color _categoryColor(TaskCategory category) {
  switch (category) {
    case TaskCategory.study:
      return const Color(0xFF6282FF);
    case TaskCategory.work:
      return const Color(0xFF7F6BFF);
    case TaskCategory.travel:
      return const Color(0xFF4AD7FF);
    case TaskCategory.personal:
      return const Color(0xFF12D1C6);
    case TaskCategory.health:
      return const Color(0xFF35D8A9);
    case TaskCategory.finance:
      return const Color(0xFF8A7CFF);
    case TaskCategory.other:
      return const Color(0xFF7F93BE);
  }
}

String _statusLabel(TaskStatus status) {
  switch (status) {
    case TaskStatus.completed:
      return 'Completed';
    case TaskStatus.active:
      return 'Active Tasks';
    case TaskStatus.incomplete:
      return 'Incomplete';
  }
}

Color _statusContainerColor(TaskStatus status, ColorScheme scheme) {
  switch (status) {
    case TaskStatus.completed:
      return const Color(0xFF22CFA4);
    case TaskStatus.active:
      return const Color(0xFF4C74FF);
    case TaskStatus.incomplete:
      return const Color(0xFFFF6B86);
  }
}

Color _statusForegroundColor(TaskStatus status, ColorScheme scheme) {
  return Colors.white;
}

BoxDecoration _premiumSurfaceDecoration(
  ColorScheme scheme, {
  Color? accent,
  double radius = 20,
}) {
  final glow = accent ?? Color.lerp(scheme.primary, scheme.secondary, 0.45)!;
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: LinearGradient(
      colors: [
        scheme.surfaceContainerHighest,
        Color.lerp(scheme.surface, scheme.primaryContainer, 0.24)!,
        Color.lerp(scheme.surface, scheme.secondaryContainer, 0.12)!,
      ],
      stops: const [0.0, 0.58, 1.0],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    border: Border.all(
      color: (accent ?? scheme.outlineVariant).withValues(
        alpha: accent == null ? 1 : 0.26,
      ),
    ),
    boxShadow: [
      BoxShadow(
        color: glow.withValues(
          alpha: scheme.brightness == Brightness.dark ? 0.14 : 0.08,
        ),
        blurRadius: 24,
        offset: const Offset(0, 14),
      ),
    ],
  );
}

TaskCategory _inferCategoryFromTitle(String title) {
  final normalizedText = _normalizeText(title);
  if (normalizedText.isEmpty) return TaskCategory.other;

  final tokens = normalizedText
      .split(' ')
      .where((token) => token.isNotEmpty)
      .toList();

  final categoryKeywords = <TaskCategory, List<String>>{
    TaskCategory.study: const [
      'study',
      'studies',
      'studying',
      'read',
      'reading',
      'book',
      'books',
      'chapter',
      'chapters',
      'notes',
      'exam',
      'assignment',
      'homework',
      'course',
      'class',
      'lecture',
      'learn',
      'revision',
      'research',
      'school',
      'college',
      'university',
      'training',
      'edu',
    ],
    TaskCategory.work: const [
      'meeting',
      'client',
      'project',
      'office',
      'report',
      'email',
      'emails',
      'presentation',
      'presentation deck',
      'work',
      'deadline',
      'sprint',
      'product',
      'manager',
      'team',
      'deploy',
      'code',
      'review',
    ],
    TaskCategory.travel: const [
      'travel',
      'travling',
      'travelling',
      'traveling',
      'trip',
      'flight',
      'train',
      'hotel',
      'visa',
      'journey',
      'booking',
      'ticket',
      'airport',
      'tour',
      'vacation',
      'bus',
    ],
    TaskCategory.personal: const [
      'family',
      'home',
      'personal',
      'shopping',
      'call',
      'birthday',
      'friend',
      'clean',
      'groceries',
      'house',
      'errand',
      'self',
    ],
    TaskCategory.health: const [
      'doctor',
      'gym',
      'workout',
      'medicine',
      'health',
      'walk',
      'sleep',
      'diet',
      'hospital',
      'checkup',
      'yoga',
      'exercise',
    ],
    TaskCategory.finance: const [
      'bill',
      'payment',
      'bank',
      'budget',
      'finance',
      'tax',
      'salary',
      'invoice',
      'money',
      'expense',
      'emi',
      'loan',
      'rent',
    ],
  };

  TaskCategory bestCategory = TaskCategory.other;
  double bestScore = 0;

  for (final entry in categoryKeywords.entries) {
    double score = 0;
    for (final keyword in entry.value) {
      final key = _normalizeText(keyword);
      if (key.isEmpty) continue;

      if (key.contains(' ')) {
        if (normalizedText.contains(key)) {
          score += 3.2;
        }
        continue;
      }

      for (final token in tokens) {
        if (token == key) {
          score += 3;
        } else if (_isNearMatch(token, key)) {
          score += 1.4;
        }
      }
    }

    if (score > bestScore) {
      bestScore = score;
      bestCategory = entry.key;
    }
  }

  return bestScore > 0 ? bestCategory : TaskCategory.other;
}

String _normalizeText(String value) {
  final lowercase = value.toLowerCase();
  return lowercase
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

bool _isNearMatch(String a, String b) {
  if (a.length < 4 || b.length < 4) return false;
  final diff = (a.length - b.length).abs();
  if (diff > 2) return false;

  final distance = _levenshteinDistance(a, b);
  final maxAllowed = a.length >= 8 || b.length >= 8 ? 2 : 1;
  return distance <= maxAllowed;
}

int _levenshteinDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  var previous = List<int>.generate(b.length + 1, (i) => i);

  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, 0);
    current[0] = i;

    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final insertion = current[j - 1] + 1;
      final deletion = previous[j] + 1;
      final substitution = previous[j - 1] + cost;
      current[j] = insertion < deletion
          ? (insertion < substitution ? insertion : substitution)
          : (deletion < substitution ? deletion : substitution);
    }

    previous = current;
  }

  return previous.last;
}

TaskStatus _autoStatusForTask(TaskItem task) {
  if (task.isDone) return TaskStatus.completed;
  if (DateTime.now().isAfter(task.dueAt)) return TaskStatus.incomplete;
  return TaskStatus.active;
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    required this.status,
    required this.icon,
  });

  final String label;
  final String value;
  final TaskStatus status;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final backgroundColor = _statusContainerColor(status, scheme);
    final foregroundColor = _statusForegroundColor(status, scheme);
    final isSmallPhone = MediaQuery.sizeOf(context).width < 380;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isSmallPhone ? 10 : 12,
        vertical: isSmallPhone ? 8 : 10,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: isSmallPhone ? 16 : 18, color: foregroundColor),
          SizedBox(width: isSmallPhone ? 6 : 8),
          Text(
            '$label: $value',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: foregroundColor,
              fontSize: isSmallPhone ? 12 : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _PerformanceGraphCard extends StatefulWidget {
  const _PerformanceGraphCard({required this.tasks});

  final List<TaskItem> tasks;

  @override
  State<_PerformanceGraphCard> createState() => _PerformanceGraphCardState();
}

class _PerformanceGraphCardState extends State<_PerformanceGraphCard> {
  int _period = 0; // 0=weekly 1=monthly 2=yearly

  static const _completedColor = Color(0xFF22CFA4);
  static const _incompleteColor = Color(0xFFFF6B86);

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  List<({String label, int completed, int incomplete})> _computeData() {
    final now = DateTime.now();
    final today = _dateOnly(now);
    if (_period == 0) {
      const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return List.generate(7, (i) {
        final day = today.subtract(Duration(days: 6 - i));
        final ts = widget.tasks.where((t) => _dateOnly(t.dueAt) == day);
        return (
          label: dayNames[day.weekday - 1],
          completed: ts.where((t) => t.isDone).length,
          incomplete: ts.where((t) => !t.isDone).length,
        );
      });
    } else if (_period == 1) {
      return List.generate(4, (i) {
        final weekEnd = today.subtract(Duration(days: (3 - i) * 7));
        final weekStart = weekEnd.subtract(const Duration(days: 6));
        final ts = widget.tasks.where((t) {
          final d = _dateOnly(t.dueAt);
          return !d.isBefore(weekStart) && !d.isAfter(weekEnd);
        });
        return (
          label: 'Wk ${i + 1}',
          completed: ts.where((t) => t.isDone).length,
          incomplete: ts.where((t) => !t.isDone).length,
        );
      });
    } else {
      const monthNames = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return List.generate(12, (i) {
        var m = now.month - 11 + i;
        var y = now.year;
        while (m <= 0) {
          m += 12;
          y--;
        }
        while (m > 12) {
          m -= 12;
          y++;
        }
        final ts = widget.tasks.where(
          (t) => t.dueAt.year == y && t.dueAt.month == m,
        );
        return (
          label: monthNames[m - 1],
          completed: ts.where((t) => t.isDone).length,
          incomplete: ts.where((t) => !t.isDone).length,
        );
      });
    }
  }

  Widget _buildBar(int completed, int incomplete, int maxVal) {
    const chartH = 120.0;
    const minH = 3.0;
    final total = completed + incomplete;
    if (maxVal == 0 || total == 0) return const SizedBox(height: chartH);
    final totalBarH = (total / maxVal) * chartH;
    final compH = completed > 0
        ? math.max(minH, (completed / total) * totalBarH)
        : 0.0;
    final incompH = incomplete > 0 ? math.max(minH, totalBarH - compH) : 0.0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          '$total',
          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (incomplete > 0)
                Container(
                  height: incompH,
                  decoration: BoxDecoration(
                    color: _incompleteColor,
                    borderRadius: completed > 0
                        ? const BorderRadius.only(
                            topLeft: Radius.circular(4),
                            topRight: Radius.circular(4),
                          )
                        : BorderRadius.circular(4),
                  ),
                ),
              if (completed > 0)
                Container(
                  height: compH,
                  decoration: BoxDecoration(
                    color: _completedColor,
                    borderRadius: incomplete > 0
                        ? const BorderRadius.only(
                            bottomLeft: Radius.circular(4),
                            bottomRight: Radius.circular(4),
                          )
                        : BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final data = _computeData();
    final maxVal = data.fold<int>(
      0,
      (m, d) => math.max(m, d.completed + d.incomplete),
    );
    final totalComp = data.fold<int>(0, (s, d) => s + d.completed);
    final totalIncomp = data.fold<int>(0, (s, d) => s + d.incomplete);
    final totalAll = totalComp + totalIncomp;

    return Container(
      decoration: _premiumSurfaceDecoration(scheme, accent: scheme.primary),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──────────────────────────────────────────
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: scheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.bar_chart_rounded,
                    size: 20,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Performance',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Tasks completed vs unfinished',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // ── Period selector ──────────────────────────────────
            Row(
              children: [
                _PeriodButton(
                  label: 'Weekly',
                  selected: _period == 0,
                  onTap: () => setState(() => _period = 0),
                  scheme: scheme,
                ),
                const SizedBox(width: 6),
                _PeriodButton(
                  label: 'Monthly',
                  selected: _period == 1,
                  onTap: () => setState(() => _period = 1),
                  scheme: scheme,
                ),
                const SizedBox(width: 6),
                _PeriodButton(
                  label: 'Yearly',
                  selected: _period == 2,
                  onTap: () => setState(() => _period = 2),
                  scheme: scheme,
                ),
              ],
            ),
            const SizedBox(height: 14),
            // ── Legend ───────────────────────────────────────────
            Row(
              children: [
                _GraphLegend(color: _completedColor, label: 'Completed'),
                const SizedBox(width: 16),
                _GraphLegend(color: _incompleteColor, label: 'Incomplete'),
              ],
            ),
            const SizedBox(height: 12),
            // ── Chart bars ───────────────────────────────────────
            SizedBox(
              height: 140,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: data
                    .map(
                      (d) => Expanded(
                        child: _buildBar(d.completed, d.incomplete, maxVal),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 4),
            // ── X-axis labels ────────────────────────────────────
            Row(
              children: data
                  .map(
                    (d) => Expanded(
                      child: Text(
                        d.label,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontSize: _period == 2 ? 9 : 10,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            // ── Summary row ──────────────────────────────────────
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest.withValues(alpha: 0.50),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _GraphSummaryItem(
                    value: '$totalComp',
                    label: 'Completed',
                    color: _completedColor,
                  ),
                  Container(width: 1, height: 32, color: scheme.outlineVariant),
                  _GraphSummaryItem(
                    value: '$totalIncomp',
                    label: 'Incomplete',
                    color: _incompleteColor,
                  ),
                  Container(width: 1, height: 32, color: scheme.outlineVariant),
                  _GraphSummaryItem(
                    value: '$totalAll',
                    label: 'Total',
                    color: scheme.onSurface,
                  ),
                ],
              ),
            ),
            if (totalAll == 0) ...[
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'No task data for this period',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeriodButton extends StatelessWidget {
  const _PeriodButton({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.scheme,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _GraphLegend extends StatelessWidget {
  const _GraphLegend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _GraphSummaryItem extends StatelessWidget {
  const _GraphSummaryItem({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _MiniTaskCalendar extends StatelessWidget {
  const _MiniTaskCalendar({
    required this.visibleMonth,
    required this.selectedDate,
    required this.markedDates,
    required this.onPreviousMonth,
    required this.onNextMonth,
    required this.onDateSelected,
  });

  final DateTime visibleMonth;
  final DateTime selectedDate;
  final Set<DateTime> markedDates;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;
  final ValueChanged<DateTime> onDateSelected;

  DateTime _dateOnly(DateTime value) {
    return DateTime(value.year, value.month, value.day);
  }

  bool _isSameDate(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final firstDayOfMonth = DateTime(visibleMonth.year, visibleMonth.month, 1);
    final daysInMonth = DateTime(
      visibleMonth.year,
      visibleMonth.month + 1,
      0,
    ).day;
    final startOffset = firstDayOfMonth.weekday - 1;
    final totalCells = ((startOffset + daysInMonth + 6) ~/ 7) * 7;
    final monthLabel = MaterialLocalizations.of(
      context,
    ).formatMonthYear(visibleMonth);
    final today = _dateOnly(DateTime.now());

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: onPreviousMonth,
              icon: const Icon(Icons.chevron_left_rounded),
              visualDensity: VisualDensity.compact,
              tooltip: 'Previous month',
            ),
            Expanded(
              child: Text(
                monthLabel,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              onPressed: onNextMonth,
              icon: const Icon(Icons.chevron_right_rounded),
              visualDensity: VisualDensity.compact,
              tooltip: 'Next month',
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Row(
          children: [
            Expanded(child: Center(child: Text('M'))),
            Expanded(child: Center(child: Text('T'))),
            Expanded(child: Center(child: Text('W'))),
            Expanded(child: Center(child: Text('T'))),
            Expanded(child: Center(child: Text('F'))),
            Expanded(child: Center(child: Text('S'))),
            Expanded(child: Center(child: Text('S'))),
          ],
        ),
        const SizedBox(height: 4),
        GridView.builder(
          itemCount: totalCells,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            childAspectRatio: 1.25,
          ),
          itemBuilder: (context, index) {
            final dayNumber = index - startOffset + 1;
            if (dayNumber < 1 || dayNumber > daysInMonth) {
              return const SizedBox.shrink();
            }

            final date = DateTime(
              visibleMonth.year,
              visibleMonth.month,
              dayNumber,
            );
            final isSelected = _isSameDate(date, selectedDate);
            final isToday = _isSameDate(date, today);
            final hasTask = markedDates.contains(_dateOnly(date));

            final Color fillColor = isSelected
                ? scheme.primary
                : hasTask
                ? scheme.secondary.withValues(alpha: 0.22)
                : Colors.transparent;

            final Color borderColor = isSelected
                ? scheme.primary
                : hasTask
                ? scheme.secondary
                : isToday
                ? scheme.outline
                : Colors.transparent;

            final textColor = isSelected
                ? scheme.onPrimary
                : hasTask
                ? scheme.secondary
                : isToday
                ? scheme.primary
                : scheme.onSurfaceVariant;

            return GestureDetector(
              onTap: () => onDateSelected(date),
              child: Center(
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: fillColor,
                    border: Border.all(color: borderColor),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '$dayNumber',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: textColor,
                      fontWeight: hasTask || isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _TaskCategorySection extends StatelessWidget {
  const _TaskCategorySection({
    required this.category,
    required this.tasks,
    required this.onSetDone,
    required this.onSetActive,
    required this.onExtendDeadline,
    required this.onDelete,
  });

  final TaskCategory category;
  final List<TaskItem> tasks;
  final void Function(TaskItem task, bool done) onSetDone;
  final void Function(TaskItem task) onSetActive;
  final void Function(TaskItem task) onExtendDeadline;
  final void Function(TaskItem task) onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final catColor = _categoryColor(category);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: _premiumSurfaceDecoration(scheme, accent: catColor),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _categoryIcon(category),
                    size: 18,
                    color: catColor,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _categoryLabel(category),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: catColor,
                  ),
                ),
                const Spacer(),
                Text(
                  '${tasks.length} task${tasks.length == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...tasks.map(
              (task) => _TaskCard(
                task: task,
                onSetDone: onSetDone,
                onSetActive: onSetActive,
                onExtendDeadline: onExtendDeadline,
                onDelete: onDelete,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.onSetDone,
    required this.onSetActive,
    required this.onExtendDeadline,
    required this.onDelete,
  });

  final TaskItem task;
  final void Function(TaskItem task, bool done) onSetDone;
  final void Function(TaskItem task) onSetActive;
  final void Function(TaskItem task) onExtendDeadline;
  final void Function(TaskItem task) onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isSmallPhone = MediaQuery.sizeOf(context).width < 380;
    final localizations = MaterialLocalizations.of(context);
    final dueDate = localizations.formatMediumDate(task.dueAt);
    final dueTime = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(task.dueAt),
    );
    final autoStatus = _autoStatusForTask(task);
    final statusContainer = _statusContainerColor(autoStatus, scheme);
    final statusForeground = _statusForegroundColor(autoStatus, scheme);
    final completeActionColor = _statusContainerColor(
      TaskStatus.completed,
      scheme,
    );
    final activeActionColor = _statusContainerColor(TaskStatus.active, scheme);
    final incompleteActionColor = _statusContainerColor(
      TaskStatus.incomplete,
      scheme,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.fromLTRB(12, 12, isSmallPhone ? 12 : 8, 12),
      decoration: BoxDecoration(
        color: statusContainer.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: statusForeground.withValues(alpha: 0.42)),
      ),
      child: isSmallPhone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Due: $dueDate • $dueTime',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Chip(
                      backgroundColor: statusContainer,
                      avatar: Icon(
                        autoStatus == TaskStatus.completed
                            ? Icons.task_alt_rounded
                            : autoStatus == TaskStatus.active
                            ? Icons.pending_actions_rounded
                            : Icons.schedule_rounded,
                        size: 18,
                        color: statusForeground,
                      ),
                      label: Text(
                        _statusLabel(autoStatus),
                        style: TextStyle(color: statusForeground),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: autoStatus == TaskStatus.completed
                          ? null
                          : () => onSetDone(task, true),
                      icon: const Icon(Icons.task_alt_rounded, size: 16),
                      label: const Text('Complete'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: completeActionColor,
                        side: BorderSide(color: completeActionColor),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: autoStatus == TaskStatus.active
                          ? null
                          : () => onSetActive(task),
                      icon: const Icon(Icons.pending_actions_rounded, size: 16),
                      label: const Text('Active Tasks'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: activeActionColor,
                        side: BorderSide(color: activeActionColor),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: autoStatus == TaskStatus.incomplete
                          ? null
                          : () => onSetDone(task, false),
                      icon: const Icon(Icons.schedule_rounded, size: 16),
                      label: const Text('Incomplete'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: incompleteActionColor,
                        side: BorderSide(color: incompleteActionColor),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => onExtendDeadline(task),
                      icon: const Icon(Icons.update_rounded),
                      label: const Text('Later'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => onDelete(task),
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Delete'),
                    ),
                  ],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Due: $dueDate • $dueTime',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Chip(
                            backgroundColor: statusContainer,
                            avatar: Icon(
                              autoStatus == TaskStatus.completed
                                  ? Icons.task_alt_rounded
                                  : autoStatus == TaskStatus.active
                                  ? Icons.pending_actions_rounded
                                  : Icons.schedule_rounded,
                              size: 18,
                              color: statusForeground,
                            ),
                            label: Text(
                              _statusLabel(autoStatus),
                              style: TextStyle(color: statusForeground),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: autoStatus == TaskStatus.completed
                                ? null
                                : () => onSetDone(task, true),
                            icon: const Icon(Icons.task_alt_rounded, size: 16),
                            label: const Text('Complete'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: completeActionColor,
                              side: BorderSide(color: completeActionColor),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: autoStatus == TaskStatus.active
                                ? null
                                : () => onSetActive(task),
                            icon: const Icon(
                              Icons.pending_actions_rounded,
                              size: 16,
                            ),
                            label: const Text('Active Tasks'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: activeActionColor,
                              side: BorderSide(color: activeActionColor),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: autoStatus == TaskStatus.incomplete
                                ? null
                                : () => onSetDone(task, false),
                            icon: const Icon(Icons.schedule_rounded, size: 16),
                            label: const Text('Incomplete'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: incompleteActionColor,
                              side: BorderSide(color: incompleteActionColor),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              textStyle: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => onExtendDeadline(task),
                            icon: const Icon(Icons.update_rounded),
                            label: const Text('Later'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => onDelete(task),
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: 'Delete task',
                ),
              ],
            ),
    );
  }
}

class _AddTaskSheet extends StatefulWidget {
  const _AddTaskSheet();

  @override
  State<_AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends State<_AddTaskSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();

  DateTime _dueAt = DateTime.now().add(const Duration(hours: 4));

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueAt,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _dueAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _dueAt.hour,
        _dueAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dueAt),
      orientation: Orientation.portrait,
    );
    if (picked == null || !mounted) return;

    setState(() {
      _dueAt = DateTime(
        _dueAt.year,
        _dueAt.month,
        _dueAt.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final title = _titleController.text.trim();
    final inferredCategory = _inferCategoryFromTitle(title);

    Navigator.pop(
      context,
      TaskItem(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: title,
        category: inferredCategory,
        dueAt: _dueAt,
        isDone: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    final previewCategory = _inferCategoryFromTitle(_titleController.text);
    final isSmallPhone = MediaQuery.sizeOf(context).width < 380;

    return Container(
      margin: EdgeInsets.fromLTRB(12, 8, 12, insets + 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            scheme.surfaceContainerHighest,
            Color.lerp(scheme.surface, scheme.primaryContainer, 0.24)!,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.16),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                  ),
                  icon: const Icon(Icons.arrow_back_rounded),
                  tooltip: 'Back',
                ),
                const SizedBox(width: 4),
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      colors: [scheme.primary, scheme.secondary],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Icon(
                    Icons.add_task_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Create Task',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Plan a task with the same IntelliTask workflow colors.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titleController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Task title',
                prefixIcon: Icon(Icons.task_alt_rounded),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Please enter a task title';
                return null;
              },
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.42),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(_categoryIcon(previewCategory), color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Auto category: ${_categoryLabel(previewCategory)}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (isSmallPhone) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event_outlined),
                  label: Text(localizations.formatMediumDate(_dueAt)),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.schedule_rounded),
                  label: Text(
                    localizations.formatTimeOfDay(
                      TimeOfDay.fromDateTime(_dueAt),
                    ),
                  ),
                ),
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.event_outlined),
                      label: Text(localizations.formatMediumDate(_dueAt)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickTime,
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(
                        localizations.formatTimeOfDay(
                          TimeOfDay.fromDateTime(_dueAt),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer.withValues(alpha: 0.34),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: scheme.secondary.withValues(alpha: 0.18),
                ),
              ),
              child: Text(
                'Category is automatic from your title. Status is automatic: Done = Completed, before due time = In Progress, after due time = Incomplete. Use Later to extend deadline.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save_rounded),
                label: const Text('Save task'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
