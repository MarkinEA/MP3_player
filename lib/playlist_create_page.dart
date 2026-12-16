import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:mp3_player/models/song.dart';
import 'package:mp3_player/models/playlist.dart';
import 'database.dart';
import 'player.dart';
import 'track_picker_page.dart';

class PlaylistCreatePage extends StatefulWidget {
  /// Опционально: если передан — на странице выбора треков
  /// работает Now Playing indicator.
  final PlayerService? playerService;

  const PlaylistCreatePage({super.key, this.playerService});

  @override
  State<PlaylistCreatePage> createState() => _PlaylistCreatePageState();
}

class _PlaylistCreatePageState extends State<PlaylistCreatePage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _authorController = TextEditingController();
  final TextEditingController _descriptionController =
      TextEditingController();

  final List<Song> _songs = [];

  String? _imagePath;

  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _authorController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // ============================================================
  // ОБЛОЖКА
  // ============================================================

  Future<void> _showArtworkOptions() async {
    final hasArtwork = _imagePath != null && _imagePath!.isNotEmpty;

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Обложка плейлиста',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: Text(
                hasArtwork
                    ? 'Заменить обложку'
                    : 'Выбрать из галереи',
              ),
              onTap: () => Navigator.pop(context, 'pick'),
            ),
            if (hasArtwork)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Удалить обложку'),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;

    if (action == 'pick') {
      await _pickArtworkFromGallery();
    } else if (action == 'remove') {
      await _removeArtwork();
    }
  }

  Future<void> _pickArtworkFromGallery() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );

    if (result == null || result.files.isEmpty) return;
    final srcPath = result.files.single.path;
    if (srcPath == null) return;

    final newPath = await _copyArtworkToAppDir(srcPath);
    if (newPath == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось сохранить обложку')),
      );
      return;
    }

    await _deleteIfManaged(_imagePath);

    if (!mounted) return;
    setState(() => _imagePath = newPath);
  }

  Future<void> _removeArtwork() async {
    await _deleteIfManaged(_imagePath);
    if (!mounted) return;
    setState(() => _imagePath = null);
  }

  Future<String?> _copyArtworkToAppDir(String sourcePath) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final dir = Directory('${appDir.path}/playlist_artwork');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final ext = path.extension(sourcePath);
      final unique = DateTime.now().millisecondsSinceEpoch;
      final dest = File('${dir.path}/pl_$unique$ext');

      await File(sourcePath).copy(dest.path);
      return dest.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> _deleteIfManaged(String? artworkPath) async {
    if (artworkPath == null || artworkPath.isEmpty) return;
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final artworkDir = '${appDir.path}/playlist_artwork';
      if (!artworkPath.startsWith(artworkDir)) return;
      final f = File(artworkPath);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {
      // Игнорируем — не критично.
    }
  }

  // ============================================================
  // ТРЕКИ
  // ============================================================

  Future<void> _pickTracks() async {
    final excluded = _songs.map((s) => s.id).whereType<int>().toSet();

    final picked = await Navigator.of(context).push<List<Song>>(
      MaterialPageRoute(
        builder: (_) => TrackPickerPage(
          excludedSongIds: excluded,
          playerService: widget.playerService,
        ),
      ),
    );

    if (picked == null || picked.isEmpty) return;

    setState(() {
      for (final song in picked) {
        if (song.id == null) continue;
        if (_songs.any((s) => s.id == song.id)) continue;
        _songs.add(song);
      }
    });
  }

  void _removeSong(Song song) {
    setState(() {
      _songs.removeWhere((s) => s.id == song.id);
    });
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) newIndex--;
      final item = _songs.removeAt(oldIndex);
      _songs.insert(newIndex, item);
    });
  }

  // ============================================================
  // СОХРАНЕНИЕ
  // ============================================================

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите название плейлиста')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final playlist = Playlist(
        name: name,
        author: _authorController.text.trim().isEmpty
            ? 'Пользователь'
            : _authorController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        imagePath: _imagePath,
        createdAt: DateTime.now(),
      );

      final created = await MyDatabase.instance.createPlaylist(playlist);

      if (created.id != null && _songs.isNotEmpty) {
        await MyDatabase.instance.setPlaylistSongs(created.id!, _songs);
      }

      if (!mounted) return;
      setState(() => _isSaving = false);

      Navigator.of(context).pop(created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка: $e')),
      );
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Новый плейлист'),
        actions: [
          IconButton(
            icon: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            tooltip: 'Сохранить',
            onPressed: _isSaving ? null : _save,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // === Обложка ===
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Center(
                        child: GestureDetector(
                          onTap: _showArtworkOptions,
                          child: Stack(
                            children: [
                              _buildArtworkPreview(colorScheme),
                              Positioned(
                                right: 8,
                                bottom: 8,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.black
                                        .withValues(alpha: 0.55),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.edit,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Center(
                        child: Text(
                          'Нажмите на обложку, чтобы изменить',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // === Форма ===
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Column(
                        children: [
                          TextField(
                            controller: _nameController,
                            autofocus: true,
                            textCapitalization:
                                TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              labelText: 'Название',
                              hintText: 'Например, «Для тренировки»',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _authorController,
                            decoration: const InputDecoration(
                              labelText: 'Автор',
                              hintText: 'Пользователь',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _descriptionController,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Описание',
                              hintText: 'Необязательно',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const Divider(height: 24),

                    // === Заголовок «Треки» + «Добавить трек» ===
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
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
                          const Spacer(),
                          TextButton.icon(
                            onPressed: _pickTracks,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Добавить трек'),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),

                    // === Список выбранных треков (drag-n-drop) ===
                    if (_songs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: _buildEmpty(colorScheme, textTheme),
                      )
                    else
                      ReorderableListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 16),
                        buildDefaultDragHandles: false,
                        itemCount: _songs.length,
                        onReorder: _onReorder,
                        itemBuilder: (context, index) {
                          return _buildTile(
                            _songs[index],
                            index,
                            colorScheme,
                            textTheme,
                          );
                        },
                      ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildArtworkPreview(ColorScheme colorScheme) {
    final imagePath = _imagePath;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 180,
        height: 180,
        child: (imagePath != null && imagePath.isNotEmpty)
            ? Image.file(
                File(imagePath),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _placeholder(colorScheme),
              )
            : _placeholder(colorScheme),
      ),
    );
  }

  Widget _placeholder(ColorScheme colorScheme) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: Icon(
        Icons.add_photo_alternate_outlined,
        color: Colors.white.withValues(alpha: 0.4),
        size: 56,
      ),
    );
  }

  Widget _buildTile(
    Song song,
    int index,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return ListTile(
      key: ValueKey('pick_song_${song.id ?? song.path}_$index'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: ReorderableDragStartListener(
        index: index,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            Icons.drag_handle,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      title: Text(
        song.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        song.author ?? 'Неизвестный исполнитель',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodySmall?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: IconButton(
        icon: const Icon(Icons.remove_circle_outline),
        tooltip: 'Убрать',
        color: colorScheme.error,
        onPressed: () => _removeSong(song),
      ),
    );
  }

  Widget _buildEmpty(ColorScheme colorScheme, TextTheme textTheme) {
    return Column(
      children: [
        Icon(
          Icons.queue_music,
          size: 64,
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
        ),
        const SizedBox(height: 16),
        Text(
          'Пока нет треков',
          style: textTheme.titleMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            'Нажмите «Добавить трек», чтобы выбрать песни из библиотеки.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}