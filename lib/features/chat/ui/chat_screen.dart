import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../recordings/models/recording.dart';
import '../../recordings/providers/recordings_provider.dart';
import '../models/chat_message.dart';
import '../providers/chat_provider.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    this.recordingId,
    this.initialContextVersionIds = const [],
  });

  final String? recordingId;
  final List<String> initialContextVersionIds;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    final rid = widget.recordingId;
    if (rid != null && widget.initialContextVersionIds.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final notifier = ref.read(chatProvider(rid).notifier);
        for (final id in widget.initialContextVersionIds) {
          notifier.initContext(id);
        }
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send(String recordingId) async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    _scrollToBottom();
    await ref.read(chatProvider(recordingId).notifier).sendMessage(text);
    _scrollToBottom();
  }

  Future<void> _sendFree() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    _scrollToBottom();
    await ref.read(freeChatProvider.notifier).sendMessage(text);
    _scrollToBottom();
  }

  Widget _buildFreeChat(BuildContext context) {
    final chatState = ref.watch(freeChatProvider);
    final notifier = ref.read(freeChatProvider.notifier);
    final messages = chatState.messages;
    final scheme = Theme.of(context).colorScheme;

    ref.listen(freeChatProvider, (_, next) {
      if (!next.isSending) _scrollToBottom();
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat'),
        actions: [
          if (messages.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear chat',
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Clear chat?'),
                    content: const Text('This cannot be undone.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel')),
                      TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Clear')),
                    ],
                  ),
                );
                if (ok == true) notifier.clearChat();
              },
            ),
        ],
      ),
      body: Column(
        children: [
          _FreeChatContextBar(
            contextItems: chatState.contextItems,
            onAdd: notifier.addContext,
            onRemove: notifier.removeContext,
          ),
          const Divider(height: 1),
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Text(
                      chatState.contextItems.isEmpty
                          ? 'Ask anything, or tap + to add a note as context.'
                          : 'Ask anything about your note.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                    itemCount: messages.length,
                    itemBuilder: (_, i) =>
                        _MessageBubble(message: messages[i], onApply: null),
                  ),
          ),
          if (chatState.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(chatState.error!,
                        style: TextStyle(color: scheme.error, fontSize: 12)),
                  ),
                  TextButton(
                    onPressed: notifier.clearError,
                    child: const Text('Dismiss'),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      maxLines: 4,
                      minLines: 1,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: 'Ask something...',
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        isDense: true,
                        filled: true,
                        fillColor: scheme.surfaceContainerLow,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  chatState.isSending
                      ? const SizedBox(
                          width: 40,
                          height: 40,
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton.filled(
                          icon: const Icon(Icons.send, size: 18),
                          onPressed: _sendFree,
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.recordingId == null) return _buildFreeChat(context);

    final recording = ref.watch(recordingsProvider).cast<Recording?>().firstWhere(
          (r) => r?.id == widget.recordingId,
          orElse: () => null,
        );

    if (recording == null) {
      return const Scaffold(body: Center(child: Text('Recording not found.')));
    }

    final chatState = ref.watch(chatProvider(recording.id));
    final messages = recording.chat?.messages ?? [];
    final contextIds = recording.chat?.contextVersionIds ?? [];
    final scheme = Theme.of(context).colorScheme;

    // Scroll when messages update
    ref.listen(recordingsProvider, (_, __) => _scrollToBottom());

    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat('MMM d, yyyy  h:mm a').format(recording.createdAt)),
        actions: [
          if (messages.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear chat',
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Clear chat history?'),
                    content: const Text('This cannot be undone.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel')),
                      TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Clear')),
                    ],
                  ),
                );
                if (ok == true) {
                  await ref
                      .read(recordingsProvider.notifier)
                      .update(recording.copyWith(clearChat: true));
                }
              },
            ),
        ],
      ),
      body: Column(
        children: [
          // ── Context bar ──────────────────────────────────────────────
          _ContextBar(
            recording: recording,
            contextIds: contextIds,
            onAdd: (id) =>
                ref.read(chatProvider(recording.id).notifier).addContext(id),
            onRemove: (id) =>
                ref.read(chatProvider(recording.id).notifier).removeContext(id),
          ),
          const Divider(height: 1),

          // ── Messages ─────────────────────────────────────────────────
          Expanded(
            child: messages.isEmpty
                ? Center(
                    child: Text(
                      contextIds.isEmpty
                          ? 'No context selected.\nTap + to add text versions.'
                          : 'Ask anything about your text.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollCtrl,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                    itemCount: messages.length,
                    itemBuilder: (_, i) => _MessageBubble(
                      message: messages[i],
                      onApply: messages[i].isUser
                          ? null
                          : () async {
                              await ref
                                  .read(chatProvider(recording.id).notifier)
                                  .applyAsNewVersion(messages[i].content);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Applied as new version'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                    ),
                  ),
          ),

          // ── Error ────────────────────────────────────────────────────
          if (chatState.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      chatState.error!,
                      style: TextStyle(color: scheme.error, fontSize: 12),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(chatProvider(recording.id).notifier).clearError(),
                    child: const Text('Dismiss'),
                  ),
                ],
              ),
            ),

          // ── Input ────────────────────────────────────────────────────
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      maxLines: 4,
                      minLines: 1,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: 'Ask something...',
                        border: const OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        isDense: true,
                        filled: true,
                        fillColor: scheme.surfaceContainerLow,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  chatState.isSending
                      ? const SizedBox(
                          width: 40,
                          height: 40,
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : IconButton.filled(
                          icon: const Icon(Icons.send, size: 18),
                          onPressed: () => _send(recording.id),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Free chat context bar ─────────────────────────────────────────────────────

class _FreeChatContextBar extends ConsumerWidget {
  const _FreeChatContextBar({
    required this.contextItems,
    required this.onAdd,
    required this.onRemove,
  });

  final List<FreeChatContext> contextItems;
  final void Function(FreeChatContext) onAdd;
  final void Function(String id) onRemove;

  void _showPicker(BuildContext context, WidgetRef ref) {
    final recordings = ref.read(recordingsProvider);
    final addedIds = contextItems.map((c) => c.id).toSet();
    final available = recordings
        .where((r) =>
            !addedIds.contains(r.id) &&
            (r.polishedText.isNotEmpty || r.rawText.isNotEmpty))
        .toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(recordings.isEmpty
                ? 'No notes yet.'
                : 'All notes already added as context.')),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Add note as context'),
        children: [
          for (final r in available)
            SimpleDialogOption(
              onPressed: () {
                final text =
                    r.polishedText.isNotEmpty ? r.polishedText : r.rawText;
                final label =
                    DateFormat('MMM d, h:mm a').format(r.createdAt);
                onAdd(FreeChatContext(id: r.id, label: label, text: text));
                Navigator.pop(context);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(DateFormat('MMM d, h:mm a').format(r.createdAt)),
                  Builder(builder: (ctx) {
                    final preview = r.polishedText.isNotEmpty
                        ? r.polishedText
                        : r.rawText;
                    return Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(ctx).textTheme.bodySmall,
                    );
                  }),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          for (final ctx in contextItems)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Chip(
                label: Text(ctx.label),
                onDeleted: () => onRemove(ctx.id),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ActionChip(
            avatar: const Icon(Icons.add, size: 16),
            label: const Text('Add note'),
            onPressed: () => _showPicker(context, ref),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}

// ── Context bar ────────────────────────────────────────────────────────────────

class _ContextBar extends StatelessWidget {
  const _ContextBar({
    required this.recording,
    required this.contextIds,
    required this.onAdd,
    required this.onRemove,
  });

  final Recording recording;
  final List<String> contextIds;
  final void Function(String versionId) onAdd;
  final void Function(String versionId) onRemove;

  void _showAddDialog(BuildContext context) {
    final available = recording.versions
        .where((v) => !contextIds.contains(v.id))
        .toList();
    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All versions are already in context.')),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (_) => SimpleDialog(
        title: const Text('Add to context'),
        children: [
          for (final v in available)
            SimpleDialogOption(
              onPressed: () {
                onAdd(v.id);
                Navigator.pop(context);
              },
              child: Text(v.label),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final contextVersions =
        recording.versions.where((v) => contextIds.contains(v.id)).toList();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          for (final v in contextVersions)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Chip(
                label: Text(v.label),
                onDeleted: () => onRemove(v.id),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ActionChip(
            avatar: const Icon(Icons.add, size: 16),
            label: const Text('Add context'),
            onPressed: () => _showAddDialog(context),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}

// ── Message bubble ─────────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, this.onApply});

  final ChatMessage message;
  final VoidCallback? onApply;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isUser = message.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.8,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isUser
                  ? scheme.primaryContainer
                  : scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isUser ? 16 : 4),
                bottomRight: Radius.circular(isUser ? 4 : 16),
              ),
            ),
            child: SelectableText(
              message.content,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: isUser
                        ? scheme.onPrimaryContainer
                        : scheme.onSurface,
                  ),
            ),
          ),
          if (onApply != null) ...[
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: onApply,
              icon: const Icon(Icons.add_circle_outline, size: 14),
              label: const Text('Apply as new version'),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                textStyle: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
