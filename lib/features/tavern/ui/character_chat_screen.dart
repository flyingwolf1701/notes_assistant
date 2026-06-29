import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/character.dart';
import '../providers/character_provider.dart';
import 'character_edit_screen.dart';

class CharacterChatScreen extends ConsumerStatefulWidget {
  const CharacterChatScreen({super.key, required this.characterId});
  final String characterId;

  @override
  ConsumerState<CharacterChatScreen> createState() =>
      _CharacterChatScreenState();
}

class _CharacterChatScreenState extends ConsumerState<CharacterChatScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();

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

  Future<void> _send(Character character) async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    _scrollToBottom();
    await ref
        .read(tavernChatProvider(widget.characterId).notifier)
        .sendMessage(text);
    _scrollToBottom();
  }

  Widget _buildBackground(String? path) {
    if (path == null) return const SizedBox.shrink();
    final isNetwork = path.startsWith('http');
    return Positioned.fill(
      child: Opacity(
        opacity: 0.2,
        child: isNetwork
            ? Image.network(path, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink())
            : Image.file(File(path), fit: BoxFit.cover),
      ),
    );
  }

  Widget _avatar(String? path, String name, double size) {
    if (path != null && !path.startsWith('http') && !path.startsWith('data:')) {
      return CircleAvatar(
        radius: size / 2,
        backgroundImage: FileImage(File(path)),
      );
    }
    if (path != null && path.startsWith('http')) {
      return CircleAvatar(
        radius: size / 2,
        backgroundImage: NetworkImage(path),
      );
    }
    return CircleAvatar(
      radius: size / 2,
      child: Text(name.isNotEmpty ? name[0].toUpperCase() : '?'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final character = ref.watch(charactersProvider)
        .cast<Character?>()
        .firstWhere((c) => c?.id == widget.characterId, orElse: () => null);

    if (character == null) {
      return const Scaffold(body: Center(child: Text('Character not found.')));
    }

    final chatState = ref.watch(tavernChatProvider(widget.characterId));
    final scheme = Theme.of(context).colorScheme;

    ref.listen(charactersProvider, (_, __) => _scrollToBottom());

    final messages = character.messages;
    final hasGreeting =
        character.greeting.isNotEmpty && messages.isEmpty && !chatState.isSending;

    return Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: const EdgeInsets.all(8),
          child: _avatar(character.avatarPath, character.name, 36),
        ),
        title: Text(character.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit character',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => CharacterEditScreen(character: character),
              ),
            ),
          ),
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
                if (ok == true) {
                  await ref
                      .read(tavernChatProvider(widget.characterId).notifier)
                      .clearChat();
                }
              },
            ),
        ],
      ),
      body: Stack(
        children: [
          _buildBackground(character.backgroundPath),
          Column(
            children: [
              Expanded(
                child: hasGreeting
                    ? ListView(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                        children: [
                          _TavernBubble(
                            content: character.greeting,
                            isUser: false,
                            character: character,
                            avatarBuilder: (c) =>
                                _avatar(c.avatarPath, c.name, 32),
                          ),
                        ],
                      )
                    : messages.isEmpty
                        ? Center(
                            child: Text(
                              'Say something to ${character.name}…',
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
                            itemBuilder: (_, i) => _TavernBubble(
                              content: messages[i].content,
                              isUser: messages[i].isUser,
                              character: character,
                              avatarBuilder: (c) =>
                                  _avatar(c.avatarPath, c.name, 32),
                            ),
                          ),
              ),

              // Error
              if (chatState.error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(chatState.error!,
                            style:
                                TextStyle(color: scheme.error, fontSize: 12)),
                      ),
                      TextButton(
                        onPressed: ref
                            .read(tavernChatProvider(widget.characterId)
                                .notifier)
                            .clearError,
                        child: const Text('Dismiss'),
                      ),
                    ],
                  ),
                ),

              // Input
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
                            hintText: 'Say something…',
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            isDense: true,
                            filled: true,
                            fillColor: scheme.surfaceContainerLow
                                .withValues(alpha: 0.9),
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
                                child: CircularProgressIndicator(
                                    strokeWidth: 2),
                              ),
                            )
                          : IconButton.filled(
                              icon: const Icon(Icons.send, size: 18),
                              onPressed: () => _send(character),
                            ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Message bubble ─────────────────────────────────────────────────────────────

class _TavernBubble extends StatelessWidget {
  const _TavernBubble({
    required this.content,
    required this.isUser,
    required this.character,
    required this.avatarBuilder,
  });

  final String content;
  final bool isUser;
  final Character character;
  final Widget Function(Character) avatarBuilder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            avatarBuilder(character),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: isUser
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHigh.withValues(alpha: 0.95),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
              ),
              child: SelectableText(
                content,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isUser
                          ? scheme.onPrimaryContainer
                          : scheme.onSurface,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
