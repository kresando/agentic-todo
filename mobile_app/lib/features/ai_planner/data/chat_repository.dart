import 'package:flutter/foundation.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(Supabase.instance.client);
});

class ChatRepository {
  final SupabaseClient _supabase;

  ChatRepository(this._supabase);

  // 1. Ambil History Chat (Filtered by Thread)
  Future<List<types.Message>> getMessages(String? threadId) async {
    final user = _supabase.auth.currentUser;
    if (kDebugMode) {
      debugPrint("🔍 [ChatRepo] getMessages dipanggil. User ID: ${user?.id}, Thread ID: $threadId");
    }
    
    if (user == null) {
      if (kDebugMode) {
        debugPrint("⚠️ [ChatRepo] User null, return empty list.");
      }
      return [];
    }

    try {
      if (kDebugMode) {
        debugPrint("📡 [ChatRepo] Fetching from 'chat_messages' table...");
      }
      var query = _supabase
          .from('chat_messages')
          .select()
          .eq('user_id', user.id);
      
      // Filter by thread_id jika ada
      if (threadId != null) {
        query = query.eq('thread_id', threadId);
      } else {
        // Jika threadId null, ambil pesan tanpa thread (legacy/backward compat)
        query = query.isFilter('thread_id', null);
      }
      
      final response = await query.order('created_at', ascending: false);

      final data = response as List<dynamic>;
      if (kDebugMode) {
        debugPrint("✅ [ChatRepo] Berhasil ambil ${data.length} pesan dari DB.");
      }
      
      return data.map((json) {
        final role = json['role'];
        final type = json['type'];
        // FIX: Cast metadata secara eksplisit ke Map<String, dynamic>
        final metadata = json['metadata'] != null 
            ? Map<String, dynamic>.from(json['metadata']) 
            : <String, dynamic>{};
            
        final id = json['id'];
        final createdAt = DateTime.parse(json['created_at']).millisecondsSinceEpoch;
        final content = json['content'] ?? '';

        final author = role == 'user' 
            ? const types.User(id: 'user') 
            : const types.User(id: 'ai', firstName: 'Qwen AI');

        if (type == 'custom' || metadata['type'] == 'proposal' || metadata['type'] == 'system_notification') {
          return types.CustomMessage(
            author: author,
            createdAt: createdAt,
            id: id,
            metadata: metadata,
          );
        } else {
          return types.TextMessage(
            author: author,
            createdAt: createdAt,
            id: id,
            text: content,
            metadata: metadata,
          );
        }
      }).toList();
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error loading chat history: $e");
      }
      return [];
    }
  }

  // 2. Simpan Pesan Baru (dengan Thread ID)
  Future<void> saveMessage(types.Message message, String? threadId) async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final role = message.author.id == 'user' ? 'user' : (message.metadata?['type'] == 'system_notification' ? 'system' : 'ai');
    String content = '';
    String type = 'text';

    if (message is types.TextMessage) {
      content = message.text;
      type = 'text';
    } else if (message is types.CustomMessage) {
      type = 'custom';
      // Content kosong untuk custom message
    }

    try {
      await _supabase.from('chat_messages').insert({
        'id': message.id, // Gunakan ID dari frontend agar sinkron
        'user_id': user.id,
        'thread_id': threadId, // Tambahkan thread_id
        'role': role,
        'content': content,
        'type': type,
        'metadata': message.metadata,
        'created_at': DateTime.fromMillisecondsSinceEpoch(message.createdAt ?? DateTime.now().millisecondsSinceEpoch).toIso8601String(),
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error saving message: $e");
      }
    }
  }

  // 3. Update Pesan (misal: isSaved status)
  Future<void> updateMessageMetadata(String messageId, Map<String, dynamic> metadata) async {
    try {
      await _supabase.from('chat_messages').update({
        'metadata': metadata,
      }).eq('id', messageId);
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Error updating message: $e");
      }
    }
  }
}

