import 'dart:async';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:mp3_player/models/song.dart';

class PlayerService {
  final AudioPlayer _player = AudioPlayer();

  final ValueNotifier<int> currentTrackRevision = ValueNotifier<int>(0);

  final ValueNotifier<String?> sourceLabelNotifier =
      ValueNotifier<String?>(null);

  String? get sourceLabel => sourceLabelNotifier.value;

  /// ID плейлиста, из которого сейчас играет музыка. null, если
  /// воспроизведение запущено из библиотеки «Моя музыка» или из
  /// временной очереди. Используется для «Удалить из плейлиста»
  /// на экране плеера.
  int? _sourcePlaylistId;
  int? get sourcePlaylistId => _sourcePlaylistId;

  bool _shuffleEnabled = false;
  bool get isShuffleEnabled => _shuffleEnabled;

  final StreamController<bool> _shuffleController =
      StreamController<bool>.broadcast();

  Stream<bool> get shuffleModeStream => _shuffleController.stream;

  Song? _currentTrack;
  Song? get currentTrack => _currentTrack;

  List<Song> _currentPlaylist = [];
  List<Song> _originalPlaylist = [];

  List<Song> get playlist => List.unmodifiable(_currentPlaylist);

  List<AudioSource>? get audioSources => _player.sequence;

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get playingStream => _player.playingStream;
  bool get isPlaying => _player.playing;

  int? get currentIndex => _player.currentIndex;

  PlayerService() {
    _player.currentIndexStream.listen((index) {
      if (index == null) return;
      if (index < 0 || index >= _currentPlaylist.length) return;
      _updateCurrentTrack(_currentPlaylist[index]);
    });

    _player.sequenceStateStream.listen((state) {
      if (state.sequence.isEmpty) {
        _updateCurrentTrack(null);
        return;
      }
      final index = state.currentIndex;
      if (index == null) return;
      if (index < 0 || index >= _currentPlaylist.length) return;
      _updateCurrentTrack(_currentPlaylist[index]);
    });
  }

  void _updateCurrentTrack(Song? song) {
    _currentTrack = song;
    currentTrackRevision.value++;
  }

  void _setSourceLabel(String? label) {
    if (sourceLabelNotifier.value == label) return;
    sourceLabelNotifier.value = label;
  }

  void _setSourcePlaylistId(int? id) {
    _sourcePlaylistId = id;
  }

  void _setShuffleEnabled(bool enabled) {
    if (_shuffleEnabled == enabled) return;
    _shuffleEnabled = enabled;
    _shuffleController.add(enabled);
  }

  AudioSource _songToAudioSource(Song song) {
    return AudioSource.file(
      song.path,
      tag: MediaItem(
        id: song.id?.toString() ?? song.path,
        title: song.title,
        artist: song.author,
        album: song.album,
        artUri: song.artworkPath != null
            ? Uri.file(song.artworkPath!)
            : null,
      ),
    );
  }

  Future<void> pickAudioFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;

    final List<AudioSource> sources = result.files
        .where((f) => f.path != null)
        .map(
          (f) => AudioSource.file(
            f.path!,
            tag: MediaItem(
              id: f.path!,
              title: f.name,
              artist: 'Неизвестный исполнитель',
            ),
          ),
        )
        .toList();

    if (sources.isEmpty) return;

    if (_player.sequence.isEmpty) {
      await _player.setAudioSources(sources, initialIndex: 0);
    } else {
      for (final source in sources) {
        await _player.addAudioSource(source);
      }
    }
  }

  Future<void> playPause() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  Future<void> skipToNext() => _player.seekToNext();

  Future<void> skipToPrevious() async {
    if (_player.position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
    } else {
      await _player.seekToPrevious();
    }
  }

  Future<void> stopAndClear() async {
    _currentPlaylist = [];
    _originalPlaylist = [];
    _setSourceLabel(null);
    _setSourcePlaylistId(null);
    _setShuffleEnabled(false);
    _updateCurrentTrack(null);

    await _player.stop();
    await _player.setAudioSources([]);
  }

  Future<void> dispose() async {
    currentTrackRevision.dispose();
    sourceLabelNotifier.dispose();
    await _shuffleController.close();
    await _player.dispose();
  }

  Future<void> clearPlaylist() async {
    _currentPlaylist = [];
    _originalPlaylist = [];
    _setSourceLabel(null);
    _setSourcePlaylistId(null);
    _setShuffleEnabled(false);
    _updateCurrentTrack(null);

    await _player.setAudioSources([]);
  }

  Future<void> playAlbum(
    List<Song> songs,
    int currentIndex, {
    String? sourceLabel,
    int? playlistId,
  }) async {
    if (songs.isEmpty) return;
    if (currentIndex < 0 || currentIndex >= songs.length) return;

    _originalPlaylist = List<Song>.from(songs);

    List<Song> effectiveSongs;
    int effectiveIndex;

    if (_shuffleEnabled) {
      final startSong = songs[currentIndex];
      final rest = List<Song>.from(songs)..removeAt(currentIndex);
      rest.shuffle();
      effectiveSongs = [startSong, ...rest];
      effectiveIndex = 0;
    } else {
      effectiveSongs = List<Song>.from(songs);
      effectiveIndex = currentIndex;
    }

    _currentPlaylist = effectiveSongs;
    _setSourceLabel(sourceLabel);
    _setSourcePlaylistId(playlistId);
    _updateCurrentTrack(effectiveSongs[effectiveIndex]);

    final album = effectiveSongs.map(_songToAudioSource).toList();

    await _player.setAudioSources(album, initialIndex: effectiveIndex);
    await _player.play();
  }

  Future<void> playFromIndex(
    List<Song> songs,
    int index, {
    String? sourceLabel,
    int? playlistId,
  }) async {
    if (songs.isEmpty || index < 0 || index >= songs.length) return;
    _setShuffleEnabled(false);
    await playAlbum(
      songs,
      index,
      sourceLabel: sourceLabel,
      playlistId: playlistId,
    );
  }

  Future<void> shufflePlay(
    List<Song> songs, {
    String? sourceLabel,
    int? playlistId,
  }) async {
    if (songs.isEmpty) return;
    _setShuffleEnabled(true);
    final randomIndex = math.Random().nextInt(songs.length);
    await playAlbum(
      songs,
      randomIndex,
      sourceLabel: sourceLabel,
      playlistId: playlistId,
    );
  }

  Future<void> toggleShuffle() async {
    final newState = !_shuffleEnabled;
    _setShuffleEnabled(newState);

    if (newState) {
      await _applyShuffleToQueue();
    } else {
      await _restoreOriginalOrder();
    }
  }

  Future<void> _applyShuffleToQueue() async {
    if (_currentPlaylist.isEmpty) return;
    final currentIdx = _player.currentIndex;
    if (currentIdx == null) return;
    if (currentIdx < 0 || currentIdx >= _currentPlaylist.length) return;

    final currentSong = _currentPlaylist[currentIdx];
    final played = _currentPlaylist.sublist(0, currentIdx);
    final upcoming = _currentPlaylist.sublist(currentIdx + 1)..shuffle();

    _currentPlaylist = [...played, currentSong, ...upcoming];

    final sources = _currentPlaylist.map(_songToAudioSource).toList();
    final pos = _player.position;

    await _player.setAudioSources(
      sources,
      initialIndex: currentIdx,
      initialPosition: pos,
    );

    _updateCurrentTrack(_currentTrack);
  }

  Future<void> _restoreOriginalOrder() async {
    if (_originalPlaylist.isEmpty || _currentPlaylist.isEmpty) return;
    final currentIdx = _player.currentIndex;
    if (currentIdx == null) return;
    if (currentIdx < 0 || currentIdx >= _currentPlaylist.length) return;

    final currentSong = _currentPlaylist[currentIdx];
    final originalIdx =
        _originalPlaylist.indexWhere((s) => s.id == currentSong.id);

    List<Song> restored;
    int initialIndex;

    if (originalIdx >= 0) {
      restored = List<Song>.from(_originalPlaylist);
      initialIndex = originalIdx;
    } else {
      restored = [
        currentSong,
        ..._originalPlaylist.where((s) => s.id != currentSong.id),
      ];
      initialIndex = 0;
    }

    _currentPlaylist = restored;

    final sources = _currentPlaylist.map(_songToAudioSource).toList();
    final pos = _player.position;

    await _player.setAudioSources(
      sources,
      initialIndex: initialIndex,
      initialPosition: pos,
    );

    _updateCurrentTrack(currentSong);
  }

  Future<void> playNext(List<Song> songs) async {
    if (songs.isEmpty) return;

    if (_currentPlaylist.isEmpty || _player.currentIndex == null) {
      await playAlbum(songs, 0, sourceLabel: sourceLabel);
      return;
    }

    final currentIdx = _player.currentIndex!;
    final insertAt = currentIdx + 1;

    _currentPlaylist.insertAll(insertAt, songs);
    _insertIntoOriginalAfterCurrent(songs);

    final sources = _currentPlaylist.map(_songToAudioSource).toList();
    final pos = _player.position;

    await _player.setAudioSources(
      sources,
      initialIndex: currentIdx,
      initialPosition: pos,
    );

    _updateCurrentTrack(_currentTrack);
  }

  void _insertIntoOriginalAfterCurrent(List<Song> songs) {
    if (_originalPlaylist.isEmpty) {
      _originalPlaylist.addAll(songs);
      return;
    }

    final currentSong = _currentTrack;
    if (currentSong == null) {
      _originalPlaylist.addAll(songs);
      return;
    }

    final directIdx =
        _originalPlaylist.indexWhere((s) => s.id == currentSong.id);
    if (directIdx >= 0) {
      _originalPlaylist.insertAll(directIdx + 1, songs);
      return;
    }

    final currentIdx = _player.currentIndex ?? -1;
    for (int i = currentIdx - 1; i >= 0; i--) {
      final anchorId = _currentPlaylist[i].id;
      final anchorIdx =
          _originalPlaylist.indexWhere((s) => s.id == anchorId);
      if (anchorIdx >= 0) {
        _originalPlaylist.insertAll(anchorIdx + 1, songs);
        return;
      }
    }

    _originalPlaylist.addAll(songs);
  }

  Future<void> addToQueue(List<Song> songs) async {
    if (songs.isEmpty) return;

    if (_currentPlaylist.isEmpty || _player.currentIndex == null) {
      await playAlbum(songs, 0, sourceLabel: sourceLabel);
      return;
    }

    _currentPlaylist.addAll(songs);
    _originalPlaylist.addAll(songs);

    for (final song in songs) {
      await _player.addAudioSource(_songToAudioSource(song));
    }

    _updateCurrentTrack(_currentTrack);
  }

  /// Удалить трек из текущего плейлиста (id = [sourcePlaylistId])
  /// и из очереди воспроизведения.
  ///
  /// Если трек играет сейчас — переключаем на следующий; если очередь
  /// опустеет — очищаем плеер.
  ///
  /// Возвращает true, если удалось удалить (плейлист известен и трек
  /// в нём был). false — если удалять нечего.
  Future<bool> removeSongFromCurrentPlaylist(Song song) async {
    if (song.id == null) return false;
    if (_currentPlaylist.isEmpty) return false;

    // Убираем из очереди воспроизведения.
    final removeIdx =
        _currentPlaylist.indexWhere((s) => s.id == song.id);
    if (removeIdx < 0) return false;

    final wasCurrent = _currentTrack?.id == song.id;
    final currentIdx = _player.currentIndex ?? 0;

    _currentPlaylist.removeAt(removeIdx);
    _originalPlaylist.removeWhere((s) => s.id == song.id);

    if (_currentPlaylist.isEmpty) {
      await stopAndClear();
      return true;
    }

    // Определяем новый индекс воспроизведения.
    int newIndex;
    if (wasCurrent) {
      // Если удалили играющий — играем следующий (или предыдущий,
      // если удалили последний).
      newIndex = removeIdx.clamp(0, _currentPlaylist.length - 1);
    } else if (removeIdx < currentIdx) {
      // Удалили трек до текущего — сдвигаем индекс на 1 назад.
      newIndex = currentIdx - 1;
    } else {
      newIndex = currentIdx;
    }

    final sources = _currentPlaylist.map(_songToAudioSource).toList();
    final pos = wasCurrent ? Duration.zero : _player.position;

    await _player.setAudioSources(
      sources,
      initialIndex: newIndex,
      initialPosition: pos,
    );

    if (wasCurrent) {
      await _player.play();
      _updateCurrentTrack(_currentPlaylist[newIndex]);
    } else {
      _updateCurrentTrack(_currentTrack);
    }

    return true;
  }

  Future<void> playAtIndex(int index) async {
    if (index < 0 || index >= _currentPlaylist.length) return;
    await _player.seek(Duration.zero, index: index);
    await _player.play();
    _updateCurrentTrack(_currentPlaylist[index]);
  }

  Future<void> setLoopMode(LoopMode mode) async {
    await _player.setLoopMode(mode);
  }

  Future<void> cycleLoopMode() async {
    final next = switch (_player.loopMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    await _player.setLoopMode(next);
  }

  Stream<LoopMode> get loopModeStream => _player.loopModeStream;
  LoopMode get loopMode => _player.loopMode;

  List<int> get playbackOrder {
    return List<int>.unmodifiable(
      List<int>.generate(_currentPlaylist.length, (i) => i),
    );
  }

    /// Перемещает трек в очереди с позиции [from] на позицию [to].
  /// Позиции — индексы в итоговом списке (после перемещения).
  ///
  /// Если перемещается активный трек — воспроизведение продолжается
  /// с того же места, обновляется индекс текущего трека.
  /// Если трек перемещается «через» активный — индекс активного
  /// корректируется на ±1.
  ///
  /// При выключенном shuffle порядок синхронизируется с
  /// [_originalPlaylist], чтобы «выключение shuffle» не откатило
  /// ручную сортировку.
  Future<void> reorderQueue(int from, int to) async {
    if (from < 0 || from >= _currentPlaylist.length) return;
    if (to < 0 || to >= _currentPlaylist.length) return;
    if (from == to) return;

    final currentIdx = _player.currentIndex;
    final pos = _player.position;
    final wasPlaying = _player.playing;

    final song = _currentPlaylist.removeAt(from);
    _currentPlaylist.insert(to, song);

    // Синхронизируем «исходный» порядок, если shuffle выключен —
    // иначе toggleShuffle() откатит ручную сортировку.
    if (!_shuffleEnabled) {
      final origFrom = _originalPlaylist.indexWhere(
        (s) => identical(s, song) ||
            (song.id != null && s.id == song.id),
      );
      if (origFrom >= 0) {
        final moved = _originalPlaylist.removeAt(origFrom);
        // Целевая позиция в _originalPlaylist: та же относительная
        // позиция, что и в _currentPlaylist (при выключенном shuffle
        // списки совпадают по составу).
        final origTo = to.clamp(0, _originalPlaylist.length);
        _originalPlaylist.insert(origTo, moved);
      }
    }

    int? newCurrentIdx = currentIdx;
    if (currentIdx != null) {
      if (from == currentIdx) {
        newCurrentIdx = to;
      } else if (from < currentIdx && to >= currentIdx) {
        newCurrentIdx = currentIdx - 1;
      } else if (from > currentIdx && to <= currentIdx) {
        newCurrentIdx = currentIdx + 1;
      }
    }

    final sources = _currentPlaylist.map(_songToAudioSource).toList();
    await _player.setAudioSources(
      sources,
      initialIndex: newCurrentIdx ?? 0,
      initialPosition: pos,
    );

    if (wasPlaying) await _player.play();

    _updateCurrentTrack(_currentTrack);
  }

  /// Удаляет трек по индексу в текущей очереди.
  ///
  /// Если удалён активный трек — переключаемся на следующий (или
  /// предыдущий, если был последним) и играем с нуля.
  /// Если удалён не активный — продолжаем с той же позиции.
  /// Если очередь опустела — останавливаемся и очищаем.
  ///
  /// Возвращает true, если трек удалён.
  Future<bool> removeAtIndex(int index) async {
    if (index < 0 || index >= _currentPlaylist.length) return false;

    final song = _currentPlaylist[index];
    final currentIdx = _player.currentIndex;
    final pos = _player.position;
    final wasPlaying = _player.playing;
    final wasCurrent = currentIdx == index;

    _currentPlaylist.removeAt(index);

    // Удаляем из «исходного» порядка по идентичности/id (id может
    // отсутствовать у треков из file picker — тогда сверяем по пути).
    final origIdx = _originalPlaylist.indexWhere(
      (s) =>
          identical(s, song) ||
          (song.id != null && s.id == song.id) ||
          (song.id == null && s.path == song.path),
    );
    if (origIdx >= 0) _originalPlaylist.removeAt(origIdx);

    if (_currentPlaylist.isEmpty) {
      await stopAndClear();
      return true;
    }

    int newIndex;
    if (currentIdx == null) {
      newIndex = 0;
    } else if (wasCurrent) {
      newIndex = index.clamp(0, _currentPlaylist.length - 1);
    } else if (index < currentIdx) {
      newIndex = currentIdx - 1;
    } else {
      newIndex = currentIdx;
    }

    final sources = _currentPlaylist.map(_songToAudioSource).toList();
    final newPos = wasCurrent ? Duration.zero : pos;

    await _player.setAudioSources(
      sources,
      initialIndex: newIndex,
      initialPosition: newPos,
    );

    if (wasPlaying) await _player.play();

    _updateCurrentTrack(_currentPlaylist[newIndex]);

    return true;
  }
}