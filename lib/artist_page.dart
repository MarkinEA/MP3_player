import 'package:flutter/material.dart';
import 'package:mp3_player/models/album.dart';
import 'package:mp3_player/models/artist.dart';
import 'package:mp3_player/models/song.dart';
import 'database.dart';
import 'player.dart';
import 'album_detail_page.dart';
import 'artist_edit_page.dart';
import 'mini_player_host.dart';
import 'widgets/song_artwork.dart';
import 'widgets/song_tile.dart';

/// Страница конкретного исполнителя или группы.
///
/// Доступна только «из трека» — списка всех артистов в приложении нет.
/// Показывает аватар, описание, статистику, альбомы и треки.
class ArtistPage extends StatefulWidget {
  final Artist artist;
  final PlayerService playerService;

  const ArtistPage({
    super.key,
    required this.artist,
    required this.playerService,
  });

  @override
  State<ArtistPage> createState() => _ArtistPageState();
}

class _ArtistPageState extends State<ArtistPage> {
  late Artist _artist;
  List<Album> _albums = [];
  List<Song> _songs = [];
  bool _isLoading = true;

  static const double _miniPlayerReservedSpace = 80.0;

  @override
  void initState() {
    super.initState();
    _artist = widget.artist;
    _loadData();
  }

  Future<void> _loadData() async {
    if (_artist.id == null) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      return;
    }
    if (!mounted) return;
    setState(() => _isLoading = true);

    // Перечитываем артиста — вдруг отредактировали в другом экране.
    Artist artist = _artist;
    try {
      artist = await MyDatabase.instance.readArtist(_artist.id!);
    } catch (_) {
      // Артист мог быть удалён — оставляем как было.
    }

    final albums = await MyDatabase.instance.getAlbumsForArtist(_artist.id!);
    final songs = await MyDatabase.instance.getSongsForArtist(_artist.id!);

    if (!mounted) return;
    setState(() {
      _artist = artist;
      _albums = albums;
      _songs = songs;
      _isLoading = false;
    });
  }

  Future<void> _openEdit() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ArtistEditPage(artist: _artist),
      ),
    );
    if (changed == true) await _loadData();
  }

  void _playAll(int startIndex) {
    if (_songs.isEmpty) return;
    widget.playerService.playFromIndex(
      _songs,
      startIndex,
      sourceLabel: 'ИСПОЛНИТЕЛЬ «${_artist.name}»',
    );
  }

  Future<void> _shufflePlay() async {
    if (_songs.isEmpty) return;
    await widget.playerService.shufflePlay(
      _songs,
      sourceLabel: 'ИСПОЛНИТЕЛЬ «${_artist.name}»',
    );
  }

  Future<void> _openAlbum(Album album) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlbumDetailPage(
          album: album,
          playerService: widget.playerService,
        ),
      ),
    );
    await _loadData();
  }

  Future<void> _showSongOptions(Song song) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        return SafeArea(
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
              _artist.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'Редактировать исполнителя',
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
                        child: _buildHeader(colorScheme, textTheme),
                      ),
                      if (_albums.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: Text(
                              'Альбомы',
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        SliverToBoxAdapter(
                          child: SizedBox(
                            height: 196,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              itemCount: _albums.length,
                              itemBuilder: (context, index) {
                                return _AlbumCard(
                                  album: _albums[index],
                                  onTap: () => _openAlbum(_albums[index]),
                                );
                              },
                            ),
                          ),
                        ),
                        const SliverToBoxAdapter(
                          child: SizedBox(height: 16),
                        ),
                      ],
                      if (_songs.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: Row(
                              children: [
                                Text(
                                  'Треки',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${_songs.length}',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ValueListenableBuilder<int>(
                          valueListenable:
                              widget.playerService.currentTrackRevision,
                          builder: (context, _, __) {
                            return StreamBuilder<bool>(
                              stream: widget.playerService.playingStream,
                              initialData: widget.playerService.isPlaying,
                              builder: (context, snapshot) {
                                final isPlaying = snapshot.data ?? false;
                                return SliverList(
                                  delegate: SliverChildBuilderDelegate(
                                    (context, index) {
                                      final song = _songs[index];
                                      final isCurrent = widget
                                              .playerService
                                              .currentTrack
                                              ?.id ==
                                          song.id;
                                      return SongTile(
                                        song: song,
                                        isCurrent: isCurrent,
                                        isPlaying:
                                            isCurrent && isPlaying,
                                        subtitle: [
                                          if ((song.album ?? '')
                                              .isNotEmpty)
                                            song.album!,
                                          if (song.releaseDate != null)
                                            '${song.releaseDate!.year}',
                                        ].join(' • '),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 4,
                                        ),
                                        onTap: () {
                                          if (isCurrent) {
                                            widget.playerService
                                                .playPause();
                                          } else {
                                            _playAll(index);
                                          }
                                        },
                                        onMore: () =>
                                            _showSongOptions(song),
                                      );
                                    },
                                    childCount: _songs.length,
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ],
                      if (_songs.isEmpty && _albums.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: _buildEmptyState(colorScheme, textTheme),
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

  Widget _buildHeader(ColorScheme colorScheme, TextTheme textTheme) {
    final meta = <String>[];
    if (_artist.type == 'group') {
      meta.add('Группа');
    } else if (_artist.type == 'person') {
      meta.add('Исполнитель');
    }
    if (_artist.creationDate != null) {
      final y = _artist.creationDate!.year;
      meta.add(_artist.type == 'group' ? 'с $y' : 'род. $y');
    }
    meta.add(
      '${_songs.length} ${_plural(_songs.length, "трек", "трека", "треков")}',
    );
    meta.add(
      '${_albums.length} ${_plural(_albums.length, "альбом", "альбома", "альбомов")}',
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SongArtwork(
                key: ValueKey('artist_avatar_${_artist.id}'),
                artworkPath: _artist.imagePath,
                size: 120,
                borderRadius: 60,
                fallbackIcon: Icons.person,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _artist.name,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      meta.join(' • '),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (_artist.description != null &&
                        _artist.description!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        _artist.description!,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 4,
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
                  onPressed: _songs.isEmpty ? null : () => _playAll(0),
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
        ],
      ),
    );
  }

  Widget _buildEmptyState(ColorScheme colorScheme, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.person_outline,
            size: 64,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'Нет треков и альбомов',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'У этого исполнителя пока нет связанных треков. '
            'Отредактируйте трек в «Моей музыке» и укажите его '
            'в поле «Автор».',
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

class _AlbumCard extends StatelessWidget {
  final Album album;
  final VoidCallback onTap;

  const _AlbumCard({required this.album, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SongArtwork(
              artworkPath: album.artworkPath,
              size: 140,
              borderRadius: 8,
              fallbackIcon: Icons.album,
            ),
            const SizedBox(height: 8),
            Text(
              album.title,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (album.releaseDate != null)
              Text(
                '${album.releaseDate!.year}',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}