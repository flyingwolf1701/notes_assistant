import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../recordings/models/recording.dart';
import '../../recordings/providers/recordings_provider.dart';
import '../../transcription/providers/transcription_provider.dart';
import '../models/chat_message.dart';

class ChatState {
  const ChatState({this.isSending = false, this.error});
  final bool isSending;
  final String? error;
}

class ChatNotifier extends FamilyNotifier<ChatState, String> {
  @override
  ChatState build(String arg) => const ChatState();

  String get _id => arg;

  Recording? _recording() => ref
      .read(recordingsProvider)
      .cast<Recording?>()
      .firstWhere((r) => r?.id == _id, orElse: () => null);

  Future<void> _save(Recording updated) =>
      ref.read(recordingsProvider.notifier).update(updated);

  // ── Context ───────────────────────────────────────────────────────────────

  Future<void> initContext(String versionId) async {
    final r = _recording();
    if (r == null) return;
    final chat = r.chat ?? const RecordingChat();
    if (chat.contextVersionIds.contains(versionId)) return;
    await _save(r.copyWith(
      chat: chat.copyWith(
          contextVersionIds: [...chat.contextVersionIds, versionId]),
    ));
  }

  Future<void> addContext(String versionId) => initContext(versionId);

  Future<void> removeContext(String versionId) async {
    final r = _recording();
    if (r == null || r.chat == null) return;
    await _save(r.copyWith(
      chat: r.chat!.copyWith(
        contextVersionIds:
            r.chat!.contextVersionIds.where((id) => id != versionId).toList(),
      ),
    ));
  }

  // ── Messaging ─────────────────────────────────────────────────────────────

  Future<void> sendMessage(String text) async {
    final r = _recording();
    if (r == null || text.trim().isEmpty) return;

    state = const ChatState(isSending: true);

    final userMsg = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      isUser: true,
      content: text.trim(),
      createdAt: DateTime.now(),
    );

    final chat = r.chat ?? const RecordingChat();
    final withUser = r.copyWith(
      chat: chat.copyWith(messages: [...chat.messages, userMsg]),
    );
    await _save(withUser);

    try {
      final apiMessages = _buildMessages(withUser);
      final response =
          await ref.read(refineServiceProvider).chat(apiMessages);

      final assistantMsg = ChatMessage(
        id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        isUser: false,
        content: response,
        createdAt: DateTime.now(),
      );

      final current = _recording() ?? withUser;
      final currentChat = current.chat ?? withUser.chat!;
      await _save(current.copyWith(
        chat: currentChat.copyWith(
            messages: [...currentChat.messages, assistantMsg]),
      ));

      state = const ChatState();
    } catch (e) {
      state = ChatState(error: 'Failed: $e');
    }
  }

  // ── Apply result ──────────────────────────────────────────────────────────

  Future<void> applyAsNewVersion(String content) async {
    final r = _recording();
    if (r == null) return;
    final newId = DateTime.now().millisecondsSinceEpoch.toString();
    final n = r.versions.length + 1;
    final newVersion = TextVersion(id: newId, label: 'V$n', text: content);
    await _save(r.copyWith(versions: [...r.versions, newVersion]));
  }

  void clearError() => state = const ChatState();

  // ── Helpers ───────────────────────────────────────────────────────────────

  List<Map<String, String>> _buildMessages(Recording r) {
    return [
      {'role': 'system', 'content': _systemPrompt(r)},
      for (final m in r.chat!.messages)
        {'role': m.isUser ? 'user' : 'assistant', 'content': m.content},
    ];
  }

  String _systemPrompt(Recording r) {
    final chat = r.chat;
    final contextVersions = chat == null
        ? <TextVersion>[]
        : r.versions
            .where((v) => chat.contextVersionIds.contains(v.id))
            .toList();

    if (contextVersions.isEmpty) {
      return 'You are a helpful text editing assistant.';
    }

    final buf = StringBuffer()
      ..writeln(
          'You are a text editing assistant helping the user refine transcribed text.')
      ..writeln();
    for (final v in contextVersions) {
      buf
        ..writeln('--- ${v.label} ---')
        ..writeln(v.text)
        ..writeln('---')
        ..writeln();
    }
    buf.writeln(
        'Help the user edit, reformat, or improve this text. When providing a revised version, present it clearly.');
    return buf.toString();
  }
}

final chatProvider =
    NotifierProvider.family<ChatNotifier, ChatState, String>(ChatNotifier.new);

// ── Free Chat ─────────────────────────────────────────────────────────────────

class FreeChatContext {
  const FreeChatContext(
      {required this.id, required this.label, required this.text});
  final String id;
  final String label;
  final String text;
}

class FreeChatState {
  const FreeChatState({
    this.isSending = false,
    this.error,
    this.messages = const [],
    this.contextItems = const [],
  });
  final bool isSending;
  final String? error;
  final List<ChatMessage> messages;
  final List<FreeChatContext> contextItems;

  static const _unset = Object();

  FreeChatState copyWith({
    bool? isSending,
    Object? error = _unset,
    List<ChatMessage>? messages,
    List<FreeChatContext>? contextItems,
  }) =>
      FreeChatState(
        isSending: isSending ?? this.isSending,
        error: identical(error, _unset) ? this.error : error as String?,
        messages: messages ?? this.messages,
        contextItems: contextItems ?? this.contextItems,
      );
}

class FreeChatNotifier extends Notifier<FreeChatState> {
  @override
  FreeChatState build() => const FreeChatState();

  void addContext(FreeChatContext ctx) {
    if (state.contextItems.any((c) => c.id == ctx.id)) return;
    state = state.copyWith(contextItems: [...state.contextItems, ctx]);
  }

  void removeContext(String id) {
    state = state.copyWith(
      contextItems: state.contextItems.where((c) => c.id != id).toList(),
    );
  }

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty) return;
    final userMsg = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      isUser: true,
      content: text.trim(),
      createdAt: DateTime.now(),
    );
    final messages = [...state.messages, userMsg];
    state = state.copyWith(messages: messages, isSending: true);

    try {
      final apiMessages = [
        {'role': 'system', 'content': _systemPrompt()},
        for (final m in messages)
          {'role': m.isUser ? 'user' : 'assistant', 'content': m.content},
      ];
      final response = await ref.read(refineServiceProvider).chat(apiMessages);
      final assistantMsg = ChatMessage(
        id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        isUser: false,
        content: response,
        createdAt: DateTime.now(),
      );
      state = state.copyWith(
        messages: [...state.messages, assistantMsg],
        isSending: false,
      );
    } catch (e) {
      state = state.copyWith(isSending: false, error: 'Failed: $e');
    }
  }

  void clearChat() => state = const FreeChatState();

  void clearError() => state = state.copyWith(error: null);

  String _systemPrompt() {
    if (state.contextItems.isEmpty) {
      return 'You are a helpful assistant.';
    }
    final buf = StringBuffer()
      ..writeln(
          'You are a helpful assistant helping the user work with their notes.')
      ..writeln();
    for (final ctx in state.contextItems) {
      buf
        ..writeln('--- ${ctx.label} ---')
        ..writeln(ctx.text)
        ..writeln('---')
        ..writeln();
    }
    buf.writeln('Help the user edit, reformat, or discuss this content.');
    return buf.toString();
  }
}

final freeChatProvider =
    NotifierProvider<FreeChatNotifier, FreeChatState>(FreeChatNotifier.new);
