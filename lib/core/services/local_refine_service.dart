import 'dart:io';
import 'package:intl/intl.dart';
import 'local_llm_service.dart';
import 'model_downloader_service.dart';

class LocalRefineService {
  LocalRefineService({required this.llm, required this.downloader});

  final LocalLlmService llm;
  final ModelDownloaderService downloader;

  Future<String> refine(String rawText, {required String systemPrompt, DateTime? createdAt}) async {
    if (createdAt != null) {
      final date = DateFormat('yyyy-MM-dd').format(createdAt);
      final titleDate = DateFormat('yy-MM-dd').format(createdAt);
      systemPrompt = '$systemPrompt\n\nPrepend Obsidian YAML frontmatter to your output:\n---\ntitle: <concise title, or "$titleDate diary" if no clear topic>\ncreated: $date\ntags:\n  - <1–3 tags from: journal, diary, note, dream_diary, or topic-specific>\n---';
    }
    final path = await downloader.modelPath();
    if (!await File(path).exists()) {
      throw Exception('Model not downloaded. Go to Settings → Download On-device Model.');
    }

    try {
      await llm.initEngine(modelPath: path, backend: 'gpu', systemPrompt: systemPrompt);
    } catch (_) {
      await llm.initEngine(modelPath: path, backend: 'cpu', systemPrompt: systemPrompt);
    }

    return llm.generate(text: rawText);
  }
}
