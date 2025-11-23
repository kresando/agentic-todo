import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mobile_app/features/tasks/data/task_model.dart';

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  return TaskRepository(Supabase.instance.client);
});

class TaskRepository {
  final SupabaseClient _supabase;

  TaskRepository(this._supabase);

  Future<List<Task>> getTasks() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      // Jika user null, kembalikan list kosong (atau throw error jika ingin redirect ke login)
      return [];
    }

    try {
      final response = await _supabase
          .from('tasks')
          .select()
          .eq('user_id', user.id) // Eksplisit filter, jaga-jaga jika RLS bocor
          .order('created_at', ascending: false);
      
      final data = response as List<dynamic>;
      return data.map((json) => Task.fromJson(json)).toList();
    } catch (e) {
      throw Exception('Error fetching tasks: $e');
    }
  }

  Future<Task> createTask(
    String title, {
    String? description,
    String priority = 'medium',
    String category = 'personal',
    List<String>? tags,
    DateTime? dueDate,
  }) async {
    final user = _supabase.auth.currentUser;
    if (user == null) throw Exception('Unauthorized');

    final response = await _supabase.from('tasks').insert({
      'user_id': user.id,
      'title': title,
      'description': description,
      'priority': priority,
      'category': category,
      'tags': tags ?? [],
      'due_date': dueDate?.toIso8601String(),
      'is_completed': false,
    }).select().single();

    return Task.fromJson(response);
  }

  Future<void> toggleComplete(String taskId, bool isCompleted) async {
    await _supabase.from('tasks').update({
      'is_completed': isCompleted,
    }).eq('id', taskId);
  }

  Future<void> deleteTask(String taskId) async {
    await _supabase.from('tasks').delete().eq('id', taskId);
  }

  // Bulk Delete
  Future<void> deleteTasks(List<String> taskIds) async {
    await _supabase.from('tasks').delete().filter('id', 'in', taskIds);
  }
}
