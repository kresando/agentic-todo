import 'package:flutter/foundation.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';
import 'package:mobile_app/features/ai_planner/data/ai_repository.dart';
import 'package:mobile_app/features/ai_planner/data/chat_repository.dart';
import 'package:mobile_app/features/ai_planner/data/chat_thread_repository.dart';
import 'package:mobile_app/features/tasks/presentation/tasks_controller.dart';

part 'ai_controller.g.dart';

// Provider untuk current thread ID
final currentThreadIdProvider = StateProvider<String?>((ref) => null);

@riverpod
class AiChatController extends _$AiChatController {
  @override
  List<types.Message> build() {
    // Load history saat inisialisasi
    if (kDebugMode) {
      debugPrint("🏗️ [AiChatController] build() dipanggil. Loading history...");
    }
    _loadHistory();
    return [];
  }

  Future<void> _loadHistory() async {
    try {
      final chatRepo = ref.read(chatRepositoryProvider);
      final currentThreadId = ref.read(currentThreadIdProvider);
      
      final messages = await chatRepo.getMessages(currentThreadId);
      if (kDebugMode) {
        debugPrint("📥 [AiChatController] _loadHistory selesai. Set state dengan ${messages.length} pesan.");
      }
      state = messages;
    } catch (e) {
      if (kDebugMode) {
        debugPrint("❌ [AiChatController] _loadHistory Error: $e");
      }
    }
  }

  // Switch ke thread lain
  Future<void> switchThread(String? threadId) async {
    ref.read(currentThreadIdProvider.notifier).state = threadId;
    await _loadHistory();
  }

  // Buat thread baru dan switch ke sana
  Future<void> createNewThread() async {
    final threadRepo = ref.read(chatThreadRepositoryProvider);
    final newThread = await threadRepo.createThread();
    
    if (newThread != null) {
      ref.read(currentThreadIdProvider.notifier).state = newThread.id;
      state = []; // Kosongkan chat untuk thread baru
    }
  }

  Future<void> handleSend(types.PartialText message) async {
    final chatRepo = ref.read(chatRepositoryProvider);
    var currentThreadId = ref.read(currentThreadIdProvider);

    // Jika belum ada thread, buat otomatis
    if (currentThreadId == null) {
      final threadRepo = ref.read(chatThreadRepositoryProvider);
      final newThread = await threadRepo.createThread(title: message.text.substring(0, message.text.length > 30 ? 30 : message.text.length));
      if (newThread != null) {
        currentThreadId = newThread.id;
        ref.read(currentThreadIdProvider.notifier).state = currentThreadId;
      }
    }

    final userMessage = types.TextMessage(
      author: const types.User(id: 'user'),
      createdAt: DateTime.now().millisecondsSinceEpoch,
      id: const Uuid().v4(),
      text: message.text,
    );

    // 1. UI Update & Save to DB
    state = [userMessage, ...state];
    chatRepo.saveMessage(userMessage, currentThreadId);

    // 2. Typing Indicator
    final typingMessage = types.CustomMessage(
      author: const types.User(id: 'ai', firstName: 'Qwen AI'),
      createdAt: DateTime.now().millisecondsSinceEpoch,
      id: 'typing-indicator-${DateTime.now().millisecondsSinceEpoch}',
      metadata: const {'type': 'typing'},
    );
    state = [typingMessage, ...state];

    try {
      final repo = ref.read(aiRepositoryProvider);
      final aiResponse = await repo.sendMessage(message.text);

      final messagesWithoutTyping =
          state.where((m) => m.id != typingMessage.id).toList();

      List<types.Message> newMessages = [];

      // 3. Handle Task Actions (Update/Delete/Complete)
      if (aiResponse.taskActions.isNotEmpty) {
        // Refresh tasks list untuk reflect perubahan
        ref.invalidate(tasksControllerProvider);
        
        // Tampilkan notification untuk setiap action
        for (final action in aiResponse.taskActions) {
          final actionType = action['type'];
          final success = action['success'] ?? false;
          
          if (success) {
            String actionText = '';
            switch (actionType) {
              case 'update':
                actionText = '✏️ Task berhasil diupdate';
                break;
              case 'delete':
                actionText = '🗑️ Task berhasil dihapus';
                break;
              case 'complete':
                actionText = '✅ Task ditandai selesai';
                break;
              case 'uncomplete':
                actionText = '↩️ Task ditandai belum selesai';
                break;
            }
            
            if (actionText.isNotEmpty) {
              final actionNotification = types.CustomMessage(
                author: const types.User(id: 'system'),
                createdAt: DateTime.now().millisecondsSinceEpoch + newMessages.length,
                id: const Uuid().v4(),
                metadata: {
                  'type': 'system_notification',
                  'message': actionText,
                },
              );
              newMessages.add(actionNotification);
            }
          }
        }
      }

      // 4. Handle Proposal (New Tasks)
      if (aiResponse.suggestedTasks.isNotEmpty) {
        final proposalMessage = types.CustomMessage(
          author: const types.User(id: 'ai', firstName: 'Qwen AI'),
          createdAt: DateTime.now().millisecondsSinceEpoch + newMessages.length + 1,
          id: const Uuid().v4(),
          metadata: {
            'type': 'proposal',
            'tasks': aiResponse.suggestedTasks,
            'isSaved': false,
          },
        );
        newMessages.add(proposalMessage);
        chatRepo.saveMessage(proposalMessage, currentThreadId);
      }

      // 5. Handle Verbal Answer
      final aiTextMessage = types.TextMessage(
        author: const types.User(id: 'ai', firstName: 'Qwen AI'),
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        text: aiResponse.answer,
      );
      newMessages.add(aiTextMessage);
      chatRepo.saveMessage(aiTextMessage, currentThreadId);

      state = [...newMessages, ...messagesWithoutTyping];
    } catch (e) {
      final messagesWithoutTyping =
          state.where((m) => m.id != typingMessage.id).toList();

      final errorMessage = types.TextMessage(
        author: const types.User(id: 'system'),
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        text: "Error: $e",
        metadata: const {'status': 'error'},
      );
      state = [errorMessage, ...messagesWithoutTyping];
    }
  }

  Future<void> saveProposedTasks(String messageId, List<dynamic> tasks) async {
    final messageIndex = state.indexWhere((m) => m.id == messageId);
    if (messageIndex == -1) return;

    final message = state[messageIndex];
    if (message.metadata?['isSaved'] == true) return;

    final updatedMetadata = Map<String, dynamic>.from(message.metadata ?? {});
    updatedMetadata['isSaved'] = true;

    final updatedMessage = (message as types.CustomMessage).copyWith(
      metadata: updatedMetadata,
    );

    final newState = [...state];
    newState[messageIndex] = updatedMessage;
    state = newState;

    ref
        .read(chatRepositoryProvider)
        .updateMessageMetadata(messageId, updatedMetadata);

    try {
      final tasksNotifier = ref.read(tasksControllerProvider.notifier);

      int successCount = 0;
      for (var task in tasks) {
        // Parse due_date jika ada
        DateTime? dueDate;
        if (task['due_date'] != null) {
          try {
            dueDate = DateTime.parse(task['due_date']);
          } catch (e) {
            if (kDebugMode) {
              debugPrint("Error parsing due_date: $e");
            }
          }
        }

        await tasksNotifier.addTask(
          task['title'],
          description: task['description'],
          priority: task['priority'] ?? 'medium',
          category: task['category'] ?? 'personal',
          tags: task['tags'] != null ? List<String>.from(task['tags']) : null,
          dueDate: dueDate,
        );
        successCount++;
      }

      final currentThreadId = ref.read(currentThreadIdProvider);
      final successMsg = types.CustomMessage(
        author: const types.User(id: 'system'),
        createdAt: DateTime.now().millisecondsSinceEpoch,
        id: const Uuid().v4(),
        metadata: {
          'type': 'system_notification',
          'text': "Berhasil menyimpan $successCount tugas ke daftar!"
        },
      );

      state = [successMsg, ...state];
      ref.read(chatRepositoryProvider).saveMessage(successMsg, currentThreadId);
    } catch (e) {
      if (kDebugMode) {
        debugPrint("Gagal save tasks: $e");
      }
    }
  }
}
