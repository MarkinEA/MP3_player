final String tableTags = 'tags';
final String tableSongTags = 'song_tags';

class TagsFields {
  static final List<String> values = [id, name, color, createdAt];
  static final String id = '_id';
  static final String name = 'name';
  static final String color = 'color';
  static final String createdAt = 'created_at';
}

class SongTagsFields {
  static final String id = '_id';
  static final String songId = 'song_id';
  static final String tagId = 'tag_id';
}

class Tag {
  final int? id;
  final String name;

  /// Опциональный цвет чипа, вида '#RRGGBB'. null — тема по умолчанию.
  final String? color;
  final DateTime createdAt;

  const Tag({
    this.id,
    required this.name,
    this.color,
    required this.createdAt,
  });

  Tag copy({
    int? id,
    String? name,
    String? color,
    bool clearColor = false,
    DateTime? createdAt,
  }) => Tag(
    id: id ?? this.id,
    name: name ?? this.name,
    color: clearColor ? null : (color ?? this.color),
    createdAt: createdAt ?? this.createdAt,
  );

  static Tag fromJson(Map<String, Object?> json) => Tag(
    id: json[TagsFields.id] as int?,
    name: json[TagsFields.name] as String,
    color: json[TagsFields.color] as String?,
    createdAt: DateTime.parse(json[TagsFields.createdAt] as String),
  );

  Map<String, Object?> toJson() => {
    TagsFields.id: id,
    TagsFields.name: name,
    TagsFields.color: color,
    TagsFields.createdAt: createdAt.toIso8601String(),
  };
}