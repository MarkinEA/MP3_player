// ==========================================
// МОДЕЛЬ АВТОРА/ГРУППЫ
// ==========================================

final String tableArtists = 'artists';

class ArtistsFields {
  static final List<String> values = [
    id, name, description, imagePath, type, creationDate, createdAt,
  ];

  static final String id = '_id';
  static final String name = 'name';
  static final String description = 'description';
  static final String imagePath = 'imagePath';

  /// 'person' | 'group' | null (не указано).
  static final String type = 'type';

  /// Дата создания группы / рождения исполнителя. Может быть null.
  static final String creationDate = 'creation_date';

  static final String createdAt = 'created_at';
}

class Artist {
  final int? id;
  final String name;
  final String? description;
  final String? imagePath;
  final String? type;
  final DateTime? creationDate;
  final DateTime createdAt;

  const Artist({
    this.id,
    required this.name,
    this.description,
    this.imagePath,
    this.type,
    this.creationDate,
    required this.createdAt,
  });

  Artist copy({
    int? id,
    String? name,
    String? description,
    bool clearDescription = false,
    String? imagePath,
    bool clearImagePath = false,
    String? type,
    bool clearType = false,
    DateTime? creationDate,
    bool clearCreationDate = false,
    DateTime? createdAt,
  }) => Artist(
    id: id ?? this.id,
    name: name ?? this.name,
    description:
        clearDescription ? null : (description ?? this.description),
    imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
    type: clearType ? null : (type ?? this.type),
    creationDate:
        clearCreationDate ? null : (creationDate ?? this.creationDate),
    createdAt: createdAt ?? this.createdAt,
  );

  static Artist fromJson(Map<String, Object?> json) => Artist(
    id: json[ArtistsFields.id] as int?,
    name: json[ArtistsFields.name] as String,
    description: json[ArtistsFields.description] as String?,
    imagePath: json[ArtistsFields.imagePath] as String?,
    type: json[ArtistsFields.type] as String?,
    creationDate: (json[ArtistsFields.creationDate] as String?) != null
        ? DateTime.parse(json[ArtistsFields.creationDate] as String)
        : null,
    createdAt: DateTime.parse(json[ArtistsFields.createdAt] as String),
  );

  Map<String, Object?> toJson() => {
    ArtistsFields.id: id,
    ArtistsFields.name: name,
    ArtistsFields.description: description,
    ArtistsFields.imagePath: imagePath,
    ArtistsFields.type: type,
    ArtistsFields.creationDate: creationDate?.toIso8601String(),
    ArtistsFields.createdAt: createdAt.toIso8601String(),
  };
}

// ==========================================
// M:N СВЯЗЬ: ТРЕК ↔ АВТОР
// ==========================================

final String tableSongArtists = 'song_artists';

class SongArtistsFields {
  static final List<String> values = [id, songId, artistId, role, position];

  static final String id = '_id';
  static final String songId = 'song_id';
  static final String artistId = 'artist_id';

  /// 'primary' | 'featured' | 'producer' | 'remixer' | null.
  /// Пока не используется, оставлено на будущее (фичеринги).
  static final String role = 'role';

  /// Порядок отображения среди авторов трека.
  static final String position = 'position';
}

class SongArtist {
  final int? id;
  final int songId;
  final int artistId;
  final String? role;
  final int position;

  const SongArtist({
    this.id,
    required this.songId,
    required this.artistId,
    this.role,
    this.position = 0,
  });

  SongArtist copy({
    int? id,
    int? songId,
    int? artistId,
    String? role,
    bool clearRole = false,
    int? position,
  }) => SongArtist(
    id: id ?? this.id,
    songId: songId ?? this.songId,
    artistId: artistId ?? this.artistId,
    role: clearRole ? null : (role ?? this.role),
    position: position ?? this.position,
  );

  static SongArtist fromJson(Map<String, Object?> json) => SongArtist(
    id: json[SongArtistsFields.id] as int?,
    songId: json[SongArtistsFields.songId] as int,
    artistId: json[SongArtistsFields.artistId] as int,
    role: json[SongArtistsFields.role] as String?,
    position: (json[SongArtistsFields.position] as int?) ?? 0,
  );

  Map<String, Object?> toJson() => {
    SongArtistsFields.id: id,
    SongArtistsFields.songId: songId,
    SongArtistsFields.artistId: artistId,
    SongArtistsFields.role: role,
    SongArtistsFields.position: position,
  };
}

// ==========================================
// M:N СВЯЗЬ: АЛЬБОМ ↔ АВТОР
// ==========================================

final String tableAlbumArtists = 'album_artists';

class AlbumArtistsFields {
  static final List<String> values = [id, albumId, artistId, role, position];

  static final String id = '_id';
  static final String albumId = 'album_id';
  static final String artistId = 'artist_id';
  static final String role = 'role';
  static final String position = 'position';
}

class AlbumArtist {
  final int? id;
  final int albumId;
  final int artistId;
  final String? role;
  final int position;

  const AlbumArtist({
    this.id,
    required this.albumId,
    required this.artistId,
    this.role,
    this.position = 0,
  });

  AlbumArtist copy({
    int? id,
    int? albumId,
    int? artistId,
    String? role,
    bool clearRole = false,
    int? position,
  }) => AlbumArtist(
    id: id ?? this.id,
    albumId: albumId ?? this.albumId,
    artistId: artistId ?? this.artistId,
    role: clearRole ? null : (role ?? this.role),
    position: position ?? this.position,
  );

  static AlbumArtist fromJson(Map<String, Object?> json) => AlbumArtist(
    id: json[AlbumArtistsFields.id] as int?,
    albumId: json[AlbumArtistsFields.albumId] as int,
    artistId: json[AlbumArtistsFields.artistId] as int,
    role: json[AlbumArtistsFields.role] as String?,
    position: (json[AlbumArtistsFields.position] as int?) ?? 0,
  );

  Map<String, Object?> toJson() => {
    AlbumArtistsFields.id: id,
    AlbumArtistsFields.albumId: albumId,
    AlbumArtistsFields.artistId: artistId,
    AlbumArtistsFields.role: role,
    AlbumArtistsFields.position: position,
  };
}
