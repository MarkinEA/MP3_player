import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:mp3_player/models/artist.dart';
import 'database.dart';
import 'widgets/song_artwork.dart';

/// Редактирование метаданных исполнителя/группы.
///
/// Состав треков/альбомов здесь не меняется — только
/// «паспортные» данные: имя, тип, дата, описание, аватар.
class ArtistEditPage extends StatefulWidget {
  final Artist artist;

  const ArtistEditPage({super.key, required this.artist});

  @override
  State<ArtistEditPage> createState() => _ArtistEditPageState();
}

class _ArtistEditPageState extends State<ArtistEditPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _creationDateController;

  DateTime? _creationDate;
  String? _imagePath;

  /// 'person' | 'group' | null (не указано).
  String? _type;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.artist.name);
    _descriptionController =
        TextEditingController(text: widget.artist.description ?? '');
    _creationDate = widget.artist.creationDate;
    _creationDateController =
        TextEditingController(text: _formatDate(_creationDate));
    _imagePath = widget.artist.imagePath;
    _type = widget.artist.type;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _creationDateController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime? d) {
    if (d == null) return '';
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd.$mm.${d.year}';
  }

  String _dateLabel() {
    switch (_type) {
      case 'group':
        return 'Дата основания';
      case 'person':
        return 'Дата рождения';
      default:
        return 'Дата основания / рождения';
    }
  }

  Future<void> _pickCreationDate() async {
    final now = DateTime.now();
    final base = _creationDate ?? DateTime(now.year);
    final initial = base.isAfter(now) ? now : base;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1800),
      lastDate: now,
      helpText: _dateLabel(),
      cancelText: 'Отмена',
      confirmText: 'ОК',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _creationDate = picked;
      _creationDateController.text = _formatDate(picked);
    });
  }

  void _clearCreationDate() {
    setState(() {
      _creationDate = null;
      _creationDateController.text = '';
    });
  }

  // ============================================================
  // АВАТАР
  // ============================================================

  Future<void> _showImageOptions() async {
    final hasImage = _imagePath != null && _imagePath!.isNotEmpty;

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
                'Фото исполнителя',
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
                hasImage ? 'Заменить фото' : 'Выбрать из галереи',
              ),
              onTap: () => Navigator.pop(context, 'pick'),
            ),
            if (hasImage)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Удалить фото'),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (!mounted || action == null) return;
    if (action == 'pick') {
      await _pickImageFromGallery();
    } else if (action == 'remove') {
      await _removeImage();
    }
  }

  Future<void> _pickImageFromGallery() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: false,
    );

    if (result == null || result.files.isEmpty) return;
    final srcPath = result.files.single.path;
    if (srcPath == null) return;

    final newPath = await _copyImageToAppDir(srcPath);
    if (newPath == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось сохранить фото')),
      );
      return;
    }

    await _deleteIfManaged(_imagePath);
    if (!mounted) return;
    setState(() => _imagePath = newPath);
  }

  Future<void> _removeImage() async {
    await _deleteIfManaged(_imagePath);
    if (!mounted) return;
    setState(() => _imagePath = null);
  }

  Future<String?> _copyImageToAppDir(String sourcePath) async {
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final dir = Directory('${appDir.path}/artist_artwork');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      final ext = path.extension(sourcePath);
      final unique = DateTime.now().millisecondsSinceEpoch;
      final dest = File('${dir.path}/ar_$unique$ext');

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
      final artworkDir = '${appDir.path}/artist_artwork';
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
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Имя не может быть пустым')),
      );
      return;
    }

    if (widget.artist.id == null) return;

    setState(() => _isSaving = true);

    try {
      final updated = Artist(
        id: widget.artist.id,
        name: name,
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        imagePath: _imagePath,
        type: _type,
        creationDate: _creationDate,
        createdAt: widget.artist.createdAt,
      );

      await MyDatabase.instance.updateArtist(updated);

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
        title: const Text('Редактирование исполнителя'),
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
                    const SizedBox(height: 16),
                    Center(
                      child: GestureDetector(
                        onTap: _showImageOptions,
                        child: Stack(
                          children: [
                            SongArtwork(
                              artworkPath: _imagePath,
                              size: 180,
                              borderRadius: 90,
                              fallbackIcon: Icons.person,
                            ),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color:
                                      Colors.black.withValues(alpha: 0.55),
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
                          'Нажмите на фото, чтобы изменить',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _nameController,
                            textCapitalization:
                                TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Имя',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // === Тип ===
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('Не указано'),
                                selected: _type == null,
                                onSelected: (_) =>
                                    setState(() => _type = null),
                              ),
                              ChoiceChip(
                                label: const Text('Исполнитель'),
                                selected: _type == 'person',
                                onSelected: (_) =>
                                    setState(() => _type = 'person'),
                              ),
                              ChoiceChip(
                                label: const Text('Группа'),
                                selected: _type == 'group',
                                onSelected: (_) =>
                                    setState(() => _type = 'group'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // === Дата ===
                          TextField(
                            controller: _creationDateController,
                            readOnly: true,
                            onTap: _pickCreationDate,
                            decoration: InputDecoration(
                              labelText: _dateLabel(),
                              hintText: 'Необязательно',
                              border: const OutlineInputBorder(),
                              suffixIcon: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_creationDate != null)
                                    IconButton(
                                      icon: const Icon(Icons.clear),
                                      tooltip: 'Очистить',
                                      onPressed: _clearCreationDate,
                                    ),
                                  IconButton(
                                    icon: const Icon(
                                        Icons.calendar_today),
                                    tooltip: 'Выбрать дату',
                                    onPressed: _pickCreationDate,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          TextField(
                            controller: _descriptionController,
                            maxLines: 5,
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