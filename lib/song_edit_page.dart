import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:mp3_player/models/song.dart';
import 'package:mp3_player/models/tag.dart';
import 'database.dart';
import 'widgets/song_artwork.dart';

class SongEditPage extends StatefulWidget {
  final Song song;

  const SongEditPage({super.key, required this.song});

  @override
  State<SongEditPage> createState() => _SongEditPageState();
}

class _SongEditPageState extends State<SongEditPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _authorController;
  late final TextEditingController _albumController;
  late final TextEditingController _releaseDateController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _lyricsController;
  final TextEditingController _tagController = TextEditingController();

  /// Дата релиза. null = неизвестна. Заменяет deprecated year.
  DateTime? _releaseDate;

  String? _artworkPath;

  bool _isSaving = false;

  // === Теги ===
  List<Tag> _allTags = const [];
  List<Tag> _songTags = const [];
  bool _tagsLoading = true;

  @override
  void initState() {
    super.initState();
    final s = widget.song;
    _titleController = TextEditingController(text: s.title);
    _authorController = TextEditingController(text: s.author ?? '');
    _albumController = TextEditingController(text: s.album ?? '');
    _descriptionController =
        TextEditingController(text: s.discription ?? '');
    _lyricsController = TextEditingController(text: s.lyrics ?? '');

    _releaseDate = s.releaseDate ??
        (s.year != null ? DateTime(s.year!, 1, 1) : null);
    _releaseDateController =
        TextEditingController(text: _formatDate(_releaseDate));

    _artworkPath = s.artworkPath;

    _loadTags();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    _albumController.dispose();
    _releaseDateController.dispose();
    _descriptionController.dispose();
    _lyricsController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime? d) {
    if (d == null) return '';
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd.$mm.${d.year}';
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ============================================================
  // ТЕГИ
  // ============================================================

  Future<void> _loadTags() async {
    final songId = widget.song.id;
    if (songId == null) {
      if (mounted) setState(() => _tagsLoading = false);
      return;
    }
    try {
      final all = await MyDatabase.instance.readAllTags();
      final mine = await MyDatabase.instance.getTagsForSong(songId);
      if (!mounted) return;
      setState(() {
        _allTags = all;
        _songTags = mine;
        _tagsLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _tagsLoading = false);
      }
    }
  }

  Future<void> _addTagByName(String rawName) async {
    final name = rawName.trim();
    final songId = widget.song.id;
    if (name.isEmpty || songId == null) return;

    // Ищем существующий тег (case-insensitive, как в БД через COLLATE NOCASE).
    Tag? existing;
    for (final t in _allTags) {
      if (t.name.toLowerCase() == name.toLowerCase()) {
        existing = t;
        break;
      }
    }

    if (existing == null) {
      try {
        existing = await MyDatabase.instance.createTag(Tag(
          name: name,
          createdAt: DateTime.now(),
        ));
      } catch (e) {
        // Возможно, гонка: тег уже создан в параллель.
        try {
          final all = await MyDatabase.instance.readAllTags();
          for (final t in all) {
            if (t.name.toLowerCase() == name.toLowerCase()) {
              existing = t;
              break;
            }
          }
        } catch (_) {}
        if (existing == null) {
          _snack('Не удалось создать тег: $e');
          return;
        }
      }
    }

    try {
      await MyDatabase.instance.addTagToSong(songId, existing!.id!);
      _tagController.clear();
      await _loadTags();
    } catch (e) {
      _snack('Не удалось добавить тег: $e');
    }
  }

  Future<void> _removeTag(Tag tag) async {
    final songId = widget.song.id;
    if (tag.id == null || songId == null) return;
    try {
      await MyDatabase.instance.removeTagFromSong(songId, tag.id!);
      await _loadTags();
    } catch (e) {
      _snack('Не удалось убрать тег: $e');
    }
  }

  Future<void> _toggleExistingTag(Tag tag) async {
    final songId = widget.song.id;
    if (tag.id == null || songId == null) return;
    final already = _songTags.any((t) => t.id == tag.id);
    if (already) {
      await _removeTag(tag);
    } else {
      try {
        await MyDatabase.instance.addTagToSong(songId, tag.id!);
        await _loadTags();
      } catch (e) {
        _snack('Не удалось добавить тег: $e');
      }
    }
  }

  // ============================================================
  // ОБЛОЖКА
  // ============================================================

  Future<void> _showArtworkOptions() async {
    final hasArtwork = _artworkPath != null && _artworkPath!.isNotEmpty;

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
                'Обложка',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Выбрать из галереи'),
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

    final songId = widget.song.id ?? 0;
    final newPath = await _copyArtworkToAppDir(srcPath, songId);
    if (newPath == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось сохранить обложку')),
      );
      return;
    }

    await _deleteIfManaged(_artworkPath);

    if (!mounted) return;
    setState(() => _artworkPath = newPath);
  }

  Future<void> _removeArtwork() async {
    await _deleteIfManaged(_artworkPath);
    if (!mounted) return;
    setState(() => _artworkPath = null);
  }

  Future<String?> _copyArtworkToAppDir(
    String sourcePath,
    int songId,
  ) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final dir = Directory('${appDir.path}/artwork');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final ext = path.extension(sourcePath);
      final unique = DateTime.now().millisecondsSinceEpoch;
      final dest = File('${dir.path}/song_${songId}_$unique$ext');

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
      final artworkDir = '${appDir.path}/artwork';
      if (!artworkPath.startsWith(artworkDir)) return;
      final f = File(artworkPath);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {
      // Удаление файла — не критично.
    }
  }

  // ============================================================
  // ДАТА РЕЛИЗА
  // ============================================================

  Future<void> _pickReleaseDate() async {
    final now = DateTime.now();
    final base = _releaseDate ?? DateTime(now.year);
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
  // СОХРАНЕНИЕ
  // ============================================================

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Название не может быть пустым')),
      );
      return;
    }

    final author = _authorController.text.trim();
    final album = _albumController.text.trim();
    final description = _descriptionController.text.trim();
    final lyrics = _lyricsController.text.trim();

    setState(() => _isSaving = true);

    try {
      // ВАЖНО: сохраняем albumId, lyrics, trackNumber — иначе update()
      // (который передаёт весь toJson()) сотрёт эти поля. year
      // синхронизируем с releaseDate для обратной совместимости.
      final updated = Song(
        id: widget.song.id,
        path: widget.song.path,
        title: title,
        author: author.isEmpty ? 'Неизвестный исполнитель' : author,
        album: album.isEmpty ? 'Неизвестный альбом' : album,
        discription: description,
        addTime: widget.song.addTime,
        artworkPath: _artworkPath,
        year: _releaseDate?.year,
        lyrics: lyrics.isEmpty ? null : lyrics,
        releaseDate: _releaseDate,
        albumId: widget.song.albumId,
        trackNumber: widget.song.trackNumber,
      );

      await MyDatabase.instance.update(updated);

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
  // UI
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Редактирование трека'),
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
      // bottom: true — добавляет нижний системный инсет (навбар/жест-бар
      // Android), чтобы последний блок (путь к файлу) не уезжал под
      // системные кнопки. При открытой клавиатуре MediaQuery.padding.bottom
      // = 0 (его «съедает» клавиатура), а Scaffold сам уменьшает body,
      // поэтому двойного отступа не будет.
      body: SafeArea(
        top: false,
        bottom: true,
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
                    const SizedBox(height: 16),

                    // === Обложка ===
                    Center(
                      child: GestureDetector(
                        onTap: _showArtworkOptions,
                        child: Stack(
                          children: [
                            SongArtwork(
                              artworkPath: _artworkPath,
                              size: 180,
                              borderRadius: 12,
                              fallbackIcon:
                                  Icons.add_photo_alternate_outlined,
                            ),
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

                    const SizedBox(height: 24),

                    // === Форма ===
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _titleController,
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
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Автор',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _albumController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Альбом',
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
                            maxLines: 4,
                            textCapitalization:
                                TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              labelText: 'Описание',
                              hintText: 'Необязательно',
                              border: OutlineInputBorder(),
                              alignLabelWithHint: true,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // === Текст песни ===
                          TextField(
                            controller: _lyricsController,
                            minLines: 4,
                            maxLines: 10,
                            textCapitalization:
                                TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              labelText: 'Текст песни',
                              hintText: 'Необязательно',
                              border: OutlineInputBorder(),
                              alignLabelWithHint: true,
                            ),
                          ),

                          const SizedBox(height: 20),

                          // === Теги ===
                          _buildTagsSection(colorScheme, textTheme),
                        ],
                      ),
                    ),

                    // === Путь к файлу ===
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.folder_outlined,
                            size: 16,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              widget.song.path,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTagsSection(
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    // У нового трека (без id) теги привязать не к чему — не показываем.
    if (widget.song.id == null) {
      return const SizedBox.shrink();
    }

    if (_tagsLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    final selectedIds =
        _songTags.map((t) => t.id).whereType<int>().toSet();
    final available = _allTags
        .where((t) => t.id != null && !selectedIds.contains(t.id))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Теги',
          style: textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),

        if (_songTags.isEmpty)
          Text(
            'Тегов пока нет',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _songTags
                .map(
                  (tag) => InputChip(
                    label: Text(tag.name),
                    onDeleted: () => _removeTag(tag),
                    deleteIcon: const Icon(Icons.close, size: 16),
                  ),
                )
                .toList(),
          ),

        const SizedBox(height: 12),

        TextField(
          controller: _tagController,
          decoration: const InputDecoration(
            labelText: 'Добавить тег',
            hintText: 'Например: rock',
            prefixIcon: Icon(Icons.label_outline),
            border: OutlineInputBorder(),
          ),
          textInputAction: TextInputAction.done,
          onSubmitted: _addTagByName,
        ),

        if (available.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Существующие теги',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: available
                .map(
                  (tag) => ActionChip(
                    label: Text(tag.name),
                    avatar: const Icon(Icons.add, size: 16),
                    onPressed: () => _toggleExistingTag(tag),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}