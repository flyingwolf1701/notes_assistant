class TavernMessage {
  const TavernMessage({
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

  factory TavernMessage.fromJson(Map<String, dynamic> j) => TavernMessage(
        id: j['id'] as String,
        isUser: j['isUser'] as bool,
        content: j['content'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

class Character {
  const Character({
    required this.id,
    required this.name,
    required this.description,
    required this.persona,
    required this.greeting,
    required this.createdAt,
    this.avatarPath,
    this.backgroundPath,
    this.messages = const [],
  });

  final String id;
  final String name;
  final String description;
  final String persona;
  final String greeting;
  // Local file path or https:// URL
  final String? avatarPath;
  final String? backgroundPath;
  final List<TavernMessage> messages;
  final DateTime createdAt;

  Character copyWith({
    String? name,
    String? description,
    String? persona,
    String? greeting,
    String? avatarPath,
    String? backgroundPath,
    List<TavernMessage>? messages,
    bool clearAvatar = false,
    bool clearBackground = false,
  }) =>
      Character(
        id: id,
        createdAt: createdAt,
        name: name ?? this.name,
        description: description ?? this.description,
        persona: persona ?? this.persona,
        greeting: greeting ?? this.greeting,
        avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
        backgroundPath:
            clearBackground ? null : (backgroundPath ?? this.backgroundPath),
        messages: messages ?? this.messages,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'persona': persona,
        'greeting': greeting,
        'createdAt': createdAt.toIso8601String(),
        if (avatarPath != null) 'avatarPath': avatarPath,
        if (backgroundPath != null) 'backgroundPath': backgroundPath,
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory Character.fromJson(Map<String, dynamic> j) => Character(
        id: j['id'] as String,
        name: j['name'] as String,
        description: j['description'] as String? ?? '',
        persona: j['persona'] as String? ?? '',
        greeting: j['greeting'] as String? ?? '',
        createdAt: DateTime.parse(j['createdAt'] as String),
        avatarPath: j['avatarPath'] as String?,
        backgroundPath: j['backgroundPath'] as String?,
        messages: (j['messages'] as List<dynamic>? ?? [])
            .map((e) => TavernMessage.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
