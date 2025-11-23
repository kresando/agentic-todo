import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:mobile_app/core/utils/date_utils.dart';
import 'package:mobile_app/features/tasks/data/task_model.dart';
import 'package:mobile_app/features/tasks/data/task_category.dart';
import 'package:mobile_app/features/tasks/presentation/tasks_controller.dart';

class ModernTaskCard extends ConsumerWidget {
  final Task task;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;

  const ModernTaskCard({
    super.key,
    required this.task,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onLongPress,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    Widget content = _buildCardContent(context, ref, theme);

    if (isSelectionMode) {
      return GestureDetector(
        onTap: onTap,
        child: content,
      );
    }

    return Dismissible(
      key: Key(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: theme.colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(LucideIcons.trash2, color: theme.colorScheme.error),
      ),
      confirmDismiss: (_) async {
        return await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Delete Task"),
            content: const Text("Are you sure you want to remove this task?"),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text("Cancel")),
              FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: theme.colorScheme.error),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text("Delete")),
            ],
          ),
        );
      },
      onDismissed: (_) {
        ref.read(tasksControllerProvider.notifier).deleteTask(task.id);
      },
      child: content,
    );
  }

  Widget _buildCardContent(BuildContext context, WidgetRef ref, ThemeData theme) {
    final isCompleted = task.isCompleted;
    final formattedDate = AppDateUtils.formatDueDate(task.dueDate);
    final isOverdue = AppDateUtils.isOverdue(task.dueDate);
    final category = TaskCategory.fromString(task.category);

    // Tentukan warna & label prioritas
    Color priorityColor;
    String priorityLabel;
    switch (task.priority.toLowerCase()) {
      case 'high':
        priorityColor = Colors.red;
        priorityLabel = 'HIGH';
        break;
      case 'low':
        priorityColor = Colors.blue;
        priorityLabel = 'LOW';
        break;
      case 'medium':
      default:
        priorityColor = Colors.amber;
        priorityLabel = 'MEDIUM';
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isSelected
            ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5)
            : (isCompleted ? Colors.grey.shade50 : Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: isSelected
                ? theme.primaryColor
                : (isCompleted ? Colors.transparent : Colors.grey.shade200),
            width: isSelected ? 2 : 1),
        boxShadow: isSelected || isCompleted
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isSelectionMode
              ? onTap
              : () {
                  // Navigate to detail screen
                  context.push('/task-detail', extra: task);
                },
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Checkbox + Category Icon + Title + Priority Badge
                  Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: GestureDetector(
                        onTap: () {
                          // Toggle complete saat checkbox di-tap
                          ref
                              .read(tasksControllerProvider.notifier)
                              .toggleTask(task.id, !task.isCompleted);
                        },
                        child: _buildLeadingIcon(ref, theme),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Category Icon
                    if (!isCompleted) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          category.icon,
                          size: 18,
                          color: category.color,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        task.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          decoration: isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          color: isCompleted
                              ? theme.disabledColor
                              : theme.textTheme.titleMedium?.color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    // Priority Badge (hanya jika belum completed)
                    if (!isCompleted) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: priorityColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: priorityColor.withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          priorityLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: priorityColor,
                          ),
                        ),
                      ),
                    ]
                  ],
                ),

                // Row 2: Description
                if (task.description != null &&
                    task.description!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 36),
                    child: Text(
                      task.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.textTheme.bodyMedium?.color
                              ?.withValues(alpha: 0.7),
                          fontSize: 13),
                    ),
                  ),
                ],

                // Row 3: Tags & Due Date (hanya jika belum completed)
                if (!isCompleted &&
                    (task.tags.isNotEmpty || formattedDate.isNotEmpty)) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(left: 36),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Tags
                        ...task.tags.take(3).map((tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                "#$tag",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            )),

                        // Due Date
                        if (formattedDate.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isOverdue
                                  ? theme.colorScheme.errorContainer
                                  : theme.colorScheme.primaryContainer
                                      .withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.calendar,
                                  size: 12,
                                  color: isOverdue
                                      ? theme.colorScheme.error
                                      : theme.primaryColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  formattedDate,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isOverdue
                                        ? theme.colorScheme.error
                                        : theme.primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  )
                ]
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeadingIcon(WidgetRef ref, ThemeData theme) {
    final isCompleted = task.isCompleted;

    if (isSelectionMode) {
      return Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: isSelected ? theme.primaryColor : Colors.grey.shade400,
                width: 2.5),
            color: isSelected ? theme.primaryColor : Colors.transparent),
        child: isSelected
            ? const Icon(Icons.check, size: 18, color: Colors.white)
            : null,
      );
    }

    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
              color: isCompleted ? theme.primaryColor : Colors.grey.shade400,
              width: 2.5),
          color: isCompleted ? theme.primaryColor : Colors.transparent),
      child: isCompleted
          ? const Icon(Icons.check, size: 18, color: Colors.white)
          : null,
    );
  }
}
