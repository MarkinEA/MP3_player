import 'package:flutter/material.dart';
import 'playlist_picker_page.dart';
import 'package:mp3_player/models/song.dart';
import 'package:mp3_player/models/playlist.dart';
import 'database.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'player.dart';
import 'song_edit_page.dart';
import 'widgets/song_artwork.dart';
import 'widgets/song_tile.dart';
import 'artist_navigation.dart';

enum SortType { addTime, releaseDate, title, author }

extension SortTypeLabel on SortType {
  String get label {
    switch (this) {
      case SortType.addTime:
        return 'Дате добавления';
      case SortType.releaseDate:
        return 'Дате релиза';
      case SortType.title:
        return 'Названию';
      case SortType.author:
        return 'Исполнителю';
    }
  }
}

class LibraryPage extends StatefulWidget {
  final PlayerService playerService;

  const LibraryPage({super.key, required this.playerService});

  @override
  State<LibraryPage> createState() => LibraryPageState();
}

class LibraryPageState extends State<LibraryPage> {
  List<Song> songsList = [];
  bool isLoading = false;

  SortType _sortType = SortType.addTime;
  bool _sortAscending = false;

  static const double _miniPlayerReservedSpace = 80.0;

  @override
  void initState() {
    super.initState();
    refreshSongs();
  }

  Future<void> refreshSongs() async {
    if (!mounted) return;
    setState(() => isLoading = true);
    final songs = await MyDatabase.instance.readAllSongs();
    if (!mounted) return;
    setState(() {
      songsList = songs;
      _applySortInPlace();
      isLoading = false;
    });
  }

  void _applySortInPlace() {
    songsList.sort((a, b) {
      int result;
      switch (_sortType) {
        case SortType.addTime:
          result = a.addTime.compareTo(b.addTime);
          break;
        case SortType.releaseDate:
          final ad = a.releaseDate?.year ?? a.year;
          final bd = b.releaseDate?.year ?? b.year;
          if (ad == null && bd == null) {
            result = 0;
          } else if (ad == null) {
            return 1;
          } else if (bd == null) {
            return -1;
          } else {
            result = ad.compareTo(bd);
          }
          break;
        case SortType.title:
          result = (a.title ?? '')
              .toLowerCase()
              .compareTo((b.title ?? '').toLowerCase());
          break;
        case SortType.author:
          result = (a.author ?? '')
              .toLowerCase()
              .compareTo((b.author ?? '').toLowerCase());
          break;
      }
      return _sortAscending ? result : -result;
    });
  }

  Future<void> _showSortOptions() async {
    final selected = await showModalBottomSheet<SortType>(
      context: context,
      showDragHandle: true,
      // isScrollControlled + SingleChildScrollView — чтобы меню
      // не overflow'ило на маленьких экранах/в ландшафте.
      isScrollControlled: true,
      builder: (context) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Text(
                    'Сортировать по',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                for (final type in SortType.values)
                  ListTile(
                    title: Text(type.label),
                    trailing: _sortType == type
                        ? Icon(
                            Icons.check,
                            color: Theme.of(context).colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.pop(context, type),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && selected != _sortType) {
      setState(() {
        _sortType = selected;
        _applySortInPlace();
      });
    }
  }

  void _toggleSortDirection() {
    setState(() {
      _sortAscending = !_sortAscending;
      _applySortInPlace();
    });
  }

  Future<void> addSong() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: true,
    );
    if (result != null) {
      for (final file in result.files) {
        if (file.path == null) continue;
        final song = Song(
          path: file.path!,
          title: path.basenameWithoutExtension(file.name),
          author: 'Неизвестный исполнитель',
          album: 'Неизвестный альбом',
          discription: '',
          addTime: DateTime.now(),
        );
        await MyDatabase.instance.create(song);
      }
      await refreshSongs();
    }
  }

  Future<void> deleteSong(int id) async {
    await MyDatabase.instance.delete(id);
    await refreshSongs();
  }

  Future<void> _openEditSong(Song song) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SongEditPage(song: song),
      ),
    );

    if (changed == true) {
      await refreshSongs();
    }
  }

  Future<void> _showTrackOptions(Song song) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      // isScrollControlled + SingleChildScrollView — чтобы 6+
      // пунктов меню не overflow'или на маленьких экранах.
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
                      SongArtwork(
                        artworkPath: song.artworkPath,
                        size: 48,
                        borderRadius: 6,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              song.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              song.author ?? 'Неизвестный исполнитель',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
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
                ListTile(
                  leading: const Icon(Icons.playlist_add),
                  title: const Text('Добавить в плейлист'),
                  onTap: () => Navigator.pop(context, 'add_to_playlist'),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Удалить из библиотеки'),
                  onTap: () => Navigator.pop(context, 'delete'),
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
      case 'edit':
        await _openEditSong(song);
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
        await _playNext(song);
        break;
      case 'add_to_queue':
        await _addToQueue(song);
        break;
      case 'add_to_playlist':
        await _addToPlaylist(song);
        break;
      case 'delete':
        if (song.id != null) {
          await deleteSong(song.id!);
        }
        break;
    }
  }

  Future<void> _playNext(Song song) async {
    await widget.playerService.playNext([song]);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('«${song.title}» будет воспроизведён следующим'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _addToQueue(Song song) async {
    await widget.playerService.addToQueue([song]);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('«${song.title}» добавлен в очередь'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _addToPlaylist(Song song) async {
    if (song.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Этот трек не из библиотеки — сначала добавьте его в «Мою музыку»',
          ),
        ),
      );
      return;
    }

    final result = await Navigator.of(context).push<Playlist>(
      MaterialPageRoute(
        builder: (_) => PlaylistPickerPage(songToAdd: song),
      ),
    );

    if (result == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('«${song.title}» добавлен в «${result.name}»'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildShuffleToggle(BuildContext context) {
    return StreamBuilder<bool>(
      stream: widget.playerService.shuffleModeStream,
      initialData: widget.playerService.isShuffleEnabled,
      builder: (context, snapshot) {
        final enabled = snapshot.data ?? false;
        final colorScheme = Theme.of(context).colorScheme;

        final Color background = enabled
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest;
        final Color foreground = enabled
            ? colorScheme.onPrimaryContainer
            : colorScheme.onSurfaceVariant;

        return Material(
          color: background,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => widget.playerService.toggleShuffle(),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 6.0,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.shuffle, size: 18, color: foreground),
                  const SizedBox(width: 6),
                  Text(
                    'Перемешать',
                    style: TextStyle(
                      color: foreground,
                      fontWeight:
                          enabled ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSortBlock(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color background = colorScheme.surfaceContainerHighest;
    final Color foreground = colorScheme.onSurfaceVariant;

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          InkWell(
            onTap: _showSortOptions,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 8.0,
              ),
              child: Text(
                _sortType.label,
                style: TextStyle(
                  color: foreground,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            height: 20,
            color: foreground.withValues(alpha: 0.2),
          ),
          InkWell(
            onTap: _toggleSortDirection,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 8.0,
              ),
              child: AnimatedRotation(
                turns: _sortAscending ? 0.0 : 0.5,
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  Icons.arrow_downward,
                  size: 18,
                  color: foreground,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: true,
      left: true,
      right: true,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: <Widget>[
                _buildShuffleToggle(context),
                const Spacer(),
                _buildSortBlock(context),
              ],
            ),
          ),
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : ValueListenableBuilder<int>(
                    valueListenable:
                        widget.playerService.currentTrackRevision,
                    builder: (context, _, __) {
                      return StreamBuilder<bool>(
                        stream: widget.playerService.playingStream,
                        initialData: widget.playerService.isPlaying,
                        builder: (context, snapshot) {
                          final isPlaying = snapshot.data ?? false;
                          return ListView.builder(
                            padding: const EdgeInsets.only(
                              bottom: _miniPlayerReservedSpace,
                            ),
                            itemCount: songsList.length,
                            itemBuilder: (BuildContext context, index) {
                              final song = songsList[index];
                              final isCurrent = widget
                                      .playerService.currentTrack?.id ==
                                  song.id;
                              return SongTile(
                                song: song,
                                isCurrent: isCurrent,
                                isPlaying: isCurrent && isPlaying,
                                subtitle: _subtitleFor(song),
                                useCard: true,
                                onTap: () {
                                  if (isCurrent) {
                                    widget.playerService.playPause();
                                  } else {
                                    widget.playerService
                                        .playAlbum(songsList, index);
                                  }
                                },
                                onMore: () => _showTrackOptions(song),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String _subtitleFor(Song song) {
    final parts = <String>[];
    if (song.author != null && song.author!.isNotEmpty) {
      parts.add(song.author!);
    }
    final displayYear = song.releaseDate?.year ?? song.year;
    if (displayYear != null) {
      parts.add('$displayYear');
    }
    if (parts.isEmpty) {
      return path.basename(song.path);
    }
    return parts.join(' • ');
  }
}