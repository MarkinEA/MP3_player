// ВНИМАНИЕ: этот файл — бывший album_page.dart.
// Класс переименован AlbumPage → PlaylistsPage, потому что теперь
// «альбомы» — это отдельная сущность (см. albums_page.dart).

import 'package:flutter/material.dart';
import 'package:mp3_player/models/playlist.dart';
import 'database.dart';
import 'player.dart';
import 'playlist_detail_page.dart';
import 'playlist_edit_page.dart';
import 'playlist_create_page.dart';
import 'widgets/playlist_artwork.dart';

/// Режимы сортировки списка плейлистов.
enum PlaylistSortType { createdAt, name, author }

extension PlaylistSortTypeLabel on PlaylistSortType {
  String get label {
    switch (this) {
      case PlaylistSortType.createdAt:
        return 'Дате добавления';
      case PlaylistSortType.name:
        return 'Названию';
      case PlaylistSortType.author:
        return 'Исполнителю';
    }
  }
}

class PlaylistsPage extends StatefulWidget {
  final PlayerService playerService;

  const PlaylistsPage({super.key, required this.playerService});

  @override
  State<PlaylistsPage> createState() => _PlaylistsPageState();
}

class _PlaylistsPageState extends State<PlaylistsPage> {
  List<Playlist> _playlists = [];
  bool _isLoading = true;

  PlaylistSortType _sortType = PlaylistSortType.createdAt;
  bool _sortAscending = false;

  static const double _miniPlayerReservedSpace = 80.0;

  @override
  void initState() {
    super.initState();
    _loadPlaylists();
  }

  Future<void> _loadPlaylists() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    final playlists = await MyDatabase.instance.readAllPlaylists();
    if (!mounted) return;
    setState(() {
      _playlists = playlists;
      _applySortInPlace();
      _isLoading = false;
    });
  }

  void _applySortInPlace() {
    _playlists.sort((a, b) {
      int result;
      switch (_sortType) {
        case PlaylistSortType.createdAt:
          result = a.createdAt.compareTo(b.createdAt);
          break;

        case PlaylistSortType.name:
          result = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          break;
        case PlaylistSortType.author:
          result = (a.author ?? '')
              .toLowerCase()
              .compareTo((b.author ?? '').toLowerCase());
          break;
      }
      return _sortAscending ? result : -result;
    });
  }

  Future<void> _showSortOptions() async {
    final selected = await showModalBottomSheet<PlaylistSortType>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Text(
                  'Сортировать по',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ),
              for (final type in PlaylistSortType.values)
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

  Future<void> _createPlaylist() async {
    final created = await Navigator.of(context).push<Playlist>(
      MaterialPageRoute(
        builder: (_) => PlaylistCreatePage(
          playerService: widget.playerService,
        ),
      ),
    );

    if (created == null) return;

    await _loadPlaylists();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Плейлист "${created.name}" создан')),
      );
    }
  }

  Future<void> _openPlaylist(Playlist playlist) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlaylistDetailPage(
          playlist: playlist,
          playerService: widget.playerService,
        ),
      ),
    );
    await _loadPlaylists();
  }

  Future<void> _editPlaylist(Playlist playlist) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlaylistEditPage(
          playlist: playlist,
          playerService: widget.playerService,
        ),
      ),
    );
    if (changed == true) {
      await _loadPlaylists();
    }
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
                onTap: _createPlaylist,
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
                        Icons.playlist_add,
                        color: Theme.of(context).colorScheme.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Создать плейлист',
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
              : _playlists.isEmpty
                  ? _buildEmptyState(context)
                  : ListView.builder(
                      padding: const EdgeInsets.only(
                        bottom: _miniPlayerReservedSpace,
                      ),
                      itemCount: _playlists.length,
                      itemBuilder: (context, index) {
                        return _buildPlaylistTile(
                          context,
                          _playlists[index],
                        );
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
              Icons.queue_music,
              size: 64,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              'Пока нет плейлистов',
              style: textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Нажмите «Создать плейлист», чтобы добавить первый',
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

  Widget _buildPlaylistTile(BuildContext context, Playlist playlist) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16.0,
        vertical: 4.0,
      ),
      leading: PlaylistArtwork(
        key: ValueKey('pl_art_${playlist.id}'),
        playlist: playlist,
        size: 56,
        borderRadius: 4,
      ),
      title: Text(
        playlist.name,
        style: textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitle: Text(
        playlist.author ?? 'Без автора',
        style: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.more_vert),
        color: colorScheme.onSurfaceVariant,
        onPressed: () => _showPlaylistOptions(playlist),
      ),
      onTap: () => _openPlaylist(playlist),
    );
  }

  Future<void> _showPlaylistOptions(Playlist playlist) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                playlist.name,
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
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Редактировать'),
              onTap: () => Navigator.pop(context, 'edit'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Удалить плейлист'),
              onTap: () => Navigator.pop(context, 'delete'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;

    switch (action) {
      case 'open':
        await _openPlaylist(playlist);
        break;
      case 'edit':
        await _editPlaylist(playlist);
        break;
      case 'delete':
        if (playlist.id != null) {
          await MyDatabase.instance.deletePlaylist(playlist.id!);
          await _loadPlaylists();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Плейлист "${playlist.name}" удалён')),
          );
        }
        break;
    }
  }
}

// ============================================================
// ДИАЛОГ БЫСТРОГО СОЗДАНИЯ ПЛЕЙЛИСТА
// (без изменений — используется library_page.dart)
// ============================================================

class CreatePlaylistDialog extends StatefulWidget {
  const CreatePlaylistDialog({super.key});

  @override
  State<CreatePlaylistDialog> createState() => _CreatePlaylistDialogState();
}

class _CreatePlaylistDialogState extends State<CreatePlaylistDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _authorController = TextEditingController();
  final TextEditingController _descriptionController =
      TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _authorController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите название плейлиста')),
      );
      return;
    }

    final playlist = Playlist(
      name: name,
      author: _authorController.text.trim().isEmpty
          ? 'Пользователь'
          : _authorController.text.trim(),
      description: _descriptionController.text.trim().isEmpty
          ? null
          : _descriptionController.text.trim(),
      imagePath: null,
      createdAt: DateTime.now(),
    );

    Navigator.pop(context, playlist);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Новый плейлист'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Название',
                hintText: 'Например, «Для тренировки»',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _authorController,
              decoration: const InputDecoration(
                labelText: 'Автор',
                hintText: 'Пользователь',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Описание',
                hintText: 'Необязательно',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Создать'),
        ),
      ],
    );
  }
}