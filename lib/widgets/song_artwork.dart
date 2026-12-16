import 'dart:io';
import 'package:flutter/material.dart';

/// Универсальный виджет обложки.
///
/// Если [artworkPath] == null или файл не читается — рисует заглушку.
/// Иначе показывает картинку из файла с закруглением.
class SongArtwork extends StatelessWidget {
  final String? artworkPath;
  final double size;
  final double borderRadius;
  final IconData fallbackIcon;

  const SongArtwork({
    super.key,
    required this.artworkPath,
    this.size = 48,
    this.borderRadius = 4,
    this.fallbackIcon = Icons.music_note,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
  final path = artworkPath;
  if (path == null || path.isEmpty) {
    return _placeholder();
  }

  final f = File(path);
  final exists = f.existsSync();
  final size = exists ? f.lengthSync() : -1;

  if (!exists) return _placeholder();

  return Image.file(
    File(path),
    fit: BoxFit.cover,
    errorBuilder: (_, error, stack) {
      return _placeholder();
    },
  );
}

  Widget _placeholder() {
    return Container(
      color: Colors.black,
      child: Icon(
        fallbackIcon,
        color: Colors.white.withValues(alpha: 0.3),
        size: size * 0.5,
      ),
    );
  }
}