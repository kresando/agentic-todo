import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_app/features/auth/data/auth_repository.dart';
import 'package:mobile_app/features/tasks/presentation/tasks_controller.dart';
import 'package:mobile_app/features/tasks/data/task_model.dart';
import 'package:mobile_app/features/tasks/data/task_category.dart';
import 'package:mobile_app/features/tasks/data/task_grouping.dart';
import 'package:mobile_app/features/tasks/presentation/widgets/modern_task_card.dart';
import 'package:mobile_app/features/tasks/presentation/widgets/add_task_sheet.dart';
import 'package:mobile_app/features/tasks/presentation/widgets/ai_suggestion_card.dart';

final taskFilterProvider = StateProvider<TaskFilter>((ref) => TaskFilter.all);
final categoryFilterProvider = StateProvider<String?>((ref) => null);

enum TaskFilter { all, active, completed }

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isSelectionMode = false;
  Set<String> _selectedTaskIds = {};

  void _toggleSelectionMode(String? initialTaskId) {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      _selectedTaskIds.clear();
      if (_isSelectionMode && initialTaskId != null) {
        _selectedTaskIds.add(initialTaskId);
      }
    });
  }

  void _toggleTaskSelection(String taskId) {
    setState(() {
      if (_selectedTaskIds.contains(taskId)) {
        _selectedTaskIds.remove(taskId);
        if (_selectedTaskIds.isEmpty) {
          _isSelectionMode = false; 
        }
      } else {
        _selectedTaskIds.add(taskId);
      }
    });
  }

  void _selectAll(List<Task> tasks) {
    setState(() {
      if (_selectedTaskIds.length == tasks.length) {
        _selectedTaskIds.clear(); 
      } else {
        _selectedTaskIds = tasks.map((t) => t.id).toSet();
      }
    });
  }

  Future<void> _deleteSelected() async {
    final confirm = await showDialog<bool>(
      context: context, 
      builder: (ctx) => AlertDialog(
        title: Text("Delete ${_selectedTaskIds.length} tasks?"),
        content: const Text("This action cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true), 
            child: const Text("Delete")
          ),
        ],
      )
    );

    if (confirm == true) {
      final idsToDelete = _selectedTaskIds.toList();
      setState(() {
        _isSelectionMode = false;
        _selectedTaskIds.clear();
      });
      ref.read(tasksControllerProvider.notifier).deleteTasks(idsToDelete);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(tasksControllerProvider);
    final filter = ref.watch(taskFilterProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(context, tasksAsync),
          
          tasksAsync.when(
            data: (tasks) {
              final categoryFilter = ref.watch(categoryFilterProvider);
              
              final filteredTasks = tasks.where((t) {
                // Filter by completion status
                if (filter == TaskFilter.active && t.isCompleted) return false;
                if (filter == TaskFilter.completed && !t.isCompleted) return false;
                
                // Filter by category
                if (categoryFilter != null && t.category != categoryFilter) return false;
                
                return true;
              }).toList();

              if (filteredTasks.isEmpty) {
                return SliverFillRemaining(
                  child: _buildEmptyState(context, filter),
                );
              }

              // Get top priority tasks untuk AI Suggestion
              final topPriorityTasks = TaskGrouping.getTopPriorityTasks(filteredTasks, limit: 3);
              
              // Group tasks by time
              final groupedTasks = TaskGrouping.groupTasks(filteredTasks);
              
              // Define group order
              final groupOrder = [
                TaskTimeGroup.overdue,
                TaskTimeGroup.today,
                TaskTimeGroup.tomorrow,
                TaskTimeGroup.thisWeek,
                TaskTimeGroup.nextWeek,
                TaskTimeGroup.later,
                TaskTimeGroup.noDueDate,
              ];

              // Build flat list of widgets untuk render
              final List<Widget> widgetsList = [];
              
              // Add AI Suggestion Card
              if (topPriorityTasks.isNotEmpty && filter == TaskFilter.active) {
                widgetsList.add(
                  AiSuggestionCard(
                    taskCount: topPriorityTasks.length,
                    onShowMe: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Showing ${topPriorityTasks.length} priority tasks'),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                  ),
                );
              }
              
              // Add grouped tasks
              for (final group in groupOrder) {
                final tasksInGroup = groupedTasks[group];
                if (tasksInGroup == null || tasksInGroup.isEmpty) continue;
                
                // Add group header
                widgetsList.add(
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Text(
                      TaskGrouping.getGroupLabel(group),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: group == TaskTimeGroup.overdue 
                          ? Colors.red 
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                );
                
                // Add tasks in this group (already sorted)
                for (final task in tasksInGroup) {
                  final isSelected = _selectedTaskIds.contains(task.id);
                  widgetsList.add(
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: ModernTaskCard(
                        task: task,
                        isSelectionMode: _isSelectionMode,
                        isSelected: isSelected,
                        onLongPress: () => _toggleSelectionMode(task.id),
                        onTap: _isSelectionMode ? () => _toggleTaskSelection(task.id) : null,
                      ),
                    ),
                  );
                }
              }

              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => widgetsList[index],
                  childCount: widgetsList.length,
                ),
              );
            },
            loading: () => const SliverFillRemaining(child: Center(child: CircularProgressIndicator())),
            error: (err, stack) => SliverFillRemaining(child: Center(child: Text('Error: $err'))),
          ),
          
          // Bottom padding for FAB
          const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
        ],
      ),
      floatingActionButton: _isSelectionMode ? null : FloatingActionButton.extended(
        onPressed: () => context.push('/ai-chat'),
        label: const Text("Ask AI"),
        icon: const Icon(LucideIcons.sparkles),
      ),
      bottomNavigationBar: _isSelectionMode ? null : _buildBottomBar(context, ref, filter),
    );
  }

  SliverAppBar _buildSliverAppBar(BuildContext context, AsyncValue<List<Task>> tasksAsync) {
    return SliverAppBar(
      expandedHeight: 120.0,
      floating: true,
      pinned: true,
      elevation: 0,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: 16, bottom: 16),
        title: _isSelectionMode 
          ? Text(
              "${_selectedTaskIds.length} Selected",
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            )
          : Text(
              'My Tasks',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold
              ),
            ),
      ),
      leading: _isSelectionMode 
        ? IconButton(
            icon: const Icon(Icons.close),
            onPressed: () => setState(() {
              _isSelectionMode = false;
              _selectedTaskIds.clear();
            }),
          ) 
        : null,
      actions: [
        if (_isSelectionMode) ...[
           tasksAsync.whenOrNull(data: (tasks) => IconButton(
             tooltip: "Select All",
             icon: Icon(_selectedTaskIds.length == tasks.length ? Icons.deselect : Icons.select_all),
             onPressed: () => _selectAll(tasks),
           )) ?? const SizedBox(),
           IconButton(
             tooltip: "Delete Selected",
             icon: const Icon(LucideIcons.trash2, color: Colors.red),
             onPressed: _deleteSelected,
           ),
        ] else ...[
          IconButton(
            tooltip: "Logout",
            icon: const Icon(LucideIcons.logOut),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ]
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context, TaskFilter filter) {
    String emptyMsg = "No tasks found";
    String subMsg = "Tap + to add a new task";
    IconData icon = LucideIcons.clipboardList;

    if (filter == TaskFilter.active) {
      emptyMsg = "All caught up!";
      subMsg = "Relax and enjoy your day";
      icon = LucideIcons.coffee;
    } else if (filter == TaskFilter.completed) {
      emptyMsg = "No completed tasks yet";
      subMsg = "Finish some tasks to see them here";
      icon = LucideIcons.checkCircle;
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.3),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 48, color: Theme.of(context).primaryColor),
          ),
          const SizedBox(height: 24),
          Text(emptyMsg, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(subMsg, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, WidgetRef ref, TaskFilter filter) {
    return BottomAppBar(
       height: 64,
       padding: const EdgeInsets.symmetric(horizontal: 16),
       color: Theme.of(context).cardTheme.color,
       child: Row(
         children: [
           IconButton(
             onPressed: () => _showMenuBottomSheet(context, ref), 
             icon: const Icon(LucideIcons.menu)
           ),
           const SizedBox(width: 16),
           if (filter != TaskFilter.all)
             Chip(
               label: Text(filter == TaskFilter.active ? "Active" : "Completed"),
               onDeleted: () => ref.read(taskFilterProvider.notifier).state = TaskFilter.all,
               deleteIcon: const Icon(Icons.close, size: 12),
               backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
               side: BorderSide.none,
             ),
           if (ref.watch(categoryFilterProvider) != null) ...[
             const SizedBox(width: 8),
             Chip(
               avatar: Icon(
                 TaskCategory.fromString(ref.watch(categoryFilterProvider)!).icon,
                 size: 16,
                 color: TaskCategory.fromString(ref.watch(categoryFilterProvider)!).color,
               ),
               label: Text(TaskCategory.fromString(ref.watch(categoryFilterProvider)!).label),
               onDeleted: () => ref.read(categoryFilterProvider.notifier).state = null,
               deleteIcon: const Icon(Icons.close, size: 12),
               backgroundColor: TaskCategory.fromString(ref.watch(categoryFilterProvider)!).color.withValues(alpha: 0.2),
               side: BorderSide.none,
             ),
           ],
           const Spacer(),
           IconButton(
             onPressed: () => _showAddTaskDialog(context, ref), 
             icon: Icon(LucideIcons.plusCircle, size: 32, color: Theme.of(context).primaryColor)
           ),
         ],
       ),
    );
  }

  void _showMenuBottomSheet(BuildContext context, WidgetRef ref) {
     showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final currentFilter = ref.read(taskFilterProvider);
        final currentCategory = ref.read(categoryFilterProvider);
        final theme = Theme.of(context);
        
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Status Filter
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                      child: Text("Status", style: theme.textTheme.headlineSmall),
                    ),
                    _buildFilterOption(ctx, ref, TaskFilter.all, "All Tasks", LucideIcons.list, currentFilter),
                    _buildFilterOption(ctx, ref, TaskFilter.active, "Active", LucideIcons.circle, currentFilter),
                    _buildFilterOption(ctx, ref, TaskFilter.completed, "Completed", LucideIcons.checkCircle, currentFilter),
                    
                    const Divider(height: 32),
                    
                    // Category Filter
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                      child: Text("Category", style: theme.textTheme.headlineSmall),
                    ),
                    _buildCategoryOption(ctx, ref, null, "All Categories", LucideIcons.grid, currentCategory),
                    ...TaskCategory.values.map((category) => 
                      _buildCategoryOption(ctx, ref, category.value, category.label, category.icon, currentCategory)
                    ),
                    // Extra padding untuk bottom safe area
                    SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
                  ],
                ),
              ),
            );
          },
        );
      }
    );
  }

  Widget _buildFilterOption(BuildContext ctx, WidgetRef ref, TaskFilter filter, String title, IconData icon, TaskFilter current) {
    final isSelected = filter == current;
    final theme = Theme.of(ctx);
    
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: Icon(icon, color: isSelected ? theme.primaryColor : theme.unselectedWidgetColor),
      title: Text(
        title, 
        style: TextStyle(
          color: isSelected ? theme.primaryColor : theme.textTheme.bodyLarge?.color,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal
        )
      ),
      trailing: isSelected ? Icon(Icons.check, color: theme.primaryColor) : null,
      onTap: () {
        ref.read(taskFilterProvider.notifier).state = filter;
        Navigator.pop(ctx);
      },
    );
  }

  Widget _buildCategoryOption(BuildContext ctx, WidgetRef ref, String? categoryValue, String title, IconData icon, String? current) {
    final isSelected = categoryValue == current;
    final theme = Theme.of(ctx);
    final category = categoryValue != null ? TaskCategory.fromString(categoryValue) : null;
    
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: Icon(
        icon, 
        color: isSelected 
          ? (category?.color ?? theme.primaryColor) 
          : theme.unselectedWidgetColor
      ),
      title: Text(
        title, 
        style: TextStyle(
          color: isSelected 
            ? (category?.color ?? theme.primaryColor) 
            : theme.textTheme.bodyLarge?.color,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal
        )
      ),
      trailing: isSelected ? Icon(Icons.check, color: category?.color ?? theme.primaryColor) : null,
      onTap: () {
        ref.read(categoryFilterProvider.notifier).state = categoryValue;
        Navigator.pop(ctx);
      },
    );
  }

  void _showAddTaskDialog(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const AddTaskSheet(),
    );
  }
}
