import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:mobile_app/features/tasks/data/task_model.dart';
import 'package:mobile_app/features/tasks/data/task_repository.dart';

part 'tasks_controller.g.dart';

@riverpod
class TasksController extends _$TasksController {
  @override
  FutureOr<List<Task>> build() async {
    final repo = ref.read(taskRepositoryProvider);
    return repo.getTasks();
  }

  Future<void> addTask(
    String title, {
    String? description,
    String priority = 'medium',
    String category = 'personal',
    List<String>? tags,
    DateTime? dueDate,
  }) async {
    try {
      final repo = ref.read(taskRepositoryProvider);
      final newTask = await repo.createTask(
        title,
        description: description,
        priority: priority,
        category: category,
        tags: tags,
        dueDate: dueDate,
      );
      
      final previousState = state.value ?? [];
      state = AsyncData([newTask, ...previousState]);
    } catch (e) {
      state = AsyncError(e, StackTrace.current);
    }
  }

  Future<void> toggleTask(String taskId, bool isCompleted) async {
    final previousState = state.value ?? [];
    
    final updatedList = previousState.map((task) {
      if (task.id == taskId) {
        return Task(
          id: task.id, 
          userId: task.userId,
          title: task.title,
          description: task.description,
          isCompleted: isCompleted,
          priority: task.priority,
          tags: task.tags,
          dueDate: task.dueDate
        );
      }
      return task;
    }).toList();
    
    state = AsyncData(updatedList);

    try {
      final repo = ref.read(taskRepositoryProvider);
      await repo.toggleComplete(taskId, isCompleted);
    } catch (e) {
      state = AsyncData(previousState);
    }
  }
  
  Future<void> deleteTask(String taskId) async {
    final previousState = state.value ?? [];
    
    state = AsyncData(previousState.where((t) => t.id != taskId).toList());
    
    try {
      final repo = ref.read(taskRepositoryProvider);
      await repo.deleteTask(taskId);
    } catch (e) {
      state = AsyncData(previousState);
    }
  }

  // Bulk Delete Logic
  Future<void> deleteTasks(List<String> taskIds) async {
    final previousState = state.value ?? [];
    
    // Optimistic Remove
    state = AsyncData(previousState.where((t) => !taskIds.contains(t.id)).toList());

    try {
      final repo = ref.read(taskRepositoryProvider);
      await repo.deleteTasks(taskIds);
    } catch (e) {
       // Rollback jika gagal total
       state = AsyncData(previousState);
    }
  }
}
