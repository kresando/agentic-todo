import 'package:flutter/material.dart';
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart' as types;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_app/features/ai_planner/presentation/ai_controller.dart';
import 'package:mobile_app/features/ai_planner/presentation/widgets/chat_history_drawer.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:google_fonts/google_fonts.dart';

class AiChatScreen extends ConsumerWidget {
  const AiChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(aiChatControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      // Menggunakan warna background aplikasi agar seamless
      backgroundColor: theme.scaffoldBackgroundColor,
      drawer: const ChatHistoryDrawer(), // Tambahkan drawer
      appBar: AppBar(
        title: Text(
          "AI Planner",
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(LucideIcons.menu),
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.arrowLeft),
            onPressed: () => Navigator.pop(context),
          ),
        ],
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
      ),
      body: Chat(
        messages: messages,
        onSendPressed: (types.PartialText message) {
          try {
            ref.read(aiChatControllerProvider.notifier).handleSend(message);
          } catch (e) {
            debugPrint("Error: $e");
          }
        },
        user: const types.User(id: 'user'),

        // 1. Custom Message Builder (Typing, Proposal, System Notification)
        customMessageBuilder: (message, {required messageWidth}) {
          final type = message.metadata?['type'];

          if (type == 'typing') {
            return const _TypingIndicatorBubble();
          } else if (type == 'proposal') {
            // Render Proposal Card
            return _ProposalCard(message: message, messageWidth: messageWidth);
          } else if (type == 'system_notification') {
            // Render System Notification (Success Message)
            return _SystemNotificationBubble(
                text: message.metadata?['text'] ?? "Notification",
                messageWidth: messageWidth);
          }
          return const SizedBox.shrink();
        },

        // 2. Custom Text Message Bubble (Agar User & AI konsisten)
        textMessageBuilder: (message,
            {required messageWidth, required showName}) {
          final isUser = message.author.id == 'user';
          return _CustomTextBubble(
            message: message,
            isUser: isUser,
            messageWidth: messageWidth,
          );
        },

        // 3. Tema yang disesuaikan agar Input Bar menyatu
        theme: DefaultChatTheme(
          // Bubble colors set to transparent to remove default wrapper styling
          primaryColor: Colors.transparent,
          secondaryColor: Colors.transparent,

          backgroundColor: theme.scaffoldBackgroundColor,

          // Input Bar Styling
          inputBackgroundColor: theme.colorScheme.surface,
          inputTextColor: theme.colorScheme.onSurface,
          inputBorderRadius:
              BorderRadius.circular(24), // Radius lebih proporsional

          // Padding container luar
          inputPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          // Spacing eksternal (mengambang dari bawah)
          inputMargin:
              const EdgeInsets.only(left: 16, right: 16, bottom: 12, top: 8),

          // Padding internal TEXTFIELD agar teks tidak menabrak border bulat
          inputTextDecoration: InputDecoration(
            isDense: true, // Mengurangi tinggi default
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            filled: true,
            fillColor: theme.colorScheme.surface,
            hintStyle: GoogleFonts.poppins(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),

          // Text Styling - Pastikan warna text kontras dengan bubble custom kita
          sentMessageBodyTextStyle: GoogleFonts.poppins(
            color: theme.colorScheme.onPrimary,
            fontSize: 15,
          ),
          receivedMessageBodyTextStyle: GoogleFonts.poppins(
            color: theme.colorScheme.onSurface,
            fontSize: 15,
          ),
        ),

        emptyState: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color:
                      theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
                  shape: BoxShape.circle,
                ),
                child: Icon(LucideIcons.sparkles,
                    size: 48, color: theme.primaryColor),
              ),
              const SizedBox(height: 24),
              Text(
                "Ada yang bisa saya bantu?",
                style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 8),
              Text(
                "Minta saya buatkan jadwal atau daftar tugas.",
                style: GoogleFonts.poppins(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- WIDGETS ---

class _CustomTextBubble extends StatelessWidget {
  final types.TextMessage message;
  final bool isUser;
  final int messageWidth;

  const _CustomTextBubble({
    required this.message,
    required this.isUser,
    required this.messageWidth,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        constraints: BoxConstraints(maxWidth: messageWidth.toDouble()),
        decoration: BoxDecoration(
          color: isUser
              ? theme.colorScheme.primary
              : theme
                  .colorScheme.surfaceContainerHighest, // Warna abu-abu modern
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: isUser
                ? const Radius.circular(20)
                : const Radius.circular(4), // Lancip di kiri bawah (AI)
            bottomRight: isUser
                ? const Radius.circular(4)
                : const Radius.circular(20), // Lancip di kanan bawah (User)
          ),
        ),
        child: Text(
          message.text,
          style: GoogleFonts.poppins(
            color: isUser
                ? theme.colorScheme.onPrimary
                : theme.colorScheme.onSurface,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}

class _SystemNotificationBubble extends StatelessWidget {
  final String text;
  final int messageWidth;

  const _SystemNotificationBubble(
      {required this.text, required this.messageWidth});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.center, // Center notification
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.green.shade50, // Soft green background
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green.shade200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.checkCircle,
                size: 18, color: Colors.green.shade700),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: GoogleFonts.poppins(
                    color: Colors.green.shade800,
                    fontSize: 13,
                    fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProposalCard extends ConsumerWidget {
  final types.CustomMessage message;
  final int messageWidth;

  const _ProposalCard({required this.message, required this.messageWidth});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tasks = message.metadata?['tasks'] as List<dynamic>? ?? [];
    final isSaved = message.metadata?['isSaved'] == true;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: messageWidth.toDouble(),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 8,
                offset: const Offset(0, 4),
              )
            ]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(LucideIcons.listChecks,
                    color: theme.primaryColor, size: 20),
                const SizedBox(width: 8),
                Text(
                  "Proposed Tasks",
                  style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: theme.colorScheme.onSurface),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...tasks.map((t) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Icon(Icons.circle, size: 6, color: Colors.grey),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          t['title'] ?? 'Task',
                          style: GoogleFonts.poppins(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                )),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: isSaved
                    ? null // Disable jika sudah disimpan
                    : () {
                        ref
                            .read(aiChatControllerProvider.notifier)
                            .saveProposedTasks(message.id, tasks);
                      },
                icon: Icon(isSaved ? Icons.check_circle : Icons.check),
                label: Text(
                    isSaved ? "Saved to To-Do List" : "Save to To-Do List"),
                style: FilledButton.styleFrom(
                    backgroundColor: isSaved ? Colors.grey : theme.primaryColor,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12))),
              ),
            )
          ],
        ),
      ),
    );
  }
}

class _TypingIndicatorBubble extends StatefulWidget {
  const _TypingIndicatorBubble();

  @override
  State<_TypingIndicatorBubble> createState() => _TypingIndicatorBubbleState();
}

class _TypingIndicatorBubbleState extends State<_TypingIndicatorBubble>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(left: 16, right: 80, bottom: 8, top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: theme
              .colorScheme.surfaceContainerHighest, // Sama dengan bubble AI
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
            bottomRight: Radius.circular(20),
            bottomLeft: Radius.circular(4), // Lancip di kiri bawah
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AnimatedDot(controller: _controller, index: 0),
            const SizedBox(width: 4),
            _AnimatedDot(controller: _controller, index: 1),
            const SizedBox(width: 4),
            _AnimatedDot(controller: _controller, index: 2),
          ],
        ),
      ),
    );
  }
}

class _AnimatedDot extends StatelessWidget {
  final AnimationController controller;
  final int index;

  const _AnimatedDot({required this.controller, required this.index});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final delay = index * 0.2;
        final value = (controller.value + delay) % 1.0;
        final opacity = (value < 0.5) ? value * 2 : 2 - (value * 2);
        final scale = 0.8 + (opacity * 0.4);

        return Transform.scale(
          scale: scale,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .primary
                  .withValues(alpha: 0.5 + (opacity * 0.5)),
              shape: BoxShape.circle,
            ),
          ),
        );
      },
    );
  }
}
