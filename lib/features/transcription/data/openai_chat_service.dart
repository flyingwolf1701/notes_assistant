import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';

class OpenAiChatService {
  OpenAiChatService({
    required String baseUrl,
    required String apiKey,
    required this.model,
  }) : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          headers: {'Authorization': 'Bearer $apiKey'},
        ));

  final Dio _dio;
  final String model;

  Future<String> chat(List<Map<String, String>> messages) async {
    final response = await _dio.post<Map<String, dynamic>>(
      '/chat/completions',
      data: jsonEncode({'model': model, 'messages': messages}),
    );
    final choices = response.data?['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) return '';
    return (choices.first['message']['content'] as String?) ?? '';
  }

  Future<String> refine(String rawText, {required String systemPrompt, DateTime? createdAt}) async {
    final effectivePrompt = createdAt != null
        ? '$systemPrompt\n\nPrepend Obsidian YAML frontmatter to your output:\n---\ntitle: <concise title, or "${DateFormat('yy-MM-dd').format(createdAt)} diary" if no clear topic>\ncreated: ${DateFormat('yyyy-MM-dd').format(createdAt)}\ntags:\n  - <1–3 tags from: journal, diary, note, dream_diary, or topic-specific>\n---'
        : systemPrompt;

    final response = await _dio.post<Map<String, dynamic>>(
      '/chat/completions',
      data: jsonEncode({
        'model': model,
        'messages': [
          {'role': 'system', 'content': effectivePrompt},
          {'role': 'user', 'content': '<transcription>\n$rawText\n</transcription>'},
        ],
      }),
    );

    final choices = response.data?['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) return rawText;
    return (choices.first['message']['content'] as String?) ?? rawText;
  }
}
