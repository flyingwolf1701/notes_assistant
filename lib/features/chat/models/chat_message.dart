class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.isUser,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final bool isUser;
  final String content;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: j['id'] as String,
        isUser: j['isUser'] as bool,
        content: j['content'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class RecordingChat {
  const RecordingChat({
    this.contextVersionIds = const [],
    this.messages = const [],
  });

  final List<String> contextVersionIds;
  final List<ChatMessage> messages;

  RecordingChat copyWith({
    List<String>? contextVersionIds,
    List<ChatMessage>? messages,
  }) =>
      RecordingChat(
        contextVersionIds: contextVersionIds ?? this.contextVersionIds,
        messages: messages ?? this.messages,
      );

  Map<String, dynamic> toJson() => {
        'contextVersionIds': contextVersionIds,
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory RecordingChat.fromJson(Map<String, dynamic> j) => RecordingChat(
        contextVersionIds:
            (j['contextVersionIds'] as List<dynamic>).cast<String>(),
        messages: (j['messages'] as List<dynamic>)
            .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
