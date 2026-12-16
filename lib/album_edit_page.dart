import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:mp3_player/models/album.dart';
import 'package:mp3_player/models/artist.dart';
import 'database.dart';
import 'widgets/song_artwork.dart';

/// Редактирование метаданных альбома.
///
/// Состав треков здесь не меняется — только метаданные и привязка
/// артистов.
class AlbumEditPage extends StatefulWidget {
  final Album album;

  const AlbumEditPage({super.key, required this.album});

  @override
  State<AlbumEditPage> createState() => _AlbumEditPageState();
}

class _AlbumEditPageState extends State<AlbumEditPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _releaseDateController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _artistsController;

  DateTime? _releaseDate;
  String? _artworkPath;
  bool _isSaving = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.album.title);
    _releaseDate = widget.album.releaseDate;
    _releaseDateController =
        TextEditingController(text: _formatDate(_releaseDate));
    _descriptionController =
        TextEditingController(text: widget.album.description ?? '');
    _artistsController = TextEditingController();
    _artworkPath = widget.album.artworkPath;
    _loadArtists();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _releaseDateController.dispose();
    _descriptionController.dispose();
    _artistsController.dispose();
    super.dispose();
  }

  Future<void> _loadArtists() async {
    if (widget.album.id == null) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      return;
    }
    final artists =
        await MyDatabase.instance.getArtistsForAlbum(widget.album.id!);
    if (!mounted) return;
    setState(() {
      _artistsController.text = artists.map((a) => a.name).join(', ');
      _isLoading = false;
    });
  }

  String _formatDate(DateTime? d) {
    if (d == null) return '';
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd.$mm.${d.year}';
  }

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
                'Обложка альбома',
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
                  'Альбом вернётся к обложке первого трека',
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

    await _deleteIfManaged(_artworkPath);
    if (!mounted) return;
    setState(() => _artworkPath = newPath);
  }

  Future<void> _removeArtwork() async {
    await _deleteIfManaged(_artworkPath);
    if (!mounted) return;
    setState(() => _artworkPath = null);
  }

  Future<String?> _copyArtworkToAppDir(String sourcePath) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final dir = Directory('${appDir.path}/album_artwork');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final ext = path.extension(sourcePath);
      final unique = DateTime.now().millisecondsSinceEpoch;
      final dest = File('${dir.path}/al_$unique$ext');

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
      final artworkDir = '${appDir.path}/album_artwork';
      if (!artworkPath.startsWith(artworkDir)) return;
      final f = File(artworkPath);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {
      // Игнорируем.
    }
  }

  // ============================================================
  // СОХРАНЕНИЕ
  // ============================================================

  Future<void> _save() async {
    final albumId = widget.album.id;
    if (albumId == null) return;

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Название не может быть пустым')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final updated = Album(
        id: albumId,
        title: title,
        releaseDate: _releaseDate,
        artworkPath: _artworkPath,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        createdAt: widget.album.createdAt,
      );

      await MyDatabase.instance.updateAlbum(updated);

      // Синхронизация артистов: удаляем старые связи, создаём новые
      // (или переиспользуем существующих artists с таким же именем).
      final desiredNames = _artistsController.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet();

      final currentArtists =
          await MyDatabase.instance.getArtistsForAlbum(albumId);
      for (final a in currentArtists) {
        if (a.id == null) continue;
        await MyDatabase.instance.removeArtistFromAlbum(albumId, a.id!);
      }

      final allArtists = await MyDatabase.instance.readAllArtists();
      int position = 0;
      for (final name in desiredNames) {
        Artist? found;
        for (final a in allArtists) {
          if (a.name.toLowerCase() == name.toLowerCase()) {
            found = a;
            break;
          }
        }
        found ??= await MyDatabase.instance.createArtist(
          Artist(
            name: name,
            createdAt: DateTime.now(),
          ),
        );
        if (found.id != null) {
          await MyDatabase.instance.addArtistToAlbum(
            albumId,
            found.id!,
            position: position++,
          );
        }
      }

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
        title: const Text('Редактирование альбома'),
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
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : LayoutBuilder(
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
                          const SizedBox(height: 16),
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
                                      padding:
                                          const EdgeInsets.all(6),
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
                          Padding(
                            padding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.stretch,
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
                                  controller: _artistsController,
                                  textCapitalization:
                                      TextCapitalization.words,
                                  decoration: const InputDecoration(
                                    labelText: 'Артисты',
                                    hintText:
                                        'Через запятую, например: RHCP, John Frusciante',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _releaseDateController,
                                  readOnly: true,
                                  onTap: _pickReleaseDate,
                                  decoration: InputDecoration(
                                    labelText: 'Дата релиза',
                                    hintText: 'Необязательно',
                                    border:
                                        const OutlineInputBorder(),
                                    suffixIcon: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_releaseDate != null)
                                          IconButton(
                                            icon: const Icon(
                                                Icons.clear),
                                            tooltip: 'Очистить',
                                            onPressed:
                                                _clearReleaseDate,
                                          ),
                                        IconButton(
                                          icon: const Icon(
                                              Icons.calendar_today),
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
}