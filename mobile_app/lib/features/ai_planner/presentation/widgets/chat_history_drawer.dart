import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_app/features/ai_planner/data/chat_thread_repository.dart';
import 'package:mobile_app/features/ai_planner/data/chat_thread_model.dart';
import 'package:mobile_app/features/ai_planner/presentation/ai_controller.dart';

final threadsProvider = FutureProvider<List<ChatThread>>((ref) async {
  final repo = ref.read(chatThreadRepositoryProvider);
  return repo.getThreads();
});

class ChatHistoryDrawer extends ConsumerWidget {
  const ChatHistoryDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final threadsAsync = ref.watch(threadsProvider);
    final currentThreadId = ref.watch(currentThreadIdProvider);
    final theme = Theme.of(context);

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.primaryColor.withValues(alpha: 0.1),
                border: Border(
                  bottom: BorderSide(color: Colors.grey.shade200),
                ),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.messageSquare,
                      color: theme.primaryColor, size: 24),
                  const SizedBox(width: 12),
                  Text(
                    "Chat History",
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: theme.primaryColor,
                    ),
                  ),
                ],
              ),
            ),

            // New Chat Button
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    await ref
                        .read(aiChatControllerProvider.notifier)
                        .createNewThread();
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(LucideIcons.plus),
                  label: const Text("New Chat"),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),

            const Divider(height: 1),

            // Thread List
            Expanded(
              child: threadsAsync.when(
                data: (threads) {
                  if (threads.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(LucideIcons.inbox,
                              size: 48, color: Colors.grey.shade400),
                          const SizedBox(height: 16),
                          Text(
                            "No conversations yet",
                            style: GoogleFonts.poppins(
                                color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    itemCount: threads.length,
                    itemBuilder: (context, index) {
                      final thread = threads[index];
                      final isActive = thread.id == currentThreadId;

                      return Dismissible(
                        key: Key(thread.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          color: theme.colorScheme.error,
                          child: Icon(LucideIcons.trash2,
                              color: theme.colorScheme.onError),
                        ),
                        confirmDismiss: (_) async {
                          return await showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text("Delete Conversation"),
                              content: const Text(
                                  "This will permanently delete this chat thread."),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: const Text("Cancel"),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                      backgroundColor:
                                          theme.colorScheme.error),
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text("Delete"),
                                ),
                              ],
                            ),
                          );
                        },
                        onDismissed: (_) async {
                          await ref
                              .read(chatThreadRepositoryProvider)
                              .deleteThread(thread.id);
                          
                          // Jika thread yang dihapus adalah yang aktif, reset
                          if (isActive) {
                            ref.read(currentThreadIdProvider.notifier).state = null;
                            ref.read(aiChatControllerProvider.notifier).switchThread(null);
                          }
                          
                          ref.invalidate(threadsProvider);
                        },
                        child: ListTile(
                          selected: isActive,
                          selectedTileColor: theme.primaryColor.withValues(alpha: 0.1),
                          leading: Icon(
                            LucideIcons.messageCircle,
                            color: isActive
                                ? theme.primaryColor
                                : Colors.grey.shade600,
                          ),
                          title: Text(
                            thread.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontWeight:
                                  isActive ? FontWeight.w600 : FontWeight.normal,
                              color: isActive
                                  ? theme.primaryColor
                                  : theme.textTheme.bodyLarge?.color,
                            ),
                          ),
                          subtitle: Text(
                            _formatDate(thread.updatedAt),
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade600),
                          ),
                          onTap: () async {
                            await ref
                                .read(aiChatControllerProvider.notifier)
                                .switchThread(thread.id);
                            if (context.mounted) Navigator.pop(context);
                          },
                        ),
                      );
                    },
                  );
                },
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, stack) => Center(child: Text('Error: $err')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays == 0) {
      return "Today";
    } else if (diff.inDays == 1) {
      return "Yesterday";
    } else if (diff.inDays < 7) {
      return "${diff.inDays} days ago";
    } else {
      return "${date.day}/${date.month}/${date.year}";
    }
  }
}

