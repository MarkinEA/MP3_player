// ==========================================
// МОДЕЛЬ АЛЬБОМА
// ==========================================

final String tableAlbums = 'albums';

class AlbumsFields {
  static final List<String> values = [
    id, title, releaseDate, artworkPath, description, createdAt,
  ];

  static final String id = '_id';
  static final String title = 'title';
  static final String releaseDate = 'release_date';
  static final String artworkPath = 'artworkPath';
  static final String description = 'description';
  static final String createdAt = 'created_at';
}

class Album {
  final int? id;
  final String title;
  final DateTime? releaseDate;
  final String? artworkPath;
  final String? description;
  final DateTime createdAt;

  const Album({
    this.id,
    required this.title,
    this.releaseDate,
    this.artworkPath,
    this.description,
    required this.createdAt,
  });

  Album copy({
    int? id,
    String? title,
    DateTime? releaseDate,
    bool clearReleaseDate = false,
    String? artworkPath,
    bool clearArtwork = false,
    String? description,
    bool clearDescription = false,
    DateTime? createdAt,
  }) => Album(
    id: id ?? this.id,
    title: title ?? this.title,
    releaseDate:
        clearReleaseDate ? null : (releaseDate ?? this.releaseDate),
    artworkPath: clearArtwork ? null : (artworkPath ?? this.artworkPath),
    description:
        clearDescription ? null : (description ?? this.description),
    createdAt: createdAt ?? this.createdAt,
  );

  static Album fromJson(Map<String, Object?> json) => Album(
    id: json[AlbumsFields.id] as int?,
    title: json[AlbumsFields.title] as String,
    releaseDate: (json[AlbumsFields.releaseDate] as String?) != null
        ? DateTime.parse(json[AlbumsFields.releaseDate] as String)
        : null,
    artworkPath: json[AlbumsFields.artworkPath] as String?,
    description: json[AlbumsFields.description] as String?,
    createdAt: DateTime.parse(json[AlbumsFields.createdAt] as String),
  );

  Map<String, Object?> toJson() => {
    AlbumsFields.id: id,
    AlbumsFields.title: title,
    AlbumsFields.releaseDate: releaseDate?.toIso8601String(),
    AlbumsFields.artworkPath: artworkPath,
    AlbumsFields.description: description,
    AlbumsFields.createdAt: createdAt.toIso8601String(),
  };
}
