import 'package:flutter/material.dart';
import 'package:mp3_player/models/song.dart';
import 'package:mp3_player/models/playlist.dart';
import 'database.dart';
import 'playlists_page.dart'; // для CreatePlaylistDialog
import 'widgets/playlist_artwork.dart';

/// Страница выбора плейлиста для добавления одного трека.
///
/// Первый элемент списка — кнопка «Создать плейлист». При нажатии
/// открывается лёгкий диалог CreatePlaylistDialog, создаётся плейлист,
/// в него сразу добавляется [songToAdd].
///
/// При выборе существующего плейлиста трек добавляется туда же.
/// Дубликат не создаётся — если трек уже в плейлисте, показывается
/// SnackBar и страница остаётся открытой.
///
/// Возвращает `Playlist?` — плейлист, в который был добавлен трек,
/// либо `null`, если пользователь отменил действие.
class PlaylistPickerPage extends StatefulWidget {
  /// Трек, который нужно добавить в выбранный плейлист.
  final Song songToAdd;

  const PlaylistPickerPage({super.key, required this.songToAdd});

  @override
  State<PlaylistPickerPage> createState() => _PlaylistPickerPageState();
}

class _PlaylistPickerPageState extends State<PlaylistPickerPage> {
  List<Playlist> _playlists = [];
  bool _isLoading = true;

  /// Защита от двойного тапа, чтобы не запустить два добавления параллельно.
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _loadPlaylists();
  }

  Future<void> _loadPlaylists() async {
    final playlists = await MyDatabase.instance.readAllPlaylists();
    if (!mounted) return;
    setState(() {
      _playlists = playlists;
      _isLoading = false;
    });
  }

  /// Добавляет текущий трек в существующий плейлист.
  Future<void> _addToExisting(Playlist playlist) async {
    if (_isProcessing) return;
    if (playlist.id == null || widget.songToAdd.id == null) return;

    setState(() => _isProcessing = true);

    try {
      // Проверяем дубликат
      final existing =
          await MyDatabase.instance.getSongsForPlaylist(playlist.id!);
      final alreadyThere =
          existing.any((s) => s.id == widget.songToAdd.id);

      if (alreadyThere) {
        if (!mounted) return;
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '«${widget.songToAdd.title}» уже в плейлисте «${playlist.name}»',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }

      await MyDatabase.instance.addSongToPlaylist(
        PlaylistSong(
          playlistId: playlist.id!,
          songId: widget.songToAdd.id!,
          addedAt: DateTime.now(),
        ),
      );

      if (!mounted) return;
      Navigator.pop(context, playlist);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка добавления: $e')),
      );
    }
  }

  /// Открывает CreatePlaylistDialog, создаёт плейлист и сразу
  /// добавляет в него текущий трек.
  Future<void> _createAndAdd() async {
    if (_isProcessing) return;

    final draft = await showDialog<Playlist>(
      context: context,
      builder: (context) => const CreatePlaylistDialog(),
    );

    if (draft == null) return;
    if (!mounted) return;

    setState(() => _isProcessing = true);

    try {
      final created = await MyDatabase.instance.createPlaylist(draft);
      if (created.id == null) {
        throw StateError('Не удалось создать плейлист');
      }

      await MyDatabase.instance.addSongToPlaylist(
        PlaylistSong(
          playlistId: created.id!,
          songId: widget.songToAdd.id!,
          addedAt: DateTime.now(),
        ),
      );

      if (!mounted) return;
      Navigator.pop(context, created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Ошибка создания: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Добавить в плейлист')),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Stack(
                children: [
                  ListView(
                    children: [
                      // === Первый элемент: «Создать плейлист» ===
                      ListTile(
                        leading: Icon(
                          Icons.add_circle_outline,
                          color: colorScheme.primary,
                        ),
                        title: Text(
                          'Создать плейлист',
                          style: TextStyle(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        onTap: _isProcessing ? null : _createAndAdd,
                      ),
                      const Divider(height: 1),

                      // === Пустое состояние ===
                      if (_playlists.isEmpty)
                        _buildEmptyState(colorScheme, textTheme)

                      // === Существующие плейлисты ===
                      else
                        ..._playlists.map(
                          (playlist) => _buildPlaylistTile(
                            playlist,
                            colorScheme,
                            textTheme,
                          ),
                        ),
                    ],
                  ),

                  // === Индикатор процесса (полупрозрачный) ===
                  if (_isProcessing)
                    Positioned.fill(
                      child: ColoredBox(
                        color: colorScheme.surface.withValues(alpha: 0.6),
                        child: const Center(
                          child: CircularProgressIndicator(),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildPlaylistTile(
    Playlist playlist,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 4,
      ),
      // === Обложка плейлиста (своя или 2×2 из треков) ===
      leading: PlaylistArtwork(
        key: ValueKey('pl_pick_${playlist.id}'),
        playlist: playlist,
        size: 48,
        borderRadius: 6,
      ),
      title: Text(
        playlist.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: playlist.author != null
          ? Text(
              playlist.author!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      onTap: _isProcessing ? null : () => _addToExisting(playlist),
    );
  }

  Widget _buildEmptyState(ColorScheme colorScheme, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(
            Icons.queue_music,
            size: 64,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'Плейлистов пока нет',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Нажмите «Создать плейлист» выше, чтобы создать первый '
            'и сразу добавить в него этот трек.',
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