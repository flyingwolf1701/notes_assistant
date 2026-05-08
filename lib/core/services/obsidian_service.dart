import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class ObsidianService {
  Future<bool> sendNote({
    required String content,
    required DateTime createdAt,
    String vault = '',
  }) async {
    final fallbackTitle = '${DateFormat('yy-MM-dd').format(createdAt)} diary';
    final created = DateFormat('yyyy-MM-dd').format(createdAt);

    // AI-polished content already has frontmatter; only add it for raw text
    final fullContent = content.trimLeft().startsWith('---')
        ? content
        : '---\ntitle: $fallbackTitle\ncreated: $created\n---\n\n$content';

    // Extract title from frontmatter for the filename, or use fallback
    final titleMatch = RegExp(r'^---\s*\ntitle:\s*(.+)', multiLine: false)
        .firstMatch(fullContent.trimLeft());
    final name = titleMatch?.group(1)?.trim() ?? fallbackTitle;

    final params = <String, String>{
      if (vault.isNotEmpty) 'vault': vault,
      'name': name,
      'content': fullContent,
    };
    final uri = Uri(scheme: 'obsidian', host: 'new', queryParameters: params);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
