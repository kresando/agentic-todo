import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:mobile_app/features/ai_planner/data/chat_thread_model.dart';

final chatThreadRepositoryProvider = Provider<ChatThreadRepository>((ref) {
  return ChatThreadRepository(Supabase.instance.client);
});

class ChatThreadRepository {
  final SupabaseClient _supabase;

  ChatThreadRepository(this._supabase);

  // 1. Ambil semua threads user
  Future<List<ChatThread>> getThreads() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return [];

    try {
      final response = await _supabase
          .from('chat_threads')
          .select()
          .eq('user_id', user.id)
          .order('updated_at', ascending: false);

      final data = response as List<dynamic>;
      return data.map((json) => ChatThread.fromJson(json)).toList();
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error loading threads: $e");
      }
      return [];
    }
  }

  // 2. Buat thread baru
  Future<ChatThread?> createThread({String? title}) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return null;

    try {
      final response = await _supabase.from('chat_threads').insert({
        'user_id': user.id,
        'title': title,
      }).select().single();

      return ChatThread.fromJson(response);
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error creating thread: $e");
      }
      return null;
    }
  }

  // 3. Update title thread
  Future<void> updateThreadTitle(String threadId, String title) async {
    try {
      await _supabase.from('chat_threads').update({
        'title': title,
      }).eq('id', threadId);
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error updating thread title: $e");
      }
    }
  }

  // 4. Delete thread (cascade akan hapus messages juga)
  Future<void> deleteThread(String threadId) async {
    try {
      await _supabase.from('chat_threads').delete().eq('id', threadId);
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error deleting thread: $e");
      }
    }
  }
}

