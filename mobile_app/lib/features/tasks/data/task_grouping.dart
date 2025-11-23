import 'package:mobile_app/features/tasks/data/task_model.dart';

enum TaskTimeGroup {
  overdue,
  today,
  tomorrow,
  thisWeek,
  nextWeek,
  later,
  noDueDate,
}

class TaskGrouping {
  static String getGroupLabel(TaskTimeGroup group) {
    switch (group) {
      case TaskTimeGroup.overdue:
        return 'OVERDUE';
      case TaskTimeGroup.today:
        return 'TODAY';
      case TaskTimeGroup.tomorrow:
        return 'TOMORROW';
      case TaskTimeGroup.thisWeek:
        return 'THIS WEEK';
      case TaskTimeGroup.nextWeek:
        return 'NEXT WEEK';
      case TaskTimeGroup.later:
        return 'LATER';
      case TaskTimeGroup.noDueDate:
        return 'NO DUE DATE';
    }
  }

  static TaskTimeGroup getTaskGroup(Task task) {
    if (task.dueDate == null) {
      return TaskTimeGroup.noDueDate;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final dueDate = DateTime(
      task.dueDate!.year,
      task.dueDate!.month,
      task.dueDate!.day,
    );

    // Overdue: due date sudah lewat
    if (dueDate.isBefore(today)) {
      return TaskTimeGroup.overdue;
    }

    // Today: due date hari ini
    if (dueDate.isAtSameMomentAs(today)) {
      return TaskTimeGroup.today;
    }

    // Tomorrow: due date besok
    if (dueDate.isAtSameMomentAs(tomorrow)) {
      return TaskTimeGroup.tomorrow;
    }

    // This Week: sisa minggu ini (sampai akhir minggu = Minggu)
    // Hitung hari sampai akhir minggu (Sunday = 7)
    final daysUntilSunday = 7 - now.weekday; // Monday=1, Sunday=7
    final endOfThisWeek = today.add(Duration(days: daysUntilSunday));
    
    if (dueDate.isAfter(today) && dueDate.isBefore(endOfThisWeek.add(const Duration(days: 1)))) {
      return TaskTimeGroup.thisWeek;
    }

    // Next Week: minggu depan (Senin - Minggu)
    final startOfNextWeek = endOfThisWeek.add(const Duration(days: 1)); // Senin
    final endOfNextWeek = startOfNextWeek.add(const Duration(days: 6)); // Minggu
    
    if (dueDate.isAfter(endOfThisWeek) && dueDate.isBefore(endOfNextWeek.add(const Duration(days: 1)))) {
      return TaskTimeGroup.nextWeek;
    }

    // Later: lebih dari 14 hari
    return TaskTimeGroup.later;
  }

  static Map<TaskTimeGroup, List<Task>> groupTasks(List<Task> tasks) {
    final Map<TaskTimeGroup, List<Task>> grouped = {};

    for (final task in tasks) {
      final group = getTaskGroup(task);
      grouped.putIfAbsent(group, () => []).add(task);
    }

    // Sort tasks dalam setiap group berdasarkan due date dan priority
    for (final group in grouped.keys) {
      grouped[group]!.sort((a, b) {
        // Sort by due date FIRST (earlier date = higher priority)
        if (a.dueDate != null && b.dueDate != null) {
          final dateComparison = a.dueDate!.compareTo(b.dueDate!);
          if (dateComparison != 0) {
            return dateComparison; // Earlier date comes first
          }
          // If same date, sort by priority
          final priorityOrder = {'high': 0, 'medium': 1, 'low': 2};
          final aPriority = priorityOrder[a.priority] ?? 3;
          final bPriority = priorityOrder[b.priority] ?? 3;
          return aPriority.compareTo(bPriority);
        }
        
        // Tasks with due date come before tasks without due date
        if (a.dueDate != null) return -1;
        if (b.dueDate != null) return 1;

        // If both have no due date, sort by priority
        final priorityOrder = {'high': 0, 'medium': 1, 'low': 2};
        final aPriority = priorityOrder[a.priority] ?? 3;
        final bPriority = priorityOrder[b.priority] ?? 3;
        return aPriority.compareTo(bPriority);
      });
    }

    return grouped;
  }

  // Get top priority tasks untuk AI Suggestion
  static List<Task> getTopPriorityTasks(List<Task> tasks, {int limit = 3}) {
    final incompleteTasks = tasks.where((task) => !task.isCompleted).toList();
    
    // Sort by priority dan due date
    incompleteTasks.sort((a, b) {
      // Priority order
      final priorityOrder = {'high': 0, 'medium': 1, 'low': 2};
      final aPriority = priorityOrder[a.priority] ?? 3;
      final bPriority = priorityOrder[b.priority] ?? 3;
      
      if (aPriority != bPriority) {
        return aPriority.compareTo(bPriority);
      }

      // Overdue tasks first
      final now = DateTime.now();
      final aOverdue = a.dueDate != null && a.dueDate!.isBefore(now);
      final bOverdue = b.dueDate != null && b.dueDate!.isBefore(now);
      
      if (aOverdue && !bOverdue) return -1;
      if (!aOverdue && bOverdue) return 1;

      // Then by due date (earlier first)
      if (a.dueDate != null && b.dueDate != null) {
        return a.dueDate!.compareTo(b.dueDate!);
      }
      if (a.dueDate != null) return -1;
      if (b.dueDate != null) return 1;

      return 0;
    });

    return incompleteTasks.take(limit).toList();
  }
}

