import 'dart:io';
import 'package:flutter/material.dart';
import 'package:mp3_player/models/playlist.dart';
import '../database.dart';

/// Обложка плейлиста.
///
/// Логика:
///  • Если у плейлиста задан [Playlist.imagePath] — показываем его.
///  • Иначе — берём до 4 **уникальных** обложек треков в порядке
///    первого появления в плейлисте:
///      – если уникальная обложка одна — рисуем её во весь размер;
///      – если 2–4 — сетка 2×2, пустые ячейки — чёрные плейсхолдеры;
///      – если ни одной — один чёрный плейсхолдер с нотой.
///
/// Виджет сам следит за изменениями [widget.playlist] и перезагружает
/// данные при подмене объекта — это нужно после редактирования состава
/// плейлиста, когда родитель возвращает свежий экземпляр из БД.
class PlaylistArtwork extends StatefulWidget {
  final Playlist playlist;
  final double size;
  final double borderRadius;

  const PlaylistArtwork({
    super.key,
    required this.playlist,
    this.size = 56,
    this.borderRadius = 4,
  });

  @override
  State<PlaylistArtwork> createState() => _PlaylistArtworkState();
}

class _PlaylistArtworkState extends State<PlaylistArtwork> {
  /// Уникальные пути к обложкам треков (0–4 шт).
  List<String> _artworkPaths = const [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PlaylistArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Если родитель передал другой объект Playlist (например, после
    // возврата со страницы редактирования) — перечитываем обложки.
    // Сравниваем по identity, потому что Playlist не переопределяет ==.
    if (!identical(oldWidget.playlist, widget.playlist)) {
      _artworkPaths = const [];
      _loaded = false;
      _load();
    }
  }

  Future<void> _load() async {
    // Своя обложка — обложки треков не нужны.
    final imagePath = widget.playlist.imagePath;
    if (imagePath != null && imagePath.isNotEmpty) {
      if (mounted) setState(() => _loaded = true);
      return;
    }

    final id = widget.playlist.id;
    if (id == null) {
      if (mounted) setState(() => _loaded = true);
      return;
    }

    final paths =
        await MyDatabase.instance.getDistinctArtworkPaths(id, 4);

    if (!mounted) return;
    setState(() {
      _artworkPaths = paths;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    // Приоритет — пользовательская обложка плейлиста.
    final imagePath = widget.playlist.imagePath;
    if (imagePath != null && imagePath.isNotEmpty) {
      return _imageFile(imagePath);
    }
    return _buildFallback();
  }

  Widget _buildFallback() {
    if (!_loaded || _artworkPaths.isEmpty) return _placeholder();

    // Одна уникальная обложка — во весь размер.
    if (_artworkPaths.length == 1) {
      return _imageFile(_artworkPaths.first);
    }

    // 2–4 уникальных обложек — сетка 2×2.
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(child: _cell(0)),
              Expanded(child: _cell(1)),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(child: _cell(2)),
              Expanded(child: _cell(3)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cell(int index) {
    if (index >= _artworkPaths.length) return _placeholder();
    return _imageFile(_artworkPaths[index]);
  }

  Widget _imageFile(String path) {
    return Image.file(
      File(path),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _placeholder(),
    );
  }

  Widget _placeholder() {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note,
        color: Colors.white.withValues(alpha: 0.15),
        size: widget.size * 0.22,
      ),
    );
  }
}