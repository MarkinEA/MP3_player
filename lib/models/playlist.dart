// ==========================================
// МОДЕЛЬ ПЛЕЙЛИСТА
// ==========================================

final String tablePlaylists = 'playlists';

class PlaylistsFields {
  static final List<String> values = [
    id, name, author, imagePath, description, createdAt, releaseDate,
  ];

  static final String id = '_id';
  static final String name = 'name';
  static final String author = 'author';
  static final String imagePath = 'imagePath';
  static final String description = 'description';
  static final String createdAt = 'createdAt';

  /// Опциональная дата релиза плейлиста (для компиляций/сборников).
  static final String releaseDate = 'release_date';
}

class Playlist {
  final int? id;
  final String name;
  final String? author;
  final String? imagePath;
  final String? description;
  final DateTime createdAt;

  /// Опциональная дата релиза (для сборников/компиляций).
  final DateTime? releaseDate;

  const Playlist({
    this.id,
    required this.name,
    this.author,
    this.imagePath,
    this.description,
    required this.createdAt,
    this.releaseDate,
  });

  Playlist copy({
    int? id,
    String? name,
    String? author,
    String? imagePath,
    String? description,
    DateTime? createdAt,
    DateTime? releaseDate,
    bool clearReleaseDate = false,
  }) => Playlist(
    id: id ?? this.id,
    name: name ?? this.name,
    author: author ?? this.author,
    imagePath: imagePath ?? this.imagePath,
    description: description ?? this.description,
    createdAt: createdAt ?? this.createdAt,
    releaseDate: clearReleaseDate
        ? null
        : (releaseDate ?? this.releaseDate),
  );

  static Playlist fromJson(Map<String, Object?> json) => Playlist(
    id: json[PlaylistsFields.id] as int?,
    name: json[PlaylistsFields.name] as String,
    author: json[PlaylistsFields.author] as String?,
    imagePath: json[PlaylistsFields.imagePath] as String?,
    description: json[PlaylistsFields.description] as String?,
    createdAt: DateTime.parse(json[PlaylistsFields.createdAt] as String),
    releaseDate: (json[PlaylistsFields.releaseDate] as String?) != null
        ? DateTime.parse(json[PlaylistsFields.releaseDate] as String)
        : null,
  );

  Map<String, Object?> toJson() => {
    PlaylistsFields.id: id,
    PlaylistsFields.name: name,
    PlaylistsFields.author: author,
    PlaylistsFields.imagePath: imagePath,
    PlaylistsFields.description: description,
    PlaylistsFields.createdAt: createdAt.toIso8601String(),
    PlaylistsFields.releaseDate: releaseDate?.toIso8601String(),
  };
}

// ==========================================
// МОДЕЛЬ СВЯЗИ ПЛЕЙЛИСТА И ПЕСНИ
// ==========================================

final String tablePlaylistSongs = 'playlist_songs';

class PlaylistSongsFields {
  static final List<String> values = [
    id, playlistId, songId, customTitle, customAuthor,
    customImagePath, customDescription, addedAt, position,
  ];

  static final String id = '_id';
  static final String playlistId = 'playlistId';
  static final String songId = 'songId';
  static final String customTitle = 'customTitle';
  static final String customAuthor = 'customAuthor';
  static final String customImagePath = 'customImagePath';
  static final String customDescription = 'customDescription';
  static final String addedAt = 'addedAt';
  static final String position = 'position';
}

class PlaylistSong {
  final int? id;
  final int playlistId;
  final int songId;
  final String? customTitle;
  final String? customAuthor;
  final String? customImagePath;
  final String? customDescription;
  final DateTime addedAt;
  final int position;

  const PlaylistSong({
    this.id,
    required this.playlistId,
    required this.songId,
    this.customTitle,
    this.customAuthor,
    this.customImagePath,
    this.customDescription,
    required this.addedAt,
    this.position = 0,
  });

  PlaylistSong copy({
    int? id,
    int? playlistId,
    int? songId,
    String? customTitle,
    String? customAuthor,
    String? customImagePath,
    String? customDescription,
    DateTime? addedAt,
    int? position,
  }) => PlaylistSong(
    id: id ?? this.id,
    playlistId: playlistId ?? this.playlistId,
    songId: songId ?? this.songId,
    customTitle: customTitle ?? this.customTitle,
    customAuthor: customAuthor ?? this.customAuthor,
    customImagePath: customImagePath ?? this.customImagePath,
    customDescription: customDescription ?? this.customDescription,
    addedAt: addedAt ?? this.addedAt,
    position: position ?? this.position,
  );

  static PlaylistSong fromJson(Map<String, Object?> json) => PlaylistSong(
    id: json[PlaylistSongsFields.id] as int?,
    playlistId: json[PlaylistSongsFields.playlistId] as int,
    songId: json[PlaylistSongsFields.songId] as int,
    customTitle: json[PlaylistSongsFields.customTitle] as String?,
    customAuthor: json[PlaylistSongsFields.customAuthor] as String?,
    customImagePath: json[PlaylistSongsFields.customImagePath] as String?,
    customDescription:
        json[PlaylistSongsFields.customDescription] as String?,
    addedAt: DateTime.parse(json[PlaylistSongsFields.addedAt] as String),
    position: (json[PlaylistSongsFields.position] as int?) ?? 0,
  );

  Map<String, Object?> toJson() => {
    PlaylistSongsFields.id: id,
    PlaylistSongsFields.playlistId: playlistId,
    PlaylistSongsFields.songId: songId,
    PlaylistSongsFields.customTitle: customTitle,
    PlaylistSongsFields.customAuthor: customAuthor,
    PlaylistSongsFields.customImagePath: customImagePath,
    PlaylistSongsFields.customDescription: customDescription,
    PlaylistSongsFields.addedAt: addedAt.toIso8601String(),
    PlaylistSongsFields.position: position,
  };
}