import '../../chat/models/chat_message.dart';

class TextVersion {
  const TextVersion({
    required this.id,
    required this.label,
    required this.text,
  });

  final String id;
  final String label;
  final String text;

  TextVersion copyWith({String? label, String? text}) => TextVersion(
        id: id,
        label: label ?? this.label,
        text: text ?? this.text,
      );

  Map<String, dynamic> toJson() => {'id': id, 'label': label, 'text': text};

  factory TextVersion.fromJson(Map<String, dynamic> j) => TextVersion(
        id: j['id'] as String,
        label: j['label'] as String,
        text: j['text'] as String,
      );
}

class Recording {
  const Recording({
    required this.id,
    required this.createdAt,
    required this.durationSeconds,
    required this.versions,
    this.audioPath,
    this.chat,
  });

  final String id;
  final DateTime createdAt;
  final int durationSeconds;
  final String? audioPath;
  final List<TextVersion> versions;
  final RecordingChat? chat;

  // Convenience getters — V1 = raw, V2 = polished
  String get rawText => versions.isNotEmpty ? versions[0].text : '';
  String get polishedText => versions.length > 1 ? versions[1].text : '';

  String get durationLabel {
    final m = durationSeconds ~/ 60;
    final s = durationSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Recording copyWith({
    List<TextVersion>? versions,
    RecordingChat? chat,
    bool removeAudio = false,
    bool clearChat = false,
    // Legacy compat params — update V1/V2 by position
    String? rawText,
    String? polishedText,
  }) {
    if (versions != null || removeAudio || clearChat) {
      var updated = versions ?? this.versions;
      return Recording(
        id: id,
        createdAt: createdAt,
        durationSeconds: durationSeconds,
        audioPath: removeAudio ? null : audioPath,
        versions: updated,
        chat: clearChat ? null : (chat ?? this.chat),
      );
    }

    var updated = List<TextVersion>.from(this.versions);

    if (rawText != null) {
      if (updated.isNotEmpty) {
        updated[0] = updated[0].copyWith(text: rawText);
      } else {
        updated.add(TextVersion(id: 'v1', label: 'Raw', text: rawText));
      }
    }

    if (polishedText != null) {
      if (updated.length > 1) {
        updated[1] = updated[1].copyWith(text: polishedText);
      } else {
        updated.add(
            TextVersion(id: 'v2', label: 'Polished', text: polishedText));
      }
    }

    return Recording(
      id: id,
      createdAt: createdAt,
      durationSeconds: durationSeconds,
      audioPath: audioPath,
      versions: updated,
      chat: chat ?? this.chat,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'createdAt': createdAt.toIso8601String(),
        'durationSeconds': durationSeconds,
        'audioPath': audioPath,
        'versions': versions.map((v) => v.toJson()).toList(),
        if (chat != null) 'chat': chat!.toJson(),
      };

  factory Recording.fromJson(Map<String, dynamic> j) {
    List<TextVersion> versions;

    if (j.containsKey('versions')) {
      versions = (j['versions'] as List<dynamic>)
          .map((e) => TextVersion.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      // Migrate from legacy rawText / polishedText fields
      versions = [];
      final raw = j['rawText'] as String? ?? '';
      final polished = j['polishedText'] as String? ?? '';
      if (raw.isNotEmpty) {
        versions.add(TextVersion(id: 'v1', label: 'Raw', text: raw));
      }
      if (polished.isNotEmpty) {
        versions.add(TextVersion(id: 'v2', label: 'Polished', text: polished));
      }
    }

    return Recording(
      id: j['id'] as String,
      createdAt: DateTime.parse(j['createdAt'] as String),
      durationSeconds: j['durationSeconds'] as int,
      audioPath: j['audioPath'] as String?,
      versions: versions,
      chat: j['chat'] != null
          ? RecordingChat.fromJson(j['chat'] as Map<String, dynamic>)
          : null,
    );
  }
}
