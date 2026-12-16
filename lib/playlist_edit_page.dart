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

class PlaylistEditPage extends StatefulWidget {
  final Playlist playlist;
  final PlayerService playerService;

  const PlaylistEditPage({
    super.key,
    required this.playlist,
    required this.playerService,
  });

  @override
  State<PlaylistEditPage> createState() => _PlaylistEditPageState();
}

class _PlaylistEditPageState extends State<PlaylistEditPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _authorController;
  late final TextEditingController _releaseDateController;
  late final TextEditingController _descriptionController;

  List<Song> _songs = [];

  /// Путь к пользовательской обложке. null = авто-сетка 2×2.
  String? _imagePath;

  /// Дата релиза плейлиста. null = не задана. Новое в v6.
  DateTime? _releaseDate;

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.playlist.name);
    _authorController =
        TextEditingController(text: widget.playlist.author ?? '');
    _descriptionController =
        TextEditingController(text: widget.playlist.description ?? '');
    _imagePath = widget.playlist.imagePath;
    _releaseDate = widget.playlist.releaseDate;
    _releaseDateController =
        TextEditingController(text: _formatDate(_releaseDate));
    _loadSongs();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _authorController.dispose();
    _releaseDateController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime? d) {
    if (d == null) return '';
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd.$mm.${d.year}';
  }

  Future<void> _loadSongs() async {
    if (widget.playlist.id == null) {
      if (!mounted) return;
      setState(() {
        _songs = [];
        _isLoading = false;
      });
      return;
    }

    if (mounted) setState(() => _isLoading = true);

    final songs =
        await MyDatabase.instance.getSongsForPlaylist(widget.playlist.id!);

    if (!mounted) return;
    setState(() {
      _songs = songs;
      _isLoading = false;
    });
  }

  // ============================================================
  // ДАТА РЕЛИЗА
  // ============================================================

  Future<void> _pickReleaseDate() async {
    final now = DateTime.now();
    final base = _releaseDate ?? DateTime(now.year);
    // showDatePicker падает, если initialDate > lastDate — клампим.
    final initial = base.isAfter(now) ? now : base;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1800),
      lastDate: now,
      helpText: 'Дата релиза',
      cancelText: 'Отмена',
      confirmText: 'ОК',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _releaseDate = picked;
      _releaseDateController.text = _formatDate(picked);
    });
  }

  void _clearReleaseDate() {
    setState(() {
      _releaseDate = null;
      _releaseDateController.text = '';
    });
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
                subtitle: const Text(
                  'Плейлист вернётся к автоматической обложке',
                ),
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

  Future<void> _removeSongFromPlaylist(Song song) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить из плейлиста?'),
        content: Text(
          'Трек «${song.title}» будет удалён из этого плейлиста. '
          'Сама песня останется в библиотеке. '
          'Изменения применятся после нажатия «Сохранить».',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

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
    if (widget.playlist.id == null) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Название плейлиста не может быть пустым')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      // ВАЖНО: releaseDate передаём явно. updatePlaylist() пишет весь
      // toJson(), поэтому без этого поле было бы затёрто null-ом.
      final updated = Playlist(
        id: widget.playlist.id,
        name: name,
        author: _authorController.text.trim().isEmpty
            ? null
            : _authorController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        imagePath: _imagePath,
        createdAt: widget.playlist.createdAt,
        releaseDate: _releaseDate,
      );
      await MyDatabase.instance.updatePlaylist(updated);

      await MyDatabase.instance.setPlaylistSongs(
        widget.playlist.id!,
        _songs,
      );

      if (!mounted) return;
      setState(() => _isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Изменения сохранены')),
      );

      Navigator.of(context).pop(true);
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
        title: const Text('Редактирование плейлиста'),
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
        bottom: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              keyboardDismissBehavior:
                  ScrollViewKeyboardDismissBehavior.onDrag,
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
                          _imagePath == null
                              ? 'Обложка подбирается автоматически. '
                                  'Нажмите, чтобы задать свою.'
                              : 'Нажмите на обложку, чтобы изменить',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // === Форма ===
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Column(
                        children: [
                          TextField(
                            controller: _nameController,
                            textCapitalization:
                                TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              labelText: 'Название',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _authorController,
                            decoration: const InputDecoration(
                              labelText: 'Автор',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // === Дата релиза ===
                          TextField(
                            controller: _releaseDateController,
                            readOnly: true,
                            onTap: _pickReleaseDate,
                            decoration: InputDecoration(
                              labelText: 'Дата релиза',
                              hintText: 'Необязательно',
                              border: const OutlineInputBorder(),
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_releaseDate != null)
                                    IconButton(
                                      icon: const Icon(Icons.clear),
                                      tooltip: 'Очистить',
                                      onPressed: _clearReleaseDate,
                                    ),
                                  IconButton(
                                    icon:
                                        const Icon(Icons.calendar_today),
                                    tooltip: 'Выбрать дату',
                                    onPressed: _pickReleaseDate,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          TextField(
                            controller: _descriptionController,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Описание',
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

                    // === Список треков с drag-n-drop ===
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (_songs.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: _buildEmptyState(colorScheme, textTheme),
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
                          final song = _songs[index];
                          return _buildReorderableTile(
                            song,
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
        width: 160,
        height: 160,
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
        size: 48,
      ),
    );
  }

  Widget _buildReorderableTile(
    Song song,
    int index,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return ListTile(
      key: ValueKey('song_${song.id ?? song.path}_$index'),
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
        style: textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w500,
        ),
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
        tooltip: 'Удалить из плейлиста',
        color: colorScheme.error,
        onPressed: () => _removeSongFromPlaylist(song),
      ),
    );
  }

  Widget _buildEmptyState(ColorScheme colorScheme, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          Icon(
            Icons.music_off,
            size: 56,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 12),
          Text(
            'В плейлисте пока нет треков',
            style: textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Нажмите «Добавить трек», чтобы выбрать песни из библиотеки.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}