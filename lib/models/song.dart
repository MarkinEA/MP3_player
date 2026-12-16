final String tableSongs = 'songs';

class SongsFields {
  static final List<String> values = [
    id, path, title, author, album, discription, addTime, artworkPath, year,
    lyrics, releaseDate, albumId, trackNumber,
  ];

  static final String id = '_id';
  static final String path = 'path';
  static final String title = 'title';
  static final String author = 'author';
  static final String album = 'album';
  static final String discription = 'discription';
  static final String addTime = 'addTime';
  static final String artworkPath = 'artworkPath';

  /// @Deprecated: используйте [releaseDate].
  static final String year = 'year';

  static final String lyrics = 'lyrics';
  static final String releaseDate = 'release_date';
  static final String albumId = 'album_id';

  /// Позиция трека внутри альбома (1..N). null — не пронумерован;
  /// такие треки в списке альбома уходят в конец и сортируются по title.
  static final String trackNumber = 'track_number';
}

class Song {
  final int? id;
  final String path;
  final String title;
  final String? author;
  final String? album;
  final String? discription;
  final DateTime addTime;
  final String? artworkPath;

  /// @Deprecated: используйте [releaseDate].
  final int? year;

  final String? lyrics;
  final DateTime? releaseDate;

  /// FK на albums._id. null — альбом не привязан к сущности.
  final int? albumId;

  /// Позиция трека внутри альбома. null — не пронумерован.
  final int? trackNumber;

  const Song({
    this.id,
    required this.path,
    required this.title,
    this.author,
    this.album,
    this.discription,
    required this.addTime,
    this.artworkPath,
    this.year,
    this.lyrics,
    this.releaseDate,
    this.albumId,
    this.trackNumber,
  });

  Song copy({
    int? id,
    String? path,
    String? title,
    String? author,
    String? album,
    String? discription,
    DateTime? addTime,
    String? artworkPath,
    bool clearArtwork = false,
    int? year,
    bool clearYear = false,
    String? lyrics,
    bool clearLyrics = false,
    DateTime? releaseDate,
    bool clearReleaseDate = false,
    int? albumId,
    bool clearAlbumId = false,
    int? trackNumber,
    bool clearTrackNumber = false,
  }) => Song(
    id: id ?? this.id,
    path: path ?? this.path,
    title: title ?? this.title,
    author: author ?? this.author,
    album: album ?? this.album,
    discription: discription ?? this.discription,
    addTime: addTime ?? this.addTime,
    artworkPath: clearArtwork ? null : (artworkPath ?? this.artworkPath),
    year: clearYear ? null : (year ?? this.year),
    lyrics: clearLyrics ? null : (lyrics ?? this.lyrics),
    releaseDate:
        clearReleaseDate ? null : (releaseDate ?? this.releaseDate),
    albumId: clearAlbumId ? null : (albumId ?? this.albumId),
    trackNumber:
        clearTrackNumber ? null : (trackNumber ?? this.trackNumber),
  );

  static Song fromJson(Map<String, Object?> json) => Song(
    id: json[SongsFields.id] as int?,
    path: json[SongsFields.path] as String,
    title: json[SongsFields.title] as String,
    author: json[SongsFields.author] as String?,
    album: json[SongsFields.album] as String?,
    discription: json[SongsFields.discription] as String?,
    addTime: DateTime.parse(json[SongsFields.addTime] as String),
    artworkPath: json[SongsFields.artworkPath] as String?,
    year: json[SongsFields.year] as int?,
    lyrics: json[SongsFields.lyrics] as String?,
    releaseDate: (json[SongsFields.releaseDate] as String?) != null
        ? DateTime.parse(json[SongsFields.releaseDate] as String)
        : null,
    albumId: json[SongsFields.albumId] as int?,
    trackNumber: json[SongsFields.trackNumber] as int?,
  );

  Map<String, Object?> toJson() => {
    SongsFields.id: id,
    SongsFields.path: path,
    SongsFields.title: title,
    SongsFields.author: author,
    SongsFields.album: album,
    SongsFields.discription: discription,
    SongsFields.addTime: addTime.toIso8601String(),
    SongsFields.artworkPath: artworkPath,
    SongsFields.year: year,
    SongsFields.lyrics: lyrics,
    SongsFields.releaseDate: releaseDate?.toIso8601String(),
    SongsFields.albumId: albumId,
    SongsFields.trackNumber: trackNumber,
  };
}