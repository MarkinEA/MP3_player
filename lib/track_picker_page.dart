import 'package:flutter/material.dart';
import 'package:mp3_player/models/song.dart';
import 'database.dart';
import 'player.dart';
import 'widgets/song_tile.dart';
import 'widgets/song_artwork.dart';

/// Локальный (приватный) enum — чтобы не конфликтовать
/// с SortType из library_page.dart при совместном импорте.
enum _SortType { addTime, title, author }

extension _SortTypeLabel on _SortType {
  String get label => switch (this) {
        _SortType.addTime => 'Дате',
        _SortType.title => 'Названию',
        _SortType.author => 'Исполнителю',
      };
}

class TrackPickerPage extends StatefulWidget {
  final Set<int>? excludedSongIds;
  final String title;

  /// Опционально: если передан — на элементах списка
  /// показывается Now Playing indicator (оверлей на обложке
  /// и подсветка активного трека). Тап по-прежнему = выбор.
  final PlayerService? playerService;

  const TrackPickerPage({
    super.key,
    this.excludedSongIds,
    this.title = 'Выбрать треки',
    this.playerService,
  });

  @override
  State<TrackPickerPage> createState() => _TrackPickerPageState();
}

class _TrackPickerPageState extends State<TrackPickerPage> {
  List<Song> _allSongs = [];
  final Set<int> _selectedIds = {};
  bool _isLoading = true;

  String _searchQuery = '';
  _SortType _sortType = _SortType.addTime;
  bool _sortAscending = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSongs() async {
    final all = await MyDatabase.instance.readAllSongs();
    if (!mounted) return;
    setState(() {
      _allSongs = all.where((s) {
        if (s.id == null) return false;
        if (widget.excludedSongIds?.contains(s.id) ?? false) return false;
        return true;
      }).toList();
      _isLoading = false;
    });
  }

  List<Song> get _visibleSongs {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<Song>.from(_allSongs)
        : _allSongs.where((s) {
            final title = (s.title ?? '').toLowerCase();
            final author = (s.author ?? '').toLowerCase();
            final album = (s.album ?? '').toLowerCase();
            return title.contains(q) ||
                author.contains(q) ||
                album.contains(q);
          }).toList();

    filtered.sort((a, b) {
      final int result = switch (_sortType) {
        _SortType.addTime => a.addTime.compareTo(b.addTime),
        _SortType.title => (a.title ?? '')
            .toLowerCase()
            .compareTo((b.title ?? '').toLowerCase()),
        _SortType.author => (a.author ?? '')
            .toLowerCase()
            .compareTo((b.author ?? '').toLowerCase()),
      };
      return _sortAscending ? result : -result;
    });

    return filtered;
  }

  void _toggle(Song song) {
    final id = song.id;
    if (id == null) return;
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _selectAllVisible() {
    setState(() {
      _selectedIds.addAll(_visibleSongs.map((s) => s.id).whereType<int>());
    });
  }

  void _clearAll() {
    setState(() => _selectedIds.clear());
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _searchQuery = '');
  }

  Future<void> _showSortOptions() async {
    final selected = await showModalBottomSheet<_SortType>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Text(
                  'Сортировать по',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              for (final type in _SortType.values)
                ListTile(
                  title: Text(type.label),
                  trailing: _sortType == type
                      ? Icon(
                          Icons.check,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.pop(context, type),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (selected != null && selected != _sortType) {
      setState(() => _sortType = selected);
    }
  }

  void _toggleSortDirection() {
    setState(() => _sortAscending = !_sortAscending);
  }

  void _confirm() {
    final selectedSongs = _allSongs
        .where((s) => s.id != null && _selectedIds.contains(s.id))
        .toList();
    Navigator.pop(context, selectedSongs);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final visible = _visibleSongs;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (_selectedIds.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.deselect),
              tooltip: 'Снять выделение',
              onPressed: _clearAll,
            )
          else if (visible.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.select_all),
              tooltip: 'Выбрать всё',
              onPressed: _selectAllVisible,
            ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _allSongs.isEmpty
                ? _buildEmpty(colorScheme, textTheme)
                : Column(
                    children: [
                      _buildSearchAndSortBar(context, visible.length),
                      const Divider(height: 1),
                      Expanded(
                        child: visible.isEmpty
                            ? _buildNoMatches(colorScheme, textTheme)
                            : _buildSongList(visible),
                      ),
                    ],
                  ),
      ),
      bottomNavigationBar: _selectedIds.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: _confirm,
                  icon: const Icon(Icons.check),
                  label: Text('Добавить (${_selectedIds.length})'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  /// Список треков.
  ///  • Если [widget.playerService] передан — используется [SongTile]
  ///    с Now Playing indicator (оверлей на обложке активного трека).
  ///  • Если нет — обычный [CheckboxListTile] без оверлея.
  ///
  /// В любом случае тап по строке = toggle выбора трека.
  Widget _buildSongList(List<Song> visible) {
    final ps = widget.playerService;

    if (ps == null) {
      // Fallback без подписки на playerService.
      return ListView.builder(
        itemCount: visible.length,
        itemBuilder: (context, index) {
          final song = visible[index];
          final selected =
              song.id != null && _selectedIds.contains(song.id);
          return CheckboxListTile(
            value: selected,
            onChanged: (_) => _toggle(song),
            controlAffinity: ListTileControlAffinity.trailing,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 2,
            ),
            secondary: SongArtwork(
              artworkPath: song.artworkPath,
              size: 48,
              borderRadius: 6,
            ),
            title: Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              song.author ?? 'Неизвестный исполнитель',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        },
      );
    }

    return ValueListenableBuilder<int>(
      valueListenable: ps.currentTrackRevision,
      builder: (context, _, __) {
        return StreamBuilder<bool>(
          stream: ps.playingStream,
          initialData: ps.isPlaying,
          builder: (context, snapshot) {
            final isPlaying = snapshot.data ?? false;
            return ListView.builder(
              itemCount: visible.length,
              itemBuilder: (context, index) {
                final song = visible[index];
                final selected =
                    song.id != null && _selectedIds.contains(song.id);
                final isCurrent = ps.currentTrack?.id == song.id;

                return SongTile(
                  song: song,
                  isCurrent: isCurrent,
                  isPlaying: isCurrent && isPlaying,
                  subtitle:
                      song.author ?? 'Неизвестный исполнитель',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  // Тап по строке = выбор (семантика страницы).
                  onTap: () => _toggle(song),
                  // Чекбокс справа — как в текущей версии.
                  trailing: Checkbox(
                    value: selected,
                    onChanged: (_) => _toggle(song),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildSearchAndSortBar(BuildContext context, int visibleCount) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Column(
        children: [
          TextField(
            controller: _searchController,
            onChanged: (v) => setState(() => _searchQuery = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Поиск по названию, автору, альбому',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      tooltip: 'Очистить',
                      onPressed: _clearSearch,
                    )
                  : null,
              isDense: true,
              filled: true,
              fillColor: colorScheme.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                visibleCount == _allSongs.length
                    ? 'Всего: ${_allSongs.length}'
                    : '$visibleCount из ${_allSongs.length}',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              _buildSortBlock(context),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSortBlock(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color background = colorScheme.surfaceContainerHighest;
    final Color foreground = colorScheme.onSurfaceVariant;

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          InkWell(
            onTap: _showSortOptions,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12.0,
                vertical: 8.0,
              ),
              child: Text(
                _sortType.label,
                style: TextStyle(
                  color: foreground,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          Container(
            width: 1,
            height: 20,
            color: foreground.withValues(alpha: 0.2),
          ),
          InkWell(
            onTap: _toggleSortDirection,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 8.0,
                vertical: 8.0,
              ),
              child: AnimatedRotation(
                turns: _sortAscending ? 0.0 : 0.5,
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  Icons.arrow_downward,
                  size: 18,
                  color: foreground,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty(ColorScheme colorScheme, TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.music_off,
              size: 64,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              'Нет доступных треков',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Возможно, все песни из библиотеки уже в этом плейлисте.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoMatches(ColorScheme colorScheme, TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              'Ничего не найдено',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Попробуйте изменить запрос',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: _clearSearch,
              icon: const Icon(Icons.clear),
              label: const Text('Очистить поиск'),
            ),
          ],
        ),
      ),
    );
  }
}