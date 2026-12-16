import 'package:flutter/material.dart';
import 'package:mp3_player/models/album.dart';
import 'package:mp3_player/models/artist.dart';
import 'database.dart';
import 'player.dart';
import 'album_detail_page.dart';
import 'album_edit_page.dart';
import 'artist_page.dart';
import 'widgets/song_artwork.dart';

enum AlbumSortType { title, releaseDate, artist, createdAt }

extension AlbumSortTypeLabel on AlbumSortType {
  String get label {
    switch (this) {
      case AlbumSortType.title:
        return 'Названию';
      case AlbumSortType.releaseDate:
        return 'Дате релиза';
      case AlbumSortType.artist:
        return 'Исполнителю';
      case AlbumSortType.createdAt:
        return 'Дате добавления';
    }
  }
}

class AlbumsPage extends StatefulWidget {
  final PlayerService playerService;

  const AlbumsPage({super.key, required this.playerService});

  @override
  State<AlbumsPage> createState() => _AlbumsPageState();
}

class _AlbumsPageState extends State<AlbumsPage> {
  List<Album> _albums = [];
  final Map<int, List<Artist>> _artistsMap = {};
  final Map<int, int> _songCountMap = {};
  final Map<int, String?> _coverMap = {};

  bool _isLoading = true;

  AlbumSortType _sortType = AlbumSortType.title;
  bool _sortAscending = true;

  static const double _miniPlayerReservedSpace = 80.0;

  @override
  void initState() {
    super.initState();
    _loadAlbums();
  }

  Future<void> _loadAlbums() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    final albums = await MyDatabase.instance.readAllAlbums();

    final artistsMap = <int, List<Artist>>{};
    final songCountMap = <int, int>{};
    final coverMap = <int, String?>{};

    for (final album in albums) {
      if (album.id == null) continue;
      final id = album.id!;
      final songs = await MyDatabase.instance.getSongsForAlbum(id);
      final artists = await MyDatabase.instance.getArtistsForAlbum(id);
      songCountMap[id] = songs.length;
      artistsMap[id] = artists;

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
      coverMap[id] = cover;
    }

    if (!mounted) return;
    setState(() {
      _albums = albums;
      _artistsMap
        ..clear()
        ..addAll(artistsMap);
      _songCountMap
        ..clear()
        ..addAll(songCountMap);
      _coverMap
        ..clear()
        ..addAll(coverMap);
      _applySortInPlace();
      _isLoading = false;
    });
  }

  void _applySortInPlace() {
    _albums.sort((a, b) {
      int result;
      switch (_sortType) {
        case AlbumSortType.title:
          result = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          break;
        case AlbumSortType.releaseDate:
          final ar = a.releaseDate;
          final br = b.releaseDate;
          if (ar == null && br == null) {
            result = 0;
          } else if (ar == null) {
            return 1;
          } else if (br == null) {
            return -1;
          } else {
            result = ar.compareTo(br);
          }
          break;
        case AlbumSortType.artist:
          final an = _primaryArtistName(a).toLowerCase();
          final bn = _primaryArtistName(b).toLowerCase();
          if (an.isEmpty && bn.isEmpty) {
            result = 0;
          } else if (an.isEmpty) {
            return 1;
          } else if (bn.isEmpty) {
            return -1;
          } else {
            result = an.compareTo(bn);
          }
          break;
        case AlbumSortType.createdAt:
          result = a.createdAt.compareTo(b.createdAt);
          break;
      }
      return _sortAscending ? result : -result;
    });
  }

  String _primaryArtistName(Album album) {
    if (album.id == null) return '';
    final list = _artistsMap[album.id];
    if (list == null || list.isEmpty) return '';
    return list.first.name;
  }

  String _artistsLabel(Album album) {
    if (album.id == null) return 'Неизвестный исполнитель';
    final list = _artistsMap[album.id];
    if (list == null || list.isEmpty) return 'Неизвестный исполнитель';
    return list.map((a) => a.name).join(', ');
  }

  String _subtitleFor(Album album) {
    final parts = <String>[];
    parts.add(_artistsLabel(album));
    final year = album.releaseDate?.year;
    if (year != null) parts.add('$year');
    if (album.id != null) {
      final count = _songCountMap[album.id] ?? 0;
      if (count > 0) {
        parts.add('$count ${_plural(count, "трек", "трека", "треков")}');
      }
    }
    return parts.join(' • ');
  }

  Future<void> _showSortOptions() async {
    final selected = await showModalBottomSheet<AlbumSortType>(
      context: context,
      showDragHandle: true,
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
                for (final type in AlbumSortType.values)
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

  Future<void> _openAlbum(Album album) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AlbumDetailPage(
          album: album,
          playerService: widget.playerService,
        ),
      ),
    );
    await _loadAlbums();
  }

  Future<void> _editAlbum(Album album) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AlbumEditPage(album: album),
      ),
    );
    if (changed == true) await _loadAlbums();
  }

  /// Переход к исполнителю альбома.
  ///
  /// Если у альбома несколько артистов (компиляция) — показывает
  /// пикер. Если ноль — snackbar. Иначе — открывает ArtistPage.
  Future<void> _goToArtistForAlbum(Album album) async {
    if (album.id == null) return;
    final artists = _artistsMap[album.id] ?? const <Artist>[];
    if (artists.isEmpty) {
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
    if (artists.length == 1) {
      selected = artists.first;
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
                for (final a in artists)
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 16.0,
            vertical: 12.0,
          ),
          child: Row(
            children: [
              InkWell(
                onTap: _loadAlbums,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.refresh,
                        color: Theme.of(context).colorScheme.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Обновить',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w500,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              _buildSortBlock(context),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _albums.isEmpty
                  ? _buildEmptyState(context)
                  : ListView.builder(
                      padding: const EdgeInsets.only(
                        bottom: _miniPlayerReservedSpace,
                      ),
                      itemCount: _albums.length,
                      itemBuilder: (context, index) {
                        return _buildAlbumTile(context, _albums[index]);
                      },
                    ),
        ),
      ],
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

  Widget _buildEmptyState(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.album_outlined,
              size: 64,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              'Пока нет альбомов',
              style: textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Альбомы появляются автоматически при добавлении '
              'музыки с тегом «Альбом». Можно отредактировать трек '
              'и указать альбом вручную.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlbumTile(BuildContext context, Album album) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final cover = album.id != null ? _coverMap[album.id] : null;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16.0,
        vertical: 4.0,
      ),
      leading: SongArtwork(
        key: ValueKey('album_art_${album.id}'),
        artworkPath: cover,
        size: 56,
        borderRadius: 4,
        fallbackIcon: Icons.album,
      ),
      title: Text(
        album.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        _subtitleFor(album),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.more_vert),
        color: colorScheme.onSurfaceVariant,
        onPressed: () => _showAlbumOptions(album),
      ),
      onTap: () => _openAlbum(album),
    );
  }

  Future<void> _showAlbumOptions(Album album) async {
    final hasArtists =
        album.id != null && (_artistsMap[album.id]?.isNotEmpty ?? false);

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  album.title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.play_arrow),
                title: const Text('Открыть'),
                onTap: () => Navigator.pop(context, 'open'),
              ),
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Перейти к исполнителю'),
                enabled: hasArtists,
                onTap: hasArtists
                    ? () => Navigator.pop(context, 'go_to_artist')
                    : null,
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Редактировать'),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Удалить альбом'),
                subtitle: const Text(
                  'Треки останутся в библиотеке, но потеряют привязку '
                  'к этому альбому',
                ),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );

    if (!mounted || action == null) return;

    switch (action) {
      case 'open':
        await _openAlbum(album);
        break;
      case 'go_to_artist':
        await _goToArtistForAlbum(album);
        break;
      case 'edit':
        await _editAlbum(album);
        break;
      case 'delete':
        if (album.id == null) break;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) {
            final colorScheme = Theme.of(context).colorScheme;
            return AlertDialog(
              title: const Text('Удалить альбом?'),
              content: Text(
                'Альбом «${album.title}» будет удалён. '
                'Треки останутся в библиотеке, но потеряют '
                'привязку к этому альбому.',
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
            );
          },
        );
        if (confirmed != true || !mounted) return;
        await MyDatabase.instance.deleteAlbum(album.id!);
        await _loadAlbums();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Альбом «${album.title}» удалён')),
        );
        break;
    }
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