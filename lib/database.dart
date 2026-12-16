import 'package:mp3_player/models/song.dart';
import 'package:mp3_player/models/playlist.dart';
import 'package:mp3_player/models/artist.dart';
import 'package:mp3_player/models/album.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class MyDatabase {
  static final MyDatabase instance = MyDatabase._init();

  static Database? _database;

  MyDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('songsDB');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 7,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
      onConfigure: _onConfigure,
    );
  }

  Future _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future _createDB(Database db, int version) async {
    final idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    final stringType = 'TEXT NOT NULL';
    final stringNullableType = 'TEXT';

    // --- songs ---
    // ВНИМАНИЕ: albumId намеренно без FK-constraint — SQLite не позволяет
    // добавить FK через ALTER TABLE, а мы хотим, чтобы свежая установка
    // и апгрейд имели одинаковую схему. Целостность — на уровне кода
    // (deleteAlbum() обнуляет albumId у треков).
    await db.execute('''
CREATE TABLE $tableSongs (
  ${SongsFields.id} $idType,
  ${SongsFields.path} $stringType,
  ${SongsFields.title} $stringType,
  ${SongsFields.author} $stringType,
  ${SongsFields.album} $stringType,
  ${SongsFields.discription} $stringType,
  ${SongsFields.addTime} $stringType,
  ${SongsFields.artworkPath} $stringNullableType,
  ${SongsFields.year} INTEGER,
  ${SongsFields.lyrics} $stringNullableType,
  ${SongsFields.releaseDate} $stringNullableType,
  ${SongsFields.albumId} INTEGER
  )
''');

    // --- playlists ---
    await db.execute('''
CREATE TABLE $tablePlaylists (
  ${PlaylistsFields.id} $idType,
  ${PlaylistsFields.name} $stringType,
  ${PlaylistsFields.author} $stringNullableType,
  ${PlaylistsFields.imagePath} $stringNullableType,
  ${PlaylistsFields.description} $stringNullableType,
  ${PlaylistsFields.createdAt} $stringType,
  ${PlaylistsFields.releaseDate} $stringNullableType
  )
''');

    // --- playlist_songs ---
    await db.execute('''
CREATE TABLE $tablePlaylistSongs (
  ${PlaylistSongsFields.id} $idType,
  ${PlaylistSongsFields.playlistId} INTEGER NOT NULL,
  ${PlaylistSongsFields.songId} INTEGER NOT NULL,
  ${PlaylistSongsFields.customTitle} $stringNullableType,
  ${PlaylistSongsFields.customAuthor} $stringNullableType,
  ${PlaylistSongsFields.customImagePath} $stringNullableType,
  ${PlaylistSongsFields.customDescription} $stringNullableType,
  ${PlaylistSongsFields.addedAt} $stringType,
  ${PlaylistSongsFields.position} INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (${PlaylistSongsFields.playlistId}) REFERENCES $tablePlaylists (${PlaylistsFields.id}) ON DELETE CASCADE,
  FOREIGN KEY (${PlaylistSongsFields.songId}) REFERENCES $tableSongs (${SongsFields.id}) ON DELETE CASCADE
  )
''');

    // --- artists ---
    await db.execute('''
CREATE TABLE $tableArtists (
  ${ArtistsFields.id} $idType,
  ${ArtistsFields.name} $stringType,
  ${ArtistsFields.description} $stringNullableType,
  ${ArtistsFields.imagePath} $stringNullableType,
  ${ArtistsFields.type} $stringNullableType,
  ${ArtistsFields.creationDate} $stringNullableType,
  ${ArtistsFields.createdAt} $stringType
  )
''');

    // --- albums ---
    await db.execute('''
CREATE TABLE $tableAlbums (
  ${AlbumsFields.id} $idType,
  ${AlbumsFields.title} $stringType,
  ${AlbumsFields.releaseDate} $stringNullableType,
  ${AlbumsFields.artworkPath} $stringNullableType,
  ${AlbumsFields.description} $stringNullableType,
  ${AlbumsFields.createdAt} $stringType
  )
''');

    // --- song_artists ---
    await db.execute('''
CREATE TABLE $tableSongArtists (
  ${SongArtistsFields.id} $idType,
  ${SongArtistsFields.songId} INTEGER NOT NULL,
  ${SongArtistsFields.artistId} INTEGER NOT NULL,
  ${SongArtistsFields.role} $stringNullableType,
  ${SongArtistsFields.position} INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (${SongArtistsFields.songId}) REFERENCES $tableSongs (${SongsFields.id}) ON DELETE CASCADE,
  FOREIGN KEY (${SongArtistsFields.artistId}) REFERENCES $tableArtists (${ArtistsFields.id}) ON DELETE CASCADE
  )
''');

    // --- album_artists ---
    await db.execute('''
CREATE TABLE $tableAlbumArtists (
  ${AlbumArtistsFields.id} $idType,
  ${AlbumArtistsFields.albumId} INTEGER NOT NULL,
  ${AlbumArtistsFields.artistId} INTEGER NOT NULL,
  ${AlbumArtistsFields.role} $stringNullableType,
  ${AlbumArtistsFields.position} INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (${AlbumArtistsFields.albumId}) REFERENCES $tableAlbums (${AlbumsFields.id}) ON DELETE CASCADE,
  FOREIGN KEY (${AlbumArtistsFields.artistId}) REFERENCES $tableArtists (${ArtistsFields.id}) ON DELETE CASCADE
  )
''');

    // --- UNIQUE-индексы на junction-таблицы ---
    // Без них ConflictAlgorithm.ignore в addArtistToSong /
    // addArtistToAlbum / _link*ToArtist ничего не игнорирует и
    // позволяет вставлять дубли (один альбом у артиста несколько
    // раз, что приводило к дубликатам на странице исполнителя).
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS ux_album_artists '
      'ON $tableAlbumArtists ('
      '${AlbumArtistsFields.albumId}, ${AlbumArtistsFields.artistId})',
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS ux_song_artists '
      'ON $tableSongArtists ('
      '${SongArtistsFields.songId}, ${SongArtistsFields.artistId})',
    );
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    final idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    final stringType = 'TEXT NOT NULL';
    final stringNullableType = 'TEXT';

    if (oldVersion < 2) {
      await db.execute('''
CREATE TABLE $tablePlaylists (
  ${PlaylistsFields.id} $idType,
  ${PlaylistsFields.name} $stringType,
  ${PlaylistsFields.author} $stringNullableType,
  ${PlaylistsFields.imagePath} $stringNullableType,
  ${PlaylistsFields.description} $stringNullableType,
  ${PlaylistsFields.createdAt} $stringType
  )
''');
      await db.execute('''
CREATE TABLE $tablePlaylistSongs (
  ${PlaylistSongsFields.id} $idType,
  ${PlaylistSongsFields.playlistId} INTEGER NOT NULL,
  ${PlaylistSongsFields.songId} INTEGER NOT NULL,
  ${PlaylistSongsFields.customTitle} $stringNullableType,
  ${PlaylistSongsFields.customAuthor} $stringNullableType,
  ${PlaylistSongsFields.customImagePath} $stringNullableType,
  ${PlaylistSongsFields.customDescription} $stringNullableType,
  ${PlaylistSongsFields.addedAt} $stringType,
  FOREIGN KEY (${PlaylistSongsFields.playlistId}) REFERENCES $tablePlaylists (${PlaylistsFields.id}) ON DELETE CASCADE,
  FOREIGN KEY (${PlaylistSongsFields.songId}) REFERENCES $tableSongs (${SongsFields.id}) ON DELETE CASCADE
  )
''');
    }

    if (oldVersion < 3) {
      await db.execute(
        'ALTER TABLE $tablePlaylistSongs ADD COLUMN '
        '${PlaylistSongsFields.position} INTEGER NOT NULL DEFAULT 0',
      );
    }

    if (oldVersion < 4) {
      await db.execute(
        'ALTER TABLE $tableSongs ADD COLUMN '
        '${SongsFields.artworkPath} TEXT',
      );
    }

    if (oldVersion < 5) {
      await db.execute(
        'ALTER TABLE $tableSongs ADD COLUMN '
        '${SongsFields.year} INTEGER',
      );
    }

    if (oldVersion < 6) {
      // === 1. Новые колонки ===
      await db.execute(
        'ALTER TABLE $tableSongs ADD COLUMN '
        '${SongsFields.lyrics} TEXT',
      );
      await db.execute(
        'ALTER TABLE $tableSongs ADD COLUMN '
        '${SongsFields.releaseDate} TEXT',
      );
      await db.execute(
        'ALTER TABLE $tableSongs ADD COLUMN '
        '${SongsFields.albumId} INTEGER',
      );
      await db.execute(
        'ALTER TABLE $tablePlaylists ADD COLUMN '
        '${PlaylistsFields.releaseDate} TEXT',
      );

      // === 2. Новые таблицы ===
      await db.execute('''
CREATE TABLE $tableArtists (
  ${ArtistsFields.id} $idType,
  ${ArtistsFields.name} $stringType,
  ${ArtistsFields.description} $stringNullableType,
  ${ArtistsFields.imagePath} $stringNullableType,
  ${ArtistsFields.type} $stringNullableType,
  ${ArtistsFields.creationDate} $stringNullableType,
  ${ArtistsFields.createdAt} $stringType
  )
''');
      await db.execute('''
CREATE TABLE $tableAlbums (
  ${AlbumsFields.id} $idType,
  ${AlbumsFields.title} $stringType,
  ${AlbumsFields.releaseDate} $stringNullableType,
  ${AlbumsFields.artworkPath} $stringNullableType,
  ${AlbumsFields.description} $stringNullableType,
  ${AlbumsFields.createdAt} $stringType
  )
''');
      await db.execute('''
CREATE TABLE $tableSongArtists (
  ${SongArtistsFields.id} $idType,
  ${SongArtistsFields.songId} INTEGER NOT NULL,
  ${SongArtistsFields.artistId} INTEGER NOT NULL,
  ${SongArtistsFields.role} $stringNullableType,
  ${SongArtistsFields.position} INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (${SongArtistsFields.songId}) REFERENCES $tableSongs (${SongsFields.id}) ON DELETE CASCADE,
  FOREIGN KEY (${SongArtistsFields.artistId}) REFERENCES $tableArtists (${ArtistsFields.id}) ON DELETE CASCADE
  )
''');
      await db.execute('''
CREATE TABLE $tableAlbumArtists (
  ${AlbumArtistsFields.id} $idType,
  ${AlbumArtistsFields.albumId} INTEGER NOT NULL,
  ${AlbumArtistsFields.artistId} INTEGER NOT NULL,
  ${AlbumArtistsFields.role} $stringNullableType,
  ${AlbumArtistsFields.position} INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (${AlbumArtistsFields.albumId}) REFERENCES $tableAlbums (${AlbumsFields.id}) ON DELETE CASCADE,
  FOREIGN KEY (${AlbumArtistsFields.artistId}) REFERENCES $tableArtists (${ArtistsFields.id}) ON DELETE CASCADE
  )
''');

      // === 3. Год → дата релиза ===
      await db.execute('''
UPDATE $tableSongs
SET ${SongsFields.releaseDate} =
  printf('%04d-01-01T00:00:00.000', ${SongsFields.year})
WHERE ${SongsFields.year} IS NOT NULL
  AND ${SongsFields.year} > 0
''');

      // === 4. Уникальные авторы → artists ===
      // DISTINCT author может дать дубликаты при разном регистре
      // («RHCP» vs «rhcp»). Это известное ограничение миграции;
      // при необходимости чистятся через UI или dedupeArtists().
      await db.execute('''
INSERT INTO $tableArtists
  (${ArtistsFields.name}, ${ArtistsFields.createdAt})
SELECT DISTINCT ${SongsFields.author},
       strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
FROM $tableSongs
WHERE ${SongsFields.author} IS NOT NULL
  AND TRIM(${SongsFields.author}) != ''
''');

      // === 5. Привязка треков к авторам ===
      await db.execute('''
INSERT INTO $tableSongArtists
  (${SongArtistsFields.songId}, ${SongArtistsFields.artistId},
   ${SongArtistsFields.position})
SELECT s.${SongsFields.id}, a.${ArtistsFields.id}, 0
FROM $tableSongs s
INNER JOIN $tableArtists a
  ON a.${ArtistsFields.name} = s.${SongsFields.author}
WHERE s.${SongsFields.author} IS NOT NULL
''');

      // === 6. Уникальные альбомы → albums ===
      await db.execute('''
INSERT INTO $tableAlbums
  (${AlbumsFields.title}, ${AlbumsFields.artworkPath},
   ${AlbumsFields.createdAt})
SELECT ${SongsFields.album},
       MIN(${SongsFields.artworkPath}),
       strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
FROM $tableSongs
WHERE ${SongsFields.album} IS NOT NULL
  AND TRIM(${SongsFields.album}) != ''
GROUP BY ${SongsFields.album}
''');

      // === 7. Привязка треков к альбомам ===
      await db.execute('''
UPDATE $tableSongs
SET ${SongsFields.albumId} = (
  SELECT al.${AlbumsFields.id}
  FROM $tableAlbums al
  WHERE al.${AlbumsFields.title} = $tableSongs.${SongsFields.album}
  LIMIT 1
)
WHERE ${SongsFields.album} IS NOT NULL
  AND TRIM(${SongsFields.album}) != ''
''');

      // === 8. Альбомы наследуют авторов от своих треков ===
      await db.execute('''
INSERT INTO $tableAlbumArtists
  (${AlbumArtistsFields.albumId}, ${AlbumArtistsFields.artistId},
   ${AlbumArtistsFields.position})
SELECT DISTINCT s.${SongsFields.albumId}, sa.${SongArtistsFields.artistId}, 0
FROM $tableSongs s
INNER JOIN $tableSongArtists sa
  ON sa.${SongArtistsFields.songId} = s.${SongsFields.id}
WHERE s.${SongsFields.albumId} IS NOT NULL
''');
    }

    if (oldVersion < 7) {
      // === Чистим дубли в junction-таблицах ===
      // Причина: в v6 на album_artists/song_artists не было
      // UNIQUE-индекса, и ConflictAlgorithm.ignore в
      // _linkAlbumToArtist / addArtistToAlbum / addArtistToSong
      // ничего не игнорировал → каждый вызов create() с тем же
      // (album, author) добавлял ещё одну строку. На странице
      // исполнителя один и тот же альбом показывался несколько раз.
      //
      // Оставляем строку с минимальным _id для каждой пары
      // (album_id, artist_id) / (song_id, artist_id).

      await db.execute('''
DELETE FROM $tableAlbumArtists
WHERE ${AlbumArtistsFields.id} NOT IN (
  SELECT MIN(${AlbumArtistsFields.id})
  FROM $tableAlbumArtists
  GROUP BY ${AlbumArtistsFields.albumId},
           ${AlbumArtistsFields.artistId}
)
''');

      await db.execute('''
DELETE FROM $tableSongArtists
WHERE ${SongArtistsFields.id} NOT IN (
  SELECT MIN(${SongArtistsFields.id})
  FROM $tableSongArtists
  GROUP BY ${SongArtistsFields.songId},
           ${SongArtistsFields.artistId}
)
''');

      // === Ставим UNIQUE-индексы ===
      // Теперь INSERT OR IGNORE (ConflictAlgorithm.ignore) в
      // addArtistToSong / addArtistToAlbum / _link*ToArtist
      // действительно отсекает дубликаты.
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS ux_album_artists '
        'ON $tableAlbumArtists ('
        '${AlbumArtistsFields.albumId}, ${AlbumArtistsFields.artistId})',
      );
      await db.execute(
        'CREATE UNIQUE INDEX IF NOT EXISTS ux_song_artists '
        'ON $tableSongArtists ('
        '${SongArtistsFields.songId}, ${SongArtistsFields.artistId})',
      );
    }
  }

  // ==========================================
  // CRUD ДЛЯ ПЕСЕН
  // ==========================================

  Future<Song> create(Song song) async {
    final db = await instance.database;
    final id = await db.insert(tableSongs, song.toJson());
    final created = song.copy(id: id);

    // Автоматически связываем трек с артистом и альбомом по текстовым
    // полям (author/album), если они заданы. Это делает поведение
    // новых треков консистентным с мигрированными.
    if (song.author != null && song.author!.trim().isNotEmpty) {
      final artist = await _ensureArtistExists(song.author!.trim());
      if (artist.id != null) {
        await _linkSongToArtist(id, artist.id!);
      }
    }

    if (song.album != null && song.album!.trim().isNotEmpty) {
      final album = await _ensureAlbumExists(song.album!.trim());
      if (album.id != null) {
        await db.update(
          tableSongs,
          {SongsFields.albumId: album.id},
          where: '${SongsFields.id} = ?',
          whereArgs: [id],
        );
        if (song.author != null && song.author!.trim().isNotEmpty) {
          final artist = await _ensureArtistExists(song.author!.trim());
          if (artist.id != null) {
            await _linkAlbumToArtist(album.id!, artist.id!);
          }
        }
        return created.copy(albumId: album.id);
      }
    }

    return created;
  }

  Future<Song> readSong(int id) async {
    final db = await instance.database;
    final maps = await db.query(
      tableSongs,
      columns: SongsFields.values,
      where: '${SongsFields.id} = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) return Song.fromJson(maps.first);
    throw Exception('Id $id not found');
  }

  Future<List<Song>> readAllSongs() async {
    final db = await instance.database;
    final orderBy = '${SongsFields.addTime} ASC';
    final result = await db.query(tableSongs, orderBy: orderBy);
    return result.map((json) => Song.fromJson(json)).toList();
  }

  Future<int> update(Song song) async {
    final db = await instance.database;

    // Без id обновлять нечего.
    if (song.id == null) return 0;

    // Читаем старую строку, чтобы понять, какие текстовые поля
    // изменились и надо ли пересобрать связи.
    final oldMaps = await db.query(
      tableSongs,
      columns: SongsFields.values,
      where: '${SongsFields.id} = ?',
      whereArgs: [song.id],
    );
    if (oldMaps.isEmpty) return 0;
    final old = Song.fromJson(oldMaps.first);

    final oldAuthor = (old.author ?? '').trim();
    final newAuthor = (song.author ?? '').trim();
    final authorChanged = oldAuthor != newAuthor;

    final oldAlbumTitle = (old.album ?? '').trim();
    final newAlbumTitle = (song.album ?? '').trim();
    final albumChanged = oldAlbumTitle != newAlbumTitle;

    // === Пересчитываем albumId ===
    // Если альбом изменился или ещё не привязан — ищем/создаём
    // сущность Album по названию. Плейсхолдер «Неизвестный альбом»
    // и пустую строку не линкуем (иначе получим один мега-альбом
    // на все треки без тега).
    int? resolvedAlbumId = song.albumId;
    if (albumChanged || resolvedAlbumId == null) {
      if (newAlbumTitle.isNotEmpty &&
          newAlbumTitle != 'Неизвестный альбом') {
        final album = await _ensureAlbumExists(newAlbumTitle);
        resolvedAlbumId = album.id;
      } else {
        resolvedAlbumId = null;
      }
    }

    // Пишем песню с корректным albumId. copy() с clearAlbumId
    // нужен, потому что у copy обычное `albumId ?? this.albumId`,
    // а нам надо уметь сбрасывать в null.
    final toSave = song.copy(
      albumId: resolvedAlbumId,
      clearAlbumId: resolvedAlbumId == null,
    );

    final result = await db.update(
      tableSongs,
      toSave.toJson(),
      where: '${SongsFields.id} = ?',
      whereArgs: [song.id],
    );

    // === Re-link song ↔ artist ===
    // Удаляем только связь со СТАРЫМ автором — остальные связи
    // (если трек был привязан к нескольким исполнителям через
    // AlbumEditPage/руками) сохраняются.
    if (authorChanged) {
      if (oldAuthor.isNotEmpty) {
        final oldArtistRow = await db.query(
          tableArtists,
          where: '${ArtistsFields.name} = ? COLLATE NOCASE',
          whereArgs: [oldAuthor],
          limit: 1,
        );
        if (oldArtistRow.isNotEmpty) {
          final oldArtistId =
              oldArtistRow.first[ArtistsFields.id] as int;
          await db.delete(
            tableSongArtists,
            where:
                '${SongArtistsFields.songId} = ? AND ${SongArtistsFields.artistId} = ?',
            whereArgs: [song.id, oldArtistId],
          );
        }
      }

      if (newAuthor.isNotEmpty &&
          newAuthor != 'Неизвестный исполнитель') {
        final artist = await _ensureArtistExists(newAuthor);
        if (artist.id != null) {
          // После миграции v7 на паре (song_id, artist_id) стоит
          // UNIQUE-индекс, поэтому INSERT OR IGNORE сам отсечёт
          // дубликат. Явная проверка оставлена как перестраховка
          // на случай БД до апгрейда.
          final existing = await db.query(
            tableSongArtists,
            where:
                '${SongArtistsFields.songId} = ? AND ${SongArtistsFields.artistId} = ?',
            whereArgs: [song.id, artist.id],
            limit: 1,
          );
          if (existing.isEmpty) {
            await _linkSongToArtist(song.id!, artist.id!);
          }
        }
      }
    }

    // === Линкуем альбом ↔ автор ===
    // Даже если только album изменился (а автор был уже задан
    // раньше), новый альбом должен получить привязку к артисту,
    // иначе на странице альбома артист не отобразится.
    if (resolvedAlbumId != null &&
        newAuthor.isNotEmpty &&
        newAuthor != 'Неизвестный исполнитель') {
      final artist = await _ensureArtistExists(newAuthor);
      if (artist.id != null) {
        // См. комментарий выше — UNIQUE-индекс отсекает дубликат,
        // но проверка не мешает.
        final existing = await db.query(
          tableAlbumArtists,
          where:
              '${AlbumArtistsFields.albumId} = ? AND ${AlbumArtistsFields.artistId} = ?',
          whereArgs: [resolvedAlbumId, artist.id],
          limit: 1,
        );
        if (existing.isEmpty) {
          await _linkAlbumToArtist(resolvedAlbumId, artist.id!);
        }
      }
    }

    return result;
  }

  Future<int> updateArtwork(int songId, String? artworkPath) async {
    final db = await instance.database;
    return db.update(
      tableSongs,
      {SongsFields.artworkPath: artworkPath},
      where: '${SongsFields.id} = ?',
      whereArgs: [songId],
    );
  }

  Future<int> delete(int id) async {
    final db = await instance.database;
    return await db.delete(
      tableSongs,
      where: '${SongsFields.id} = ?',
      whereArgs: [id],
    );
  }

  // ==========================================
  // CRUD ДЛЯ ПЛЕЙЛИСТОВ
  // ==========================================

  Future<Playlist> createPlaylist(Playlist playlist) async {
    final db = await instance.database;
    final id = await db.insert(tablePlaylists, playlist.toJson());
    return playlist.copy(id: id);
  }

  Future<List<Playlist>> readAllPlaylists() async {
    final db = await instance.database;
    final orderBy = '${PlaylistsFields.createdAt} DESC';
    final result = await db.query(tablePlaylists, orderBy: orderBy);
    return result.map((json) => Playlist.fromJson(json)).toList();
  }

  Future<int> updatePlaylist(Playlist playlist) async {
    final db = await instance.database;
    return db.update(
      tablePlaylists,
      playlist.toJson(),
      where: '${PlaylistsFields.id} = ?',
      whereArgs: [playlist.id],
    );
  }

  Future<int> deletePlaylist(int id) async {
    final db = await instance.database;
    return await db.delete(
      tablePlaylists,
      where: '${PlaylistsFields.id} = ?',
      whereArgs: [id],
    );
  }

  // ==========================================
  // CRUD ДЛЯ СВЯЗИ ПЛЕЙЛИСТ-ПЕСНЯ
  // ==========================================

  Future<PlaylistSong> addSongToPlaylist(PlaylistSong item) async {
    final db = await instance.database;
    int position = item.position;
    if (position == 0) {
      final result = await db.rawQuery(
        'SELECT MAX(${PlaylistSongsFields.position}) AS maxPos '
        'FROM $tablePlaylistSongs '
        'WHERE ${PlaylistSongsFields.playlistId} = ?',
        [item.playlistId],
      );
      final maxPos = result.first['maxPos'] as int?;
      if (maxPos != null) position = maxPos + 1;
    }
    final toInsert = item.copy(position: position);
    final id = await db.insert(tablePlaylistSongs, toInsert.toJson());
    return toInsert.copy(id: id);
  }

  Future<int> removeSongFromPlaylist(int playlistSongId) async {
    final db = await instance.database;
    return await db.delete(
      tablePlaylistSongs,
      where: '${PlaylistSongsFields.id} = ?',
      whereArgs: [playlistSongId],
    );
  }

  Future<int> removeSongFromPlaylistBySong(
    int playlistId,
    int songId,
  ) async {
    final db = await instance.database;
    return await db.delete(
      tablePlaylistSongs,
      where:
          '${PlaylistSongsFields.playlistId} = ? AND ${PlaylistSongsFields.songId} = ?',
      whereArgs: [playlistId, songId],
    );
  }

  Future<void> setPlaylistSongs(int playlistId, List<Song> songs) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.delete(
        tablePlaylistSongs,
        where: '${PlaylistSongsFields.playlistId} = ?',
        whereArgs: [playlistId],
      );
      final now = DateTime.now().toIso8601String();
      for (int i = 0; i < songs.length; i++) {
        final song = songs[i];
        if (song.id == null) continue;
        await txn.insert(tablePlaylistSongs, {
          PlaylistSongsFields.playlistId: playlistId,
          PlaylistSongsFields.songId: song.id!,
          PlaylistSongsFields.addedAt: now,
          PlaylistSongsFields.position: i,
        });
      }
    });
  }

  Future<List<Song>> getSongsForPlaylist(int playlistId) async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT s.* FROM $tableSongs s
      INNER JOIN $tablePlaylistSongs ps
        ON s.${SongsFields.id} = ps.${PlaylistSongsFields.songId}
      WHERE ps.${PlaylistSongsFields.playlistId} = ?
      ORDER BY ps.${PlaylistSongsFields.position} ASC,
               ps.${PlaylistSongsFields.addedAt} ASC
    ''', [playlistId]);
    return result.map((json) => Song.fromJson(json)).toList();
  }

  Future<List<Song>> getFirstSongsForPlaylist(
    int playlistId,
    int limit,
  ) async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT s.* FROM $tableSongs s
      INNER JOIN $tablePlaylistSongs ps
        ON s.${SongsFields.id} = ps.${PlaylistSongsFields.songId}
      WHERE ps.${PlaylistSongsFields.playlistId} = ?
      ORDER BY ps.${PlaylistSongsFields.position} ASC,
               ps.${PlaylistSongsFields.addedAt} ASC
      LIMIT ?
    ''', [playlistId, limit]);
    return result.map((json) => Song.fromJson(json)).toList();
  }

  Future<List<String>> getDistinctArtworkPaths(
    int playlistId,
    int limit,
  ) async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT s.${SongsFields.artworkPath} AS ap,
             MIN(ps.${PlaylistSongsFields.position}) AS minPos
      FROM $tableSongs s
      INNER JOIN $tablePlaylistSongs ps
        ON s.${SongsFields.id} = ps.${PlaylistSongsFields.songId}
      WHERE ps.${PlaylistSongsFields.playlistId} = ?
        AND s.${SongsFields.artworkPath} IS NOT NULL
        AND s.${SongsFields.artworkPath} != ''
      GROUP BY s.${SongsFields.album}, s.${SongsFields.author}
      ORDER BY minPos ASC
      LIMIT ?
    ''', [playlistId, limit]);

    return result
        .map((row) => row['ap'] as String)
        .toList(growable: false);
  }

  // ==========================================
  // CRUD ДЛЯ АВТОРОВ / ГРУПП
  // ==========================================

  Future<Artist> createArtist(Artist artist) async {
    final db = await instance.database;
    final id = await db.insert(tableArtists, artist.toJson());
    return artist.copy(id: id);
  }

  Future<Artist> readArtist(int id) async {
    final db = await instance.database;
    final maps = await db.query(
      tableArtists,
      columns: ArtistsFields.values,
      where: '${ArtistsFields.id} = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) return Artist.fromJson(maps.first);
    throw Exception('Artist id $id not found');
  }

  Future<List<Artist>> readAllArtists() async {
    final db = await instance.database;
    final result = await db.query(
      tableArtists,
      orderBy: '${ArtistsFields.name} COLLATE NOCASE ASC',
    );
    return result.map((json) => Artist.fromJson(json)).toList();
  }

  /// Поиск артиста по имени (case-insensitive).
  ///
  /// Нужен как fallback, когда известен только `song.author`, но
  /// junction-таблица `song_artists` почему-то пуста (старые треки
  /// после миграции, треки из file picker, ручные правки).
  Future<List<Artist>> findArtistsByName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return const [];
    final db = await instance.database;
    final result = await db.query(
      tableArtists,
      where: '${ArtistsFields.name} = ? COLLATE NOCASE',
      whereArgs: [trimmed],
    );
    return result.map((json) => Artist.fromJson(json)).toList();
  }

  Future<int> updateArtist(Artist artist) async {
    final db = await instance.database;
    return db.update(
      tableArtists,
      artist.toJson(),
      where: '${ArtistsFields.id} = ?',
      whereArgs: [artist.id],
    );
  }

  Future<int> deleteArtist(int id) async {
    final db = await instance.database;
    // song_artists / album_artists удалятся каскадно (FK ON DELETE CASCADE).
    return await db.delete(
      tableArtists,
      where: '${ArtistsFields.id} = ?',
      whereArgs: [id],
    );
  }

  // ==========================================
  // CRUD ДЛЯ АЛЬБОМОВ
  // ==========================================

  Future<Album> createAlbum(Album album) async {
    final db = await instance.database;
    final id = await db.insert(tableAlbums, album.toJson());
    return album.copy(id: id);
  }

  Future<Album> readAlbum(int id) async {
    final db = await instance.database;
    final maps = await db.query(
      tableAlbums,
      columns: AlbumsFields.values,
      where: '${AlbumsFields.id} = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) return Album.fromJson(maps.first);
    throw Exception('Album id $id not found');
  }

  Future<List<Album>> readAllAlbums() async {
    final db = await instance.database;
    final result = await db.query(
      tableAlbums,
      orderBy: '${AlbumsFields.title} COLLATE NOCASE ASC',
    );
    return result.map((json) => Album.fromJson(json)).toList();
  }

  Future<int> updateAlbum(Album album) async {
    final db = await instance.database;
    return db.update(
      tableAlbums,
      album.toJson(),
      where: '${AlbumsFields.id} = ?',
      whereArgs: [album.id],
    );
  }

  Future<int> deleteAlbum(int id) async {
    final db = await instance.database;
    // Отвязываем треки (не удаляем их), затем удаляем альбом.
    // album_artists удалится каскадно.
    await db.update(
      tableSongs,
      {SongsFields.albumId: null},
      where: '${SongsFields.albumId} = ?',
      whereArgs: [id],
    );
    return await db.delete(
      tableAlbums,
      where: '${AlbumsFields.id} = ?',
      whereArgs: [id],
    );
  }

  // ==========================================
  // СВЯЗИ song ↔ artist
  // ==========================================

  Future<void> addArtistToSong(int songId, int artistId, {
    String? role,
    int position = 0,
  }) async {
    final db = await instance.database;
    await db.insert(
      tableSongArtists,
      {
        SongArtistsFields.songId: songId,
        SongArtistsFields.artistId: artistId,
        SongArtistsFields.role: role,
        SongArtistsFields.position: position,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> removeArtistFromSong(int songId, int artistId) async {
    final db = await instance.database;
    await db.delete(
      tableSongArtists,
      where:
          '${SongArtistsFields.songId} = ? AND ${SongArtistsFields.artistId} = ?',
      whereArgs: [songId, artistId],
    );
  }

  Future<List<Artist>> getArtistsForSong(int songId) async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT a.* FROM $tableArtists a
      INNER JOIN $tableSongArtists sa
        ON sa.${SongArtistsFields.artistId} = a.${ArtistsFields.id}
      WHERE sa.${SongArtistsFields.songId} = ?
      ORDER BY sa.${SongArtistsFields.position} ASC
    ''', [songId]);
    return result.map((json) => Artist.fromJson(json)).toList();
  }

  // ==========================================
  // СВЯЗИ album ↔ artist
  // ==========================================

  Future<void> addArtistToAlbum(int albumId, int artistId, {
    String? role,
    int position = 0,
  }) async {
    final db = await instance.database;
    await db.insert(
      tableAlbumArtists,
      {
        AlbumArtistsFields.albumId: albumId,
        AlbumArtistsFields.artistId: artistId,
        AlbumArtistsFields.role: role,
        AlbumArtistsFields.position: position,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> removeArtistFromAlbum(int albumId, int artistId) async {
    final db = await instance.database;
    await db.delete(
      tableAlbumArtists,
      where:
          '${AlbumArtistsFields.albumId} = ? AND ${AlbumArtistsFields.artistId} = ?',
      whereArgs: [albumId, artistId],
    );
  }

  Future<List<Artist>> getArtistsForAlbum(int albumId) async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT a.* FROM $tableArtists a
      INNER JOIN $tableAlbumArtists aa
        ON aa.${AlbumArtistsFields.artistId} = a.${ArtistsFields.id}
      WHERE aa.${AlbumArtistsFields.albumId} = ?
      ORDER BY aa.${AlbumArtistsFields.position} ASC
    ''', [albumId]);
    return result.map((json) => Artist.fromJson(json)).toList();
  }

  // ==========================================
  // ЗАПРОСЫ ДЛЯ СТРАНИЦЫ АВТОРА
  // ==========================================

  /// Все треки указанного автора/группы.
  Future<List<Song>> getSongsForArtist(int artistId) async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT s.* FROM $tableSongs s
      INNER JOIN $tableSongArtists sa
        ON sa.${SongArtistsFields.songId} = s.${SongsFields.id}
      WHERE sa.${SongArtistsFields.artistId} = ?
      ORDER BY s.${SongsFields.addTime} DESC
    ''', [artistId]);
    return result.map((json) => Song.fromJson(json)).toList();
  }

  /// Все альбомы указанного автора/группы.
  Future<List<Album>> getAlbumsForArtist(int artistId) async {
    final db = await instance.database;
    final result = await db.rawQuery('''
      SELECT a.* FROM $tableAlbums a
      INNER JOIN $tableAlbumArtists aa
        ON aa.${AlbumArtistsFields.albumId} = a.${AlbumsFields.id}
      WHERE aa.${AlbumArtistsFields.artistId} = ?
      ORDER BY a.${AlbumsFields.releaseDate} DESC,
               a.${AlbumsFields.title} COLLATE NOCASE ASC
    ''', [artistId]);
    return result.map((json) => Album.fromJson(json)).toList();
  }

  /// Все треки альбома (по albumId, не по текстовому полю).
  Future<List<Song>> getSongsForAlbum(int albumId) async {
    final db = await instance.database;
    final result = await db.query(
      tableSongs,
      where: '${SongsFields.albumId} = ?',
      whereArgs: [albumId],
      orderBy: '${SongsFields.title} COLLATE NOCASE ASC',
    );
    return result.map((json) => Song.fromJson(json)).toList();
  }

  /// Быстрый «счётчик» треков и альбомов у автора — для превью на карточке.
  Future<({int songs, int albums})> getArtistStats(int artistId) async {
    final db = await instance.database;
    final songsRes = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM $tableSongArtists '
      'WHERE ${SongArtistsFields.artistId} = ?',
      [artistId],
    );
    final albumsRes = await db.rawQuery(
      'SELECT COUNT(*) AS c FROM $tableAlbumArtists '
      'WHERE ${AlbumArtistsFields.artistId} = ?',
      [artistId],
    );
    return (
      songs: (songsRes.first['c'] as int?) ?? 0,
      albums: (albumsRes.first['c'] as int?) ?? 0,
    );
  }

  // ==========================================
  // ВНУТРЕННИЕ ХЕЛПЕРЫ (dedup, авто-линковка)
  // ==========================================

  Future<Artist> _ensureArtistExists(String name) async {
    final db = await instance.database;
    final existing = await db.query(
      tableArtists,
      where: '${ArtistsFields.name} = ? COLLATE NOCASE',
      whereArgs: [name],
      limit: 1,
    );
    if (existing.isNotEmpty) return Artist.fromJson(existing.first);
    return createArtist(Artist(
      name: name,
      createdAt: DateTime.now(),
    ));
  }

  Future<Album> _ensureAlbumExists(String title) async {
    final db = await instance.database;
    final existing = await db.query(
      tableAlbums,
      where: '${AlbumsFields.title} = ? COLLATE NOCASE',
      whereArgs: [title],
      limit: 1,
    );
    if (existing.isNotEmpty) return Album.fromJson(existing.first);
    return createAlbum(Album(
      title: title,
      createdAt: DateTime.now(),
    ));
  }

  Future<void> _linkSongToArtist(int songId, int artistId) async {
    final db = await instance.database;
    await db.insert(
      tableSongArtists,
      {
        SongArtistsFields.songId: songId,
        SongArtistsFields.artistId: artistId,
        SongArtistsFields.position: 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> _linkAlbumToArtist(int albumId, int artistId) async {
    final db = await instance.database;
    await db.insert(
      tableAlbumArtists,
      {
        AlbumArtistsFields.albumId: albumId,
        AlbumArtistsFields.artistId: artistId,
        AlbumArtistsFields.position: 0,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }
}