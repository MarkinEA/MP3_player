import 'package:flutter/material.dart';
import 'package:flutter_miniplayer/flutter_miniplayer.dart';
import 'package:mp3_player/models/song.dart';
import 'music_info.dart';
import 'player.dart';
import 'widgets/marquee_title.dart';
import 'widgets/song_artwork.dart';

/// Мини-плеер + разворачивающийся на весь экран MusicInfoPage.
///
/// Поведение системной кнопки «Назад»:
///  • если плеер развёрнут (виден MusicInfoPage) — сворачиваем
///    обратно в MiniPlayerBar, приложение не закрывается;
///  • если плеер свёрнут — стандартное поведение (выход из
///    приложения, музыка продолжает играть через уведомление).
class MiniPlayerHost extends StatefulWidget {
  final PlayerService playerService;

  const MiniPlayerHost({super.key, required this.playerService});

  @override
  State<MiniPlayerHost> createState() => _MiniPlayerHostState();
}

class _MiniPlayerHostState extends State<MiniPlayerHost> {
  final MiniplayerController _miniplayerController = MiniplayerController();

  /// Порог, при котором считаем плеер «развёрнутым». Совпадает с
  /// порогом в builder: при `percentage < 0.15` показывается
  /// MiniPlayerBar, иначе — MusicInfoPage.
  static const double _expandedThreshold = 0.15;

  static const double _minPlayerHeight = 72.0;

  @override
  void dispose() {
    _miniplayerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: widget.playerService.currentTrackRevision,
      builder: (context, _, __) {
        final track = widget.playerService.currentTrack;
        if (track == null) return const SizedBox.shrink();

        return StreamBuilder<bool>(
          stream: widget.playerService.playingStream,
          initialData: widget.playerService.isPlaying,
          builder: (context, snapshot) {
            final isPlaying = snapshot.data ?? false;
            final maxHeight = MediaQuery.of(context).size.height;

            return SafeArea(
              top: true,
              bottom: true,
              left: false,
              right: false,
              child: RepaintBoundary(
                child: Miniplayer(
                  controller: _miniplayerController,
                  minHeight: _minPlayerHeight,
                  maxHeight: maxHeight,
                  onDismiss: () {
                    // Свайп вниз ниже minHeight = закрыть плеер
                    // и остановить воспроизведение.
                    widget.playerService.stopAndClear();
                  },
                  builder: (height, percentage) {
                    // ВАЖНО: isExpanded берём из `percentage`, который
                    // Miniplayer сам передаёт в каждом кадре. Раньше
                    // вычисляли из controller.value.height — а он не
                    // синхронизирован с реальной высотой во время
                    // animateToHeight и программного раскрытия.
                    // Из-за этого canPop оставался true при визуально
                    // развёрнутом плеере, и «назад» уходил в Activity.
                    final isExpanded = percentage >= _expandedThreshold;

                    return PopScope(
                      canPop: !isExpanded,
                      onPopInvokedWithResult: (didPop, _) {
                        if (didPop) return;
                        // Пришёл «назад» при развёрнутом плеере —
                        // плавно сворачиваем до мини-бара.
                        _miniplayerController.animateToHeight(
                          state: PanelState.MIN,
                        );
                      },
                      child: isExpanded
                          ? MusicInfoPage(
                              playerService: widget.playerService,
                            )
                          : MiniPlayerBar(
                              playerService: widget.playerService,
                              isPlaying: isPlaying,
                              track: track,
                            ),
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Компактная панель мини-плеера.
class MiniPlayerBar extends StatelessWidget {
  final PlayerService playerService;
  final bool isPlaying;
  final Song track;

  const MiniPlayerBar({
    super.key,
    required this.playerService,
    required this.isPlaying,
    required this.track,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: SizedBox(
        height: 72,
        child: Row(
          children: <Widget>[
            const SizedBox(width: 12),

            SongArtwork(
              artworkPath: track.artworkPath,
              size: 48,
              borderRadius: 6,
            ),

            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  MarqueeTitle(
                    text: track.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    track.author ?? 'Неизвестный исполнитель',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                isPlaying ? Icons.pause : Icons.play_arrow,
                size: 32,
              ),
              onPressed: playerService.playPause,
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 24),
              onPressed: () {
                playerService.stopAndClear();
              },
            ),
            const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}