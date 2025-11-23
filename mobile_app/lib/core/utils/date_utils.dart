import 'package:intl/intl.dart';

class AppDateUtils {
  static String formatDueDate(DateTime? date) {
    if (date == null) return '';

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final yesterday = today.subtract(const Duration(days: 1));
    final target = DateTime(date.year, date.month, date.day);

    if (target.isBefore(today)) {
      // Overdue
      final daysOverdue = today.difference(target).inDays;
      if (target == yesterday) {
        return 'Yesterday';
      } else if (daysOverdue <= 7) {
        return '$daysOverdue days ago';
      } else {
        return DateFormat('d MMM').format(date);
      }
    } else if (target == today) {
      return 'Due Today';
    } else if (target == tomorrow) {
      return 'Due Tomorrow';
    } else {
      // Future dates
      final daysUntil = target.difference(today).inDays;
      if (daysUntil <= 7) {
        return 'Due ${DateFormat('EEEE').format(date)}'; // Due Monday, Due Tuesday, etc
      } else {
        return 'Due ${DateFormat('d MMM').format(date)}';
      }
    }
  }

  static bool isOverdue(DateTime? date) {
    if (date == null) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    return target.isBefore(today);
  }
}

