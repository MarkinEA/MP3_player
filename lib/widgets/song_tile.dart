import 'package:flutter/material.dart';
import 'package:mp3_player/models/song.dart';
import 'song_artwork.dart';
import 'now_playing_overlay.dart';

/// Универсальный элемент списка треков.
///
/// Отвечает только за визуал: обложку, надпись, кнопку «ещё»,
/// выделение активного трека и оверлей на обложке. Поведение
/// по тапу задаётся снаружи через [onTap].
class SongTile extends StatelessWidget {
  final Song song;

  /// Активный трек (совпадает с `playerService.currentTrack?.id`).
  final bool isCurrent;

  /// Играет ли активный трек прямо сейчас.
  /// Имеет смысл только при [isCurrent] == true.
  final bool isPlaying;

  /// Готовая строка подзаголовка. Если null — subtitle не выводится.
  final String? subtitle;

  final VoidCallback onTap;

  /// Callback кнопки «ещё». Если null — кнопка не показывается.
  final VoidCallback? onMore;

  /// Обернуть в [Card] (используется в LibraryPage).
  final bool useCard;

  final EdgeInsetsGeometry? contentPadding;

  /// Полностью переопределить trailing (вместо кнопки «ещё»).
  final Widget? trailing;

  const SongTile({
    super.key,
    required this.song,
    required this.isCurrent,
    required this.isPlaying,
    this.subtitle,
    required this.onTap,
    this.onMore,
    this.useCard = false,
    this.contentPadding,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final titleColor = isCurrent ? colorScheme.primary : null;
    final titleWeight =
        isCurrent ? FontWeight.w600 : FontWeight.w500;

    final tile = ListTile(
      contentPadding: contentPadding,
      leading: SizedBox(
        width: 48,
        height: 48,
        child: Stack(
          children: [
            SongArtwork(
              artworkPath: song.artworkPath,
              size: 48,
              borderRadius: 6,
            ),
            if (isCurrent)
              NowPlayingOverlay(
                size: 48,
                borderRadius: 6,
                isPlaying: isPlaying,
              ),
          ],
        ),
      ),
      title: Text(
        song.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: textTheme.bodyLarge?.copyWith(
          fontWeight: titleWeight,
          color: titleColor,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: trailing ??
          (onMore != null
              ? IconButton(
                  icon: const Icon(Icons.more_vert),
                  tooltip: 'Ещё',
                  onPressed: onMore,
                )
              : null),
      onTap: onTap,
    );

    if (useCard) {
      return Card(child: tile);
    }
    return tile;
  }
}