import 'package:flutter/material.dart';
import 'package:mp3_player/models/song.dart';
import 'package:mp3_player/models/playlist.dart';
import 'database.dart';
import 'player.dart';
import 'playlist_edit_page.dart';
import 'mini_player_host.dart';
import 'widgets/song_tile.dart';
import 'widgets/playlist_artwork.dart';
import 'artist_navigation.dart';

class PlaylistDetailPage extends StatefulWidget {
  final Playlist playlist;
  final PlayerService playerService;

  const PlaylistDetailPage({
    super.key,
    required this.playlist,
    required this.playerService,
  });

  @override
  State<PlaylistDetailPage> createState() => _PlaylistDetailPageState();
}

class _PlaylistDetailPageState extends State<PlaylistDetailPage> {
  List<Song> _songs = [];
  bool _isLoading = true;

  late Playlist _playlist;

  static const double _miniPlayerReservedSpace = 80.0;
  static const double _titleRevealThreshold = 100.0;

  final ScrollController _scrollController = ScrollController();
  bool _showAppBarTitle = false;

  @override
  void initState() {
    super.initState();
    _playlist = widget.playlist;
    _scrollController.addListener(_onScroll);
    _loadSongs();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final shouldShow = _scrollController.offset > _titleRevealThreshold;
    if (shouldShow != _showAppBarTitle) {
      setState(() => _showAppBarTitle = shouldShow);
    }
  }

  Future<void> _loadSongs() async {
    if (_playlist.id == null) {
      if (!mounted) return;
      setState(() {
        _songs = [];
        _isLoading = false;
      });
      return;
    }

    if (mounted) setState(() => _isLoading = true);

    final songs =
        await MyDatabase.instance.getSongsForPlaylist(_playlist.id!);

    if (!mounted) return;
    setState(() {
      _songs = songs;
      _isLoading = false;
    });
  }

  Future<void> _refreshPlaylistData() async {
    if (_playlist.id == null) return;
    final all = await MyDatabase.instance.readAllPlaylists();
    final fresh = all.where((p) => p.id == _playlist.id).toList();
    if (fresh.isEmpty) return;
    if (!mounted) return;
    setState(() => _playlist = fresh.first);
  }

  Future<void> _openEdit() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlaylistEditPage(
          playlist: _playlist,
          playerService: widget.playerService,
        ),
      ),
    );

    if (changed == true) {
      await _refreshPlaylistData();
      await _loadSongs();
    }
  }

  /// «Слушать по порядку»: запускает плейлист с первого трека,
  /// явно сбрасывая shuffle-режим.
  void _playAll(int startIndex) {
    if (_songs.isEmpty) return;
    widget.playerService.playFromIndex(
      _songs,
      startIndex,
      sourceLabel: 'ПЛЭЙЛИСТ «${_playlist.name}»',
      playlistId: _playlist.id,
    );
  }

  /// «Перемешать и играть»: включает shuffle и запускает со случайного.
  Future<void> _shufflePlay() async {
    if (_songs.isEmpty) return;
    await widget.playerService.shufflePlay(
      _songs,
      sourceLabel: 'ПЛЭЙЛИСТ «${_playlist.name}»',
      playlistId: _playlist.id,
    );
  }

  Future<void> _removeSongFromPlaylist(Song song) async {
    if (_playlist.id == null || song.id == null) return;

    await MyDatabase.instance.removeSongFromPlaylistBySong(
      _playlist.id!,
      song.id!,
    );
    await _loadSongs();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('«${song.title}» удалён из плейлиста')),
    );
  }

  Future<void> _confirmDeletePlaylist() async {
    if (_playlist.id == null) return;

    final colorScheme = Theme.of(context).colorScheme;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить плейлист?'),
        content: Text(
          'Плейлист «${_playlist.name}» будет удалён. '
          'Треки, добавленные в него, останутся в библиотеке.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.error,
              foregroundColor: colorScheme.onError,
            ),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final playlistName = _playlist.name;

    try {
      await MyDatabase.instance.deletePlaylist(_playlist.id!);
      if (!mounted) return;

      navigator.pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Плейлист «$playlistName» удалён'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка удаления: $e')),
      );
    }
  }

  Future<void> _onMenuAction(String action) async {
    switch (action) {
      case 'edit':
        await _openEdit();
        break;
      case 'refresh':
        await _loadSongs();
        break;
      case 'play_next':
        _showPlaceholder('«Слушать далее» — скоро');
        break;
      case 'share':
        _showPlaceholder('«Поделиться» — скоро');
        break;
      case 'delete':
        await _confirmDeletePlaylist();
        break;
    }
  }

  void _showPlaceholder(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      children: [
        Scaffold(
          body: SafeArea(
            top: false,
            bottom: true,
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                SliverAppBar(
                  pinned: true,
                  backgroundColor: colorScheme.surface,
                  surfaceTintColor: Colors.transparent,
                  scrolledUnderElevation: 0,
                  title: AnimatedSlide(
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOutCubic,
                    offset: _showAppBarTitle
                        ? Offset.zero
                        : const Offset(0.35, 0.0),
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 450),
                      curve: Curves.easeOutCubic,
                      opacity: _showAppBarTitle ? 1.0 : 0.0,
                      child: Text(
                        _playlist.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  actions: [
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert),
                      tooltip: 'Ещё',
                      onSelected: _onMenuAction,
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 20),
                              SizedBox(width: 12),
                              Text('Редактировать'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'refresh',
                          child: Row(
                            children: [
                              Icon(Icons.refresh, size: 20),
                              SizedBox(width: 12),
                              Text('Обновить'),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        const PopupMenuItem(
                          value: 'play_next',
                          child: Row(
                            children: [
                              Icon(Icons.playlist_play, size: 20),
                              SizedBox(width: 12),
                              Text('Слушать далее'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'share',
                          child: Row(
                            children: [
                              Icon(Icons.share_outlined, size: 20),
                              SizedBox(width: 12),
                              Text('Поделиться'),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(),
                        PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: colorScheme.error,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Удалить плейлист',
                                style: TextStyle(color: colorScheme.error),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                SliverToBoxAdapter(
                  child: _buildHeader(context, colorScheme, textTheme),
                ),

                if (_isLoading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_songs.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _buildEmptyState(context, colorScheme, textTheme),
                  )
                else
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
                                        .playerService.currentTrack?.id ==
                                    song.id;
                                return SongTile(
                                  song: song,
                                  isCurrent: isCurrent,
                                  isPlaying: isCurrent && isPlaying,
                                  subtitle: song.author ??
                                      'Неизвестный исполнитель',
                                  contentPadding:
                                      const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 4,
                                  ),
                                  onTap: () {
                                    if (isCurrent) {
                                      widget.playerService.playPause();
                                    } else {
                                      // Запуск именно этого трека.
                                      // playAlbum учитывает текущий shuffle-
                                      // режим: если он включён — оставшиеся
                                      // перемешаются, если выключен — по
                                      // порядку.
                                      final idx = _songs.indexWhere(
                                        (s) => s.id == song.id,
                                      );
                                      if (idx >= 0) {
                                        widget.playerService.playAlbum(
                                          _songs,
                                          idx,
                                          sourceLabel:
                                              'ПЛЭЙЛИСТ «${_playlist.name}»',
                                          playlistId: _playlist.id,
                                        );
                                      }
                                    }
                                  },
                                  onMore: () => _showSongOptions(song),
                                );
                              },
                              childCount: _songs.length,
                            ),
                          );
                        },
                      );
                    },
                  ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: _miniPlayerReservedSpace),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PlaylistArtwork(
                key: ValueKey('pl_header_${_playlist.id}'),
                playlist: _playlist,
                size: 120,
                borderRadius: 8,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _playlist.name,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    if (_playlist.author != null)
                      Text(
                        _playlist.author!,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 6),
                    Text(
                      '${_songs.length} ${_plural(_songs.length, "трек", "трека", "треков")}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (_playlist.description != null &&
                        _playlist.description!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        _playlist.description!,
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
                leading: const Icon(Icons.person_outline),
                title: const Text('Перейти к исполнителю'),
                onTap: () => Navigator.pop(context, 'go_to_artist'),
              ),
              ListTile(
                leading: const Icon(Icons.playlist_remove),
                title: const Text('Удалить из плейлиста'),
                onTap: () => Navigator.pop(context, 'remove'),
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
        final index = _songs.indexWhere((s) => s.id == song.id);
        if (index < 0) break;
        if (widget.playerService.currentTrack?.id == song.id) {
          widget.playerService.playPause();
        } else {
          _playAll(index);
        }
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
      case 'remove':
        await _removeSongFromPlaylist(song);
        break;
    }
  }

  Widget _buildEmptyState(
    BuildContext context,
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
            'В плейлисте пока нет треков',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Откройте «Моя музыка», нажмите «три точки» у трека '
            'и выберите «Добавить в плейлист».',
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
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return few;
    return many;
  }
}