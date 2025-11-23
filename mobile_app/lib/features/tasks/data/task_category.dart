import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

enum TaskCategory {
  work('work', 'Work', LucideIcons.briefcase, Color(0xFF3B82F6)), // Blue
  personal('personal', 'Personal', LucideIcons.home, Color(0xFF10B981)), // Green
  health('health', 'Health & Fitness', LucideIcons.heart, Color(0xFFEF4444)), // Red
  shopping('shopping', 'Shopping', LucideIcons.shoppingCart, Color(0xFFF97316)), // Orange
  learning('learning', 'Learning', LucideIcons.bookOpen, Color(0xFF8B5CF6)), // Purple
  other('other', 'Other', LucideIcons.moreHorizontal, Color(0xFF6B7280)); // Gray

  final String value;
  final String label;
  final IconData icon;
  final Color color;

  const TaskCategory(this.value, this.label, this.icon, this.color);

  static TaskCategory fromString(String value) {
    return TaskCategory.values.firstWhere(
      (category) => category.value == value,
      orElse: () => TaskCategory.personal,
    );
  }
}

