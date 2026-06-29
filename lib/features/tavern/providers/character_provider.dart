import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../transcription/providers/transcription_provider.dart';
import '../models/character.dart';
import '../repositories/character_repository.dart';
import '../services/image_gen_service.dart';

// ── Repository ────────────────────────────────────────────────────────────────

final characterRepositoryProvider = Provider<CharacterRepository>((ref) {
  return CharacterRepository(ref.watch(sharedPreferencesProvider));
});

// ── Characters list ───────────────────────────────────────────────────────────

class CharactersNotifier extends Notifier<List<Character>> {
  @override
  List<Character> build() =>
      ref.read(characterRepositoryProvider).loadAll();

  Future<void> add(Character character) async {
    await ref.read(characterRepositoryProvider).save(character);
    state = [character, ...state];
  }

  Future<void> update(Character character) async {
    await ref.read(characterRepositoryProvider).update(character);
    state = [for (final c in state) c.id == character.id ? character : c];
  }

  Future<void> delete(String id) async {
    await ref.read(characterRepositoryProvider).delete(id);
    state = state.where((c) => c.id != id).toList();
  }
}

final charactersProvider =
    NotifierProvider<CharactersNotifier, List<Character>>(
        CharactersNotifier.new);

// ── Tavern Chat ───────────────────────────────────────────────────────────────

class TavernChatState {
  const TavernChatState({this.isSending = false, this.error});
  final bool isSending;
  final String? error;
}

class TavernChatNotifier
    extends FamilyNotifier<TavernChatState, String> {
  @override
  TavernChatState build(String characterId) => const TavernChatState();

  Character? _character() => ref
      .read(charactersProvider)
      .cast<Character?>()
      .firstWhere((c) => c?.id == arg, orElse: () => null);

  Future<void> sendMessage(String text) async {
    final character = _character();
    if (character == null || text.trim().isEmpty) return;

    state = const TavernChatState(isSending: true);

    final userMsg = TavernMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      isUser: true,
      content: text.trim(),
      createdAt: DateTime.now(),
    );

    final withUser =
        character.copyWith(messages: [...character.messages, userMsg]);
    await ref.read(charactersProvider.notifier).update(withUser);

    try {
      final apiMessages = _buildMessages(withUser);
      final response =
          await ref.read(refineServiceProvider).chat(apiMessages);

      final assistantMsg = TavernMessage(
        id: (DateTime.now().millisecondsSinceEpoch + 1).toString(),
        isUser: false,
        content: response,
        createdAt: DateTime.now(),
      );

      final current = _character() ?? withUser;
      await ref
          .read(charactersProvider.notifier)
          .update(current.copyWith(
              messages: [...current.messages, assistantMsg]));
      state = const TavernChatState();
    } catch (e) {
      state = TavernChatState(error: 'Failed: $e');
    }
  }

  Future<void> clearChat() async {
    final character = _character();
    if (character == null) return;
    await ref
        .read(charactersProvider.notifier)
        .update(character.copyWith(messages: []));
  }

  void clearError() => state = const TavernChatState();

  List<Map<String, String>> _buildMessages(Character character) {
    final systemPrompt = character.persona.isNotEmpty
        ? 'You are ${character.name}. ${character.persona}\n\nStay in character at all times.'
        : 'You are ${character.name}. ${character.description}\n\nStay in character at all times.';

    return [
      {'role': 'system', 'content': systemPrompt},
      if (character.greeting.isNotEmpty)
        {'role': 'assistant', 'content': character.greeting},
      for (final m in character.messages)
        {'role': m.isUser ? 'user' : 'assistant', 'content': m.content},
    ];
  }
}

final tavernChatProvider = NotifierProvider.family<TavernChatNotifier,
    TavernChatState, String>(TavernChatNotifier.new);

// ── Image Generation ──────────────────────────────────────────────────────────

final imageGenServiceProvider = Provider<ImageGenService?>((ref) {
  final apiKey = ref.watch(siliconFlowApiKeyProvider);
  if (apiKey.isEmpty) return null;
  return ImageGenService(apiKey: apiKey);
});

class ImageGenState {
  const ImageGenState({
    this.isGenerating = false,
    this.resultUrl,
    this.error,
    this.selectedModel = 'black-forest-labs/flux-schnell',
  });

  final bool isGenerating;
  final String? resultUrl;
  final String? error;
  final String selectedModel;

  static const _unset = Object();

  ImageGenState copyWith({
    bool? isGenerating,
    String? resultUrl,
    Object? error = _unset,
    String? selectedModel,
  }) =>
      ImageGenState(
        isGenerating: isGenerating ?? this.isGenerating,
        resultUrl: resultUrl ?? this.resultUrl,
        error: identical(error, _unset) ? this.error : error as String?,
        selectedModel: selectedModel ?? this.selectedModel,
      );
}

class ImageGenNotifier extends Notifier<ImageGenState> {
  @override
  ImageGenState build() => const ImageGenState();

  Future<void> generate(String prompt) async {
    final service = ref.read(imageGenServiceProvider);
    if (service == null) {
      state = const ImageGenState(
          error: 'No OpenRouter API key configured in Settings → API Keys.');
      return;
    }
    state = state.copyWith(isGenerating: true, error: null);
    try {
      final url = await service.generate(prompt, model: state.selectedModel);
      state = state.copyWith(isGenerating: false, resultUrl: url);
    } catch (e) {
      state = state.copyWith(isGenerating: false, error: 'Generation failed: $e');
    }
  }

  void setModel(String model) => state = state.copyWith(selectedModel: model);
  void clearResult() => state = state.copyWith(resultUrl: null);
  void clearError() => state = state.copyWith(error: null);
}

final imageGenProvider =
    NotifierProvider<ImageGenNotifier, ImageGenState>(ImageGenNotifier.new);
