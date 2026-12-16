import 'dart:async';

import 'package:audio_output_device_check/audio_output_device_check.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mp3_player/models/playlist.dart';
import 'package:mp3_player/models/song.dart';
import 'database.dart';
import 'player.dart';
import 'playlist_picker_page.dart';
import 'song_edit_page.dart';
import 'artist_navigation.dart';
import 'widgets/marquee_title.dart';
import 'widgets/song_artwork.dart';
import 'widgets/song_tile.dart';

class MusicInfoPage extends StatefulWidget {
  final PlayerService playerService;

  const MusicInfoPage({super.key, required this.playerService});

  @override
  State<MusicInfoPage> createState() => _MusicInfoState();
}

class _MusicInfoState extends State<MusicInfoPage> {
  late final StreamSubscription<Duration?> _positionSubscription;
  late final StreamSubscription<Duration?> _durationSubscription;

  Duration position = Duration.zero;
  Duration duration = Duration.zero;

  final AudioOutputDeviceCheck _audioDeviceCheck = AudioOutputDeviceCheck(
    autoRequestBluetoothPermission: true,
  );
  StreamSubscription<AudioDeviceInfo>? _deviceSubscription;
  AudioDeviceInfo? _currentDevice;
  String? _deviceError;

  @override
  void initState() {
    super.initState();

    _positionSubscription = widget.playerService.positionStream.listen((p) {
      if (mounted) setState(() => position = p);
    });

    _durationSubscription = widget.playerService.durationStream.listen((d) {
      if (mounted) setState(() => duration = d ?? Duration.zero);
    });

    _listenToAudioDevice();
  }

  void _listenToAudioDevice() {
    _deviceSubscription = _audioDeviceCheck.deviceStream.listen(
      (device) {
        if (!mounted) return;
        setState(() {
          _currentDevice = device;
          _deviceError = null;
        });
      },
      onError: (error) {
        if (!mounted) return;
        setState(() {
          _deviceError = error.toString();
        });
      },
    );
  }

  @override
  void dispose() {
    _positionSubscription.cancel();
    _durationSubscription.cancel();
    _deviceSubscription?.cancel();
    super.dispose();
  }

  // ============================================================
  // ВСПОМОГАТЕЛЬНЫЕ ФОРМАТТЕРЫ
  // ============================================================

  String _buildPlayingOnLabel() {
    if (_deviceError != null) {
      return 'ИГРАЕТ НА УСТРОЙСТВЕ';
    }
    final device = _currentDevice;
    if (device == null) {
      return 'ИГРАЕТ НА УСТРОЙСТВЕ';
    }

    switch (device.type) {
      case AudioDeviceType.bluetooth:
        return 'ИГРАЕТ НА «${device.name}»';
      case AudioDeviceType.wired:
        return 'ИГРАЕТ В НАУШНИКАХ';
      case AudioDeviceType.speaker:
        return 'ИГРАЕТ НА ДИНАМИКЕ';
      case AudioDeviceType.unknown:
        return 'ИГРАЕТ НА «${device.name}»';
    }
  }

  String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  ButtonStyle _toggleButtonStyle(ColorScheme colorScheme, bool enabled) {
    return IconButton.styleFrom(
      backgroundColor: enabled
          ? colorScheme.primary.withValues(alpha: 0.12)
          : Colors.transparent,
      shape: const CircleBorder(),
    );
  }

  // ============================================================
  // NOW PLAYING PANEL (полноэкранная шторка: Очередь / Текст)
  // ============================================================

  void _showNowPlayingPanel({int initialTab = 0}) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        return FractionallySizedBox(
          heightFactor: 1.0,
          child: _NowPlayingSheet(
            playerService: widget.playerService,
            initialTab: initialTab,
          ),
        );
      },
    );
  }

  // ============================================================
  // МЕНЮ «ТРИ ТОЧКИ»
  // ============================================================

  Future<void> _showTrackOptions() async {
    final track = widget.playerService.currentTrack;
    if (track == null) return;

    final hasSongId = track.id != null;
    final inPlaylist = widget.playerService.sourcePlaylistId != null;

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Row(
                  children: [
                    SongArtwork(
                      artworkPath: track.artworkPath,
                      size: 48,
                      borderRadius: 6,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            track.author ?? 'Неизвестный исполнитель',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Редактировать'),
                enabled: hasSongId,
                onTap: hasSongId
                    ? () => Navigator.pop(context, 'edit')
                    : null,
              ),
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Перейти к исполнителю'),
                onTap: () => Navigator.pop(context, 'go_to_artist'),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.queue_play_next),
                title: const Text('Играть следующим'),
                enabled: hasSongId,
                onTap: hasSongId
                    ? () => Navigator.pop(context, 'play_next')
                    : null,
              ),
              ListTile(
                leading: const Icon(Icons.add_to_queue),
                title: const Text('Добавить в очередь'),
                enabled: hasSongId,
                onTap: hasSongId
                    ? () => Navigator.pop(context, 'add_to_queue')
                    : null,
              ),
              ListTile(
                leading: const Icon(Icons.playlist_add),
                title: const Text('Добавить в плейлист'),
                enabled: hasSongId,
                onTap: hasSongId
                    ? () => Navigator.pop(context, 'add_to_playlist')
                    : null,
              ),
              if (inPlaylist) ...[
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.playlist_remove,
                    color: colorScheme.error,
                  ),
                  title: Text(
                    'Удалить из плейлиста',
                    style: TextStyle(color: colorScheme.error),
                  ),
                  onTap: () => Navigator.pop(context, 'remove_from_playlist'),
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (!mounted || action == null) return;

    switch (action) {
      case 'edit':
        await _openEditTrack(track);
        break;
      case 'go_to_artist':
        if (mounted) {
          await openArtistForSong(
            context: context,
            playerService: widget.playerService,
            song: track,
          );
        }
        break;
      case 'play_next':
        await _playNext(track);
        break;
      case 'add_to_queue':
        await _addToQueue(track);
        break;
      case 'add_to_playlist':
        await _addToPlaylist(track);
        break;
      case 'remove_from_playlist':
        await _removeFromPlaylist(track);
        break;
    }
  }

  Future<void> _openEditTrack(Song track) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SongEditPage(song: track),
      ),
    );

    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Изменения вступят в силу после смены трека',
          ),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _playNext(Song track) async {
    await widget.playerService.playNext([track]);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('«${track.title}» будет воспроизведён следующим'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _addToQueue(Song track) async {
    await widget.playerService.addToQueue([track]);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('«${track.title}» добавлен в очередь'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _addToPlaylist(Song track) async {
    if (track.id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Этот трек не из библиотеки — сначала добавьте его в «Мою музыку»',
          ),
        ),
      );
      return;
    }

    final result = await Navigator.of(context).push<Playlist>(
      MaterialPageRoute(
        builder: (_) => PlaylistPickerPage(songToAdd: track),
      ),
    );

    if (result == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('«${track.title}» добавлен в «${result.name}»'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _removeFromPlaylist(Song track) async {
    final playlistId = widget.playerService.sourcePlaylistId;
    if (playlistId == null || track.id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: const Text('Удалить из плейлиста?'),
          content: Text(
            'Трек «${track.title}» будет удалён из плейлиста. '
            'Сама песня останется в библиотеке.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
              ),
              child: const Text('Удалить'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await MyDatabase.instance.removeSongFromPlaylistBySong(
        playlistId,
        track.id!,
      );
      await widget.playerService.removeSongFromCurrentPlaylist(track);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('«${track.title}» удалён из плейлиста'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка удаления: $e')),
      );
    }
  }

  void _showPlaceholder(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: true,
      bottom: true,
      child: ValueListenableBuilder<int>(
        valueListenable: widget.playerService.currentTrackRevision,
        builder: (context, _, __) {
          final track = widget.playerService.currentTrack;
          final colorScheme = Theme.of(context).colorScheme;
          final textTheme = Theme.of(context).textTheme;

          final timeLabelStyle = textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          );

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 20),
                        child: Column(
                          children: [
                            Text(
                              _buildPlayingOnLabel(),
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                letterSpacing: 0.6,
                              ),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            ValueListenableBuilder<String?>(
                              valueListenable:
                                  widget.playerService.sourceLabelNotifier,
                              builder: (context, sourceLabel, _) {
                                return Text(
                                  sourceLabel ?? 'МОЯ МУЗЫКА',
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      AspectRatio(
                        aspectRatio: 1,
                        child: SongArtwork(
                          artworkPath: track?.artworkPath,
                          size: MediaQuery.of(context).size.width,
                          borderRadius: 8,
                          fallbackIcon: Icons.music_note,
                        ),
                      ),
                      const SizedBox(height: 24),

                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                MarqueeTitle(
                                  text: track?.title ?? 'Название',
                                  style: textTheme.titleLarge,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  track?.author ?? 'Автор',
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.share_outlined),
                            onPressed: () {},
                            tooltip: 'Поделиться',
                          ),
                          IconButton(
                            icon: const Icon(Icons.more_vert),
                            onPressed:
                                track == null ? null : _showTrackOptions,
                            tooltip: 'Ещё',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed:
                              track?.id == null ? null : _addToPlaylistWithTrack,
                          style: OutlinedButton.styleFrom(
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text('Добавить в плейлист'),
                        ),
                      ),
                      const SizedBox(height: 20),

                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2,
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 5),
                          overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 12),
                          activeTrackColor: colorScheme.primary,
                          inactiveTrackColor:
                              colorScheme.primary.withValues(alpha: 0.2),
                          thumbColor: colorScheme.primary,
                        ),
                        child: Slider(
                          min: 0.0,
                          max: duration.inSeconds
                              .toDouble()
                              .clamp(1, double.infinity),
                          value: position.inSeconds.toDouble().clamp(
                                0,
                                duration.inSeconds
                                    .toDouble()
                                    .clamp(1, double.infinity),
                              ),
                          onChanged: (value) {
                            widget.playerService
                                .seek(Duration(seconds: value.toInt()));
                          },
                        ),
                      ),

                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _formatDuration(position),
                              style: timeLabelStyle,
                            ),
                            Text(
                              _formatDuration(duration),
                              style: timeLabelStyle,
                            ),
                          ],
                        ),
                      ),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildShuffleButton(context),
                          IconButton(
                            iconSize: 36,
                            icon: const Icon(Icons.skip_previous),
                            tooltip: 'Предыдущий',
                            onPressed: widget.playerService.skipToPrevious,
                          ),
                          _buildPlayPauseButton(context),
                          IconButton(
                            iconSize: 36,
                            icon: const Icon(Icons.skip_next),
                            tooltip: 'Следующий',
                            onPressed: widget.playerService.skipToNext,
                          ),
                          _buildRepeatButton(context),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // === Нижняя панель: «Очередь» / «Текст» ===
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _BottomLink(
                      label: 'Очередь',
                      onTap: () => _showNowPlayingPanel(initialTab: 0),
                    ),
                    _BottomLink(
                      label: 'Текст',
                      onTap: () => _showNowPlayingPanel(initialTab: 1),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _addToPlaylistWithTrack() async {
    final track = widget.playerService.currentTrack;
    if (track == null) return;
    await _addToPlaylist(track);
  }

  Widget _buildShuffleButton(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return StreamBuilder<bool>(
      stream: widget.playerService.shuffleModeStream,
      initialData: widget.playerService.isShuffleEnabled,
      builder: (context, snapshot) {
        final enabled = snapshot.data ?? false;
        return IconButton(
          icon: const Icon(Icons.shuffle),
          color: enabled ? colorScheme.primary : colorScheme.onSurfaceVariant,
          style: _toggleButtonStyle(colorScheme, enabled),
          onPressed: () => widget.playerService.toggleShuffle(),
        );
      },
    );
  }

  Widget _buildRepeatButton(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return StreamBuilder<LoopMode>(
      stream: widget.playerService.loopModeStream,
      initialData: widget.playerService.loopMode,
      builder: (context, snapshot) {
        final mode = snapshot.data ?? LoopMode.off;
        final IconData icon;
        final Color color;
        switch (mode) {
          case LoopMode.off:
            icon = Icons.repeat;
            color = colorScheme.onSurfaceVariant;
            break;
          case LoopMode.all:
            icon = Icons.repeat;
            color = colorScheme.primary;
            break;
          case LoopMode.one:
            icon = Icons.repeat_one;
            color = colorScheme.primary;
            break;
        }
        return IconButton(
          icon: Icon(icon),
          color: color,
          style: _toggleButtonStyle(
            colorScheme,
            mode != LoopMode.off,
          ),
          onPressed: widget.playerService.cycleLoopMode,
        );
      },
    );
  }

  Widget _buildPlayPauseButton(BuildContext context) {
    return StreamBuilder<bool>(
      stream: widget.playerService.playingStream,
      initialData: widget.playerService.isPlaying,
      builder: (context, snapshot) {
        final isPlaying = snapshot.data ?? false;
        return IconButton(
          iconSize: 56,
          icon: Icon(
            isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
          ),
          onPressed: widget.playerService.playPause,
        );
      },
    );
  }
}

// ============================================================
// МАЛЕНЬКАЯ ТЕКСТОВАЯ КНОПКА-ССЫЛКА ДЛЯ НИЖНЕЙ ПАНЕЛИ
// ============================================================

class _BottomLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _BottomLink({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          label,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// ============================================================
// ПОЛНОЭКРАННАЯ ШТОРКА: ОЧЕРЕДЬ + ТЕКСТ (две вкладки, свайп)
// ============================================================

class _NowPlayingSheet extends StatefulWidget {
  final PlayerService playerService;
  final int initialTab;

  const _NowPlayingSheet({
    required this.playerService,
    this.initialTab = 0,
  });

  @override
  State<_NowPlayingSheet> createState() => _NowPlayingSheetState();
}

class _NowPlayingSheetState extends State<_NowPlayingSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // useSafeArea:true в showModalBottomSheet закрывает только
    // top/left/right. Bottom (навбар Android) остаётся открытым —
    // из-за этого последний элемент контента («Редактировать
    // текст» / последний трек в очереди) уезжает под системные
    // кнопки. Оборачиваем в SafeArea(top:false), чтобы добавить
    // нижний (и боковые) отступ, не дублируя верхний — его уже
    // дал useSafeArea + drag handle.
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Очередь'),
                Tab(text: 'Текст'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _QueueContent(playerService: widget.playerService),
                _LyricsContent(playerService: widget.playerService),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// ВКЛАДКА «ОЧЕРЕДЬ»
// ============================================================

class _QueueContent extends StatelessWidget {
  final PlayerService playerService;

  const _QueueContent({required this.playerService});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return StreamBuilder<bool>(
      stream: playerService.shuffleModeStream,
      initialData: playerService.isShuffleEnabled,
      builder: (context, shuffleSnapshot) {
        return ValueListenableBuilder<int>(
          valueListenable: playerService.currentTrackRevision,
          builder: (context, _, __) {
            final playlist = playerService.playlist;
            final order = playerService.playbackOrder;
            final currentIndex = playerService.currentIndex;

            if (playlist.isEmpty) {
              return Center(
                child: Text(
                  'Очередь пуста',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              );
            }

            return StreamBuilder<bool>(
              stream: playerService.playingStream,
              initialData: playerService.isPlaying,
              builder: (context, playingSnapshot) {
                final isPlaying = playingSnapshot.data ?? false;

                return Column(
                  children: [
                    // === Информационная строка: счётчик + shuffle ===
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Row(
                        children: [
                          if (shuffleSnapshot.data == true) ...[
                            Icon(
                              Icons.shuffle,
                              size: 16,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            '${playlist.length} '
                            '${_plural(playlist.length, "трек", "трека", "треков")}',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const Spacer(),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ReorderableListView.builder(
                        buildDefaultDragHandles: false,
                        itemCount: order.length,
                        onReorder: (oldPosition, newPosition) {
                          if (newPosition > oldPosition) {
                            newPosition -= 1;
                          }
                          playerService.reorderQueue(
                            oldPosition,
                            newPosition,
                          );
                        },
                        itemBuilder: (context, position) {
                          final songIndex = order[position];
                          if (songIndex < 0 ||
                              songIndex >= playlist.length) {
                            return SizedBox.shrink(
                              key: ValueKey('empty_$position'),
                            );
                          }
                          final song = playlist[songIndex];
                          final isCurrent = songIndex == currentIndex;

                          return Dismissible(
                            key: ObjectKey(song),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              color: colorScheme.errorContainer,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                              ),
                              child: Icon(
                                Icons.delete_outline,
                                color: colorScheme.onErrorContainer,
                              ),
                            ),
                            onDismissed: (_) {
                              playerService.removeAtIndex(songIndex);
                            },
                            child: ReorderableDelayedDragStartListener(
                              index: position,
                              child: SongTile(
                                song: song,
                                isCurrent: isCurrent,
                                isPlaying: isCurrent && isPlaying,
                                subtitle: song.author ??
                                    'Неизвестный исполнитель',
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 2,
                                ),
                                onTap: () {
                                  if (isCurrent) {
                                    playerService.playPause();
                                  } else {
                                    playerService.playAtIndex(songIndex);
                                  }
                                },
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

// ============================================================
// ВКЛАДКА «ТЕКСТ»
// ============================================================

class _LyricsContent extends StatefulWidget {
  final PlayerService playerService;

  const _LyricsContent({required this.playerService});

  @override
  State<_LyricsContent> createState() => _LyricsContentState();
}

class _LyricsContentState extends State<_LyricsContent> {
  /// Свежая копия трека, прочитанная из БД. В PlayerService может
  /// лежать устаревший «снимок» (например, после редактирования
  /// lyrics через SongEditPage) — поэтому здесь перечитываем по id.
  Song? _track;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    widget.playerService.currentTrackRevision.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    widget.playerService.currentTrackRevision.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    final current = widget.playerService.currentTrack;
    if (current == null) {
      if (mounted) {
        setState(() {
          _track = null;
          _isLoading = false;
        });
      }
      return;
    }
    if (current.id == null) {
      if (mounted) {
        setState(() {
          _track = current;
          _isLoading = false;
        });
      }
      return;
    }
    try {
      final fresh = await MyDatabase.instance.readSong(current.id!);
      if (mounted) {
        setState(() {
          _track = fresh;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _track = current;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openEdit() async {
    final track = _track;
    if (track == null || track.id == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => SongEditPage(song: track)),
    );
    if (changed == true) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final track = _track;
    if (track == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Нет активного трека',
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    final lyrics = track.lyrics?.trim();
    final hasLyrics = lyrics != null && lyrics.isNotEmpty;

    if (!hasLyrics) {
      final canEdit = track.id != null;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.lyrics_outlined,
                size: 64,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 16),
              Text(
                'Текст не добавлен',
                style: textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                canEdit
                    ? 'Добавьте текст песни в редакторе трека.'
                    : 'Этот трек не из библиотеки — сначала добавьте '
                        'его в «Мою музыку».',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (canEdit) ...[
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _openEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Добавить текст'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            track.title,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if ((track.author ?? '').isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              track.author!,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 20),
          SelectableText(
            lyrics,
            style: textTheme.bodyLarge?.copyWith(height: 1.6),
          ),
          const SizedBox(height: 24),
          if (track.id != null)
            OutlinedButton.icon(
              onPressed: _openEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Редактировать текст'),
            ),
        ],
      ),
    );
  }
}

// ============================================================
// ПЛЮРАЛИЗАЦИЯ
// ============================================================

String _plural(int n, String one, String few, String many) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod10 == 1 && mod100 != 11) return one;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) {
    return few;
  }
  return many;
}