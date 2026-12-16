import 'package:flutter/material.dart';
import 'package:mp3_player/models/album.dart';
import 'package:mp3_player/models/artist.dart';
import 'package:mp3_player/models/song.dart';
import 'database.dart';
import 'player.dart';
import 'album_edit_page.dart';
import 'song_edit_page.dart';
import 'artist_page.dart';
import 'artist_navigation.dart';
import 'mini_player_host.dart';
import 'widgets/song_artwork.dart';
import 'widgets/song_tile.dart';

/// Карточка альбома: шапка + список треков + «Слушать» / «Перемешать».
///
/// Порядок треков хранится в `songs.track_number` (см. getSongsForAlbum).
/// Долгое нажатие на трек запускает перетаскивание; после отпускания
/// порядок сохраняется в БД через `reorderAlbumSongs(albumId, orderedIds)`.
class AlbumDetailPage extends StatefulWidget {
  final Album album;
  final PlayerService playerService;

  const AlbumDetailPage({
    super.key,
    required this.album,
    required this.playerService,
  });

  @override
  State<AlbumDetailPage> createState() => _AlbumDetailPageState();
}

class _AlbumDetailPageState extends State<AlbumDetailPage> {
  late Album _album;
  List<Song> _songs = [];
  List<Artist> _artists = [];
  String? _coverPath;
  bool _isLoading = true;

  static const double _miniPlayerReservedSpace = 80.0;

  @override
  void initState() {
    super.initState();
    _album = widget.album;
    _loadData();
  }

  Future<void> _loadData() async {
    final id = _album.id;
    if (id == null) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      return;
    }
    if (!mounted) return;
    setState(() => _isLoading = true);

    Album album = _album;
    try {
      album = await MyDatabase.instance.readAlbum(id);
    } catch (_) {
      // Альбом мог быть удалён — оставляем как было.
    }

    final songs = await MyDatabase.instance.getSongsForAlbum(id);
    final artists = await MyDatabase.instance.getArtistsForAlbum(id);

    String? cover;
    if (album.artworkPath != null && album.artworkPath!.isNotEmpty) {
      cover = album.artworkPath;
    } else {
      for (final s in songs) {
        if (s.artworkPath != null && s.artworkPath!.isNotEmpty) {
          cover = s.artworkPath;
          break;
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _album = album;
      _songs = songs;
      _artists = artists;
      _coverPath = cover;
      _isLoading = false;
    });
  }

  Future<void> _openEdit() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AlbumEditPage(album: _album),
      ),
    );
    if (changed == true) await _loadData();
  }

  void _playAll(int startIndex) {
    if (_songs.isEmpty) return;
    widget.playerService.playFromIndex(
      _songs,
      startIndex,
      sourceLabel: 'АЛЬБОМ «${_album.title}»',
    );
  }

  Future<void> _shufflePlay() async {
    if (_songs.isEmpty) return;
    await widget.playerService.shufflePlay(
      _songs,
      sourceLabel: 'АЛЬБОМ «${_album.title}»',
    );
  }

  Future<void> _openSongEdit(Song song) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SongEditPage(song: song),
      ),
    );
    if (changed == true) await _loadData();
  }

  /// Обработка перетаскивания.
  ///
  /// `newIndex` из ReorderableListView/List — в координатах ДО удаления,
  /// поэтому при движении вниз вычитаем 1. После локальной перестановки
  /// перенумеровываем треки 1..N в БД (одной транзакцией).
  Future<void> _onReorder(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    if (oldIndex == newIndex) return;

    setState(() {
      final moved = _songs.removeAt(oldIndex);
      _songs.insert(newIndex, moved);
    });

    final albumId = _album.id;
    if (albumId == null) return;

    final orderedIds = _songs
        .map((s) => s.id)
        .whereType<int>()
        .toList(growable: false);

    // Если у какого-то трека нет id (не должно случаться, но на всякий
    // случай) — откатываемся на серверный порядок и не пишем битые id.
    if (orderedIds.length != _songs.length) {
      await _loadData();
      return;
    }

    try {
      await MyDatabase.instance.reorderAlbumSongs(albumId, orderedIds);
    } catch (e) {
      // Откатываемся к состоянию из БД, чтобы UI не разошёлся с данными.
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Не удалось сохранить порядок: $e')),
      );
    }
  }

  /// Переход к исполнителю альбома (из шапки).
  Future<void> _goToAlbumArtist() async {
    if (_artists.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('У альбома не указан исполнитель'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    Artist? selected;
    if (_artists.length == 1) {
      selected = _artists.first;
    } else {
      selected = await showModalBottomSheet<Artist>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    'Выберите исполнителя',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Divider(height: 1),
                for (final a in _artists)
                  ListTile(
                    leading: const Icon(Icons.person),
                    title: Text(a.name),
                    onTap: () => Navigator.pop(ctx, a),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      );
    }

    if (selected == null || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ArtistPage(
          artist: selected!,
          playerService: widget.playerService,
        ),
      ),
    );
  }

  Future<void> _showSongOptions(Song song) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Row(
                    children: [
                      Icon(Icons.music_note, color: colorScheme.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.play_arrow),
                  title: const Text('Воспроизвести'),
                  onTap: () => Navigator.pop(context, 'play'),
                ),
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Редактировать трек'),
                  onTap: () => Navigator.pop(context, 'edit'),
                ),
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: const Text('Перейти к исполнителю'),
                  onTap: () => Navigator.pop(context, 'go_to_artist'),
                ),
                ListTile(
                  leading: const Icon(Icons.queue_play_next),
                  title: const Text('Играть следующим'),
                  onTap: () => Navigator.pop(context, 'play_next'),
                ),
                ListTile(
                  leading: const Icon(Icons.add_to_queue),
                  title: const Text('Добавить в очередь'),
                  onTap: () => Navigator.pop(context, 'add_to_queue'),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || action == null) return;

    switch (action) {
      case 'play':
        final idx = _songs.indexWhere((s) => s.id == song.id);
        if (idx < 0) break;
        if (widget.playerService.currentTrack?.id == song.id) {
          widget.playerService.playPause();
        } else {
          _playAll(idx);
        }
        break;
      case 'edit':
        await _openSongEdit(song);
        break;
      case 'go_to_artist':
        if (mounted) {
          await openArtistForSong(
            context: context,
            playerService: widget.playerService,
            song: song,
          );
        }
        break;
      case 'play_next':
        await widget.playerService.playNext([song]);
        break;
      case 'add_to_queue':
        await widget.playerService.addToQueue([song]);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        Scaffold(
          appBar: AppBar(
            title: Text(
              _album.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Редактировать альбом',
                onPressed: _openEdit,
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            bottom: true,
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: _buildHeader(
                          context,
                          colorScheme,
                          textTheme,
                        ),
                      ),
                      if (_songs.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: _buildEmptyState(
                            colorScheme,
                            textTheme,
                          ),
                        )
                      else
                        // SliverReorderableList хранит состояние drag'а
                        // сам, а актуальность playing-state обновляется
                        // ВНУТРИ каждого _ReorderableSongTile (см. ниже).
                        // Так перетаскивание не сбрасывается, когда
                        // меняется текущий трек / play/pause.
                        SliverReorderableList(
                          itemCount: _songs.length,
                          onReorder: _onReorder,
                          itemBuilder: (context, index) {
                            final song = _songs[index];
                            return ReorderableDelayedDragStartListener(
                              key: ValueKey(
                                'song-${song.id ?? index}',
                              ),
                              index: index,
                              child: _ReorderableSongTile(
                                song: song,
                                playerService: widget.playerService,
                                onTap: () {
                                  final isCurrent = widget
                                          .playerService
                                          .currentTrack
                                          ?.id ==
                                      song.id;
                                  if (isCurrent) {
                                    widget.playerService.playPause();
                                  } else {
                                    _playAll(index);
                                  }
                                },
                                onMore: () =>
                                    _showSongOptions(song),
                              ),
                            );
                          },
                        ),
                      const SliverToBoxAdapter(
                        child:
                            SizedBox(height: _miniPlayerReservedSpace),
                      ),
                    ],
                  ),
          ),
        ),
        Positioned.fill(
          child: MiniPlayerHost(playerService: widget.playerService),
        ),
      ],
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    final artistsLabel = _artists.isEmpty
        ? 'Неизвестный исполнитель'
        : _artists.map((a) => a.name).join(', ');
    final year = _album.releaseDate?.year;
    final hasArtists = _artists.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SongArtwork(
                key: ValueKey('album_header_${_album.id}'),
                artworkPath: _coverPath,
                size: 120,
                borderRadius: 8,
                fallbackIcon: Icons.album,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _album.title,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: hasArtists ? _goToAlbumArtist : null,
                      borderRadius: BorderRadius.circular(4),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          artistsLabel,
                          style: textTheme.bodyMedium?.copyWith(
                            color: hasArtists
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (year != null) '$year',
                        '${_songs.length} ${_plural(_songs.length, "трек", "трека", "треков")}',
                      ].join(' • '),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (_album.description != null &&
                        _album.description!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        _album.description!,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed:
                      _songs.isEmpty ? null : () => _playAll(0),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Слушать'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              IconButton.outlined(
                onPressed: _songs.isEmpty ? null : _shufflePlay,
                icon: const Icon(Icons.shuffle),
                tooltip: 'Перемешать',
                style: IconButton.styleFrom(
                  padding: const EdgeInsets.all(12),
                ),
              ),
            ],
          ),
          // Подсказка о перетаскивании — только если есть что переставлять.
          if (_songs.length > 1) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.touch_app_outlined,
                  size: 14,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Долгое нажатие на трек — перетащить в нужное место',
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEmptyState(
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.music_off,
            size: 64,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'В альбоме нет треков',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Отредактируйте трек в «Моей музыке» и укажите название '
            'альбома — трек появится здесь.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  String _plural(int n, String one, String few, String many) {
    final mod10 = n % 10;
    final mod100 = n % 100;
    if (mod10 == 1 && mod100 != 11) return one;
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
      return few;
    }
    return many;
  }
}

/// Трек в списке альбома с реактивными индикаторами play/pause/current.
///
/// Индикаторы обновляются ВНУТРИ этого виджета через
/// ValueListenableBuilder + StreamBuilder, поэтому
/// `SliverReorderableList` сверху не перестраивается при play/pause
/// (иначе drag сбрасывался бы при смене состояния воспроизведения).
///
/// ВАЖНО: обёрнут в `Material(color: Colors.transparent)`.
/// Во время перетаскивания `SliverReorderableList` переносит элемент
/// в `Overlay` (на уровне MaterialApp) — там уже нет `Scaffold`'а с
/// его `Material`, и `ListTile` внутри `SongTile` падал бы с
/// «No Material widget found». Прозрачный Material «переезжает»
/// вместе с элементом и закрывает эту проблему.
class _ReorderableSongTile extends StatelessWidget {
  final Song song;
  final PlayerService playerService;
  final VoidCallback onTap;
  final VoidCallback onMore;

  const _ReorderableSongTile({
    required this.song,
    required this.playerService,
    required this.onTap,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ValueListenableBuilder<int>(
        valueListenable: playerService.currentTrackRevision,
        builder: (context, _, __) {
          return StreamBuilder<bool>(
            stream: playerService.playingStream,
            initialData: playerService.isPlaying,
            builder: (context, snapshot) {
              final isPlaying = snapshot.data ?? false;
              final isCurrent =
                  playerService.currentTrack?.id == song.id;
              return SongTile(
                song: song,
                isCurrent: isCurrent,
                isPlaying: isCurrent && isPlaying,
                subtitle: song.author ?? 'Неизвестный исполнитель',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                onTap: onTap,
                onMore: onMore,
              );
            },
          );
        },
      ),
    );
  }
}