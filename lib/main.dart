
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mp3_player/models/song.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'library_page.dart';
import 'playlists_page.dart';
import 'albums_page.dart';
import 'player.dart';
import 'settings_page.dart';
import 'settings_service.dart';
import 'database.dart';
import 'mini_player_host.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await JustAudioBackground.init(
    androidNotificationChannelId:
        'com.example.mp3_player.channel.audio',
    androidNotificationChannelName:
        'Воспроизведение музыки',
    androidNotificationOngoing: true,
  );

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final PlayerService playerService = PlayerService();

  final GlobalKey<LibraryPageState> libraryKey =
      GlobalKey<LibraryPageState>();

  ThemeMode _themeMode = ThemeMode.system;

  Color _seedColor =
      SettingsService.palettes[SettingsService.defaultPalette]!;

  @override
  void initState() {
    super.initState();

    SettingsService.revision.addListener(
      _onSettingsChanged,
    );

    SettingsService.themeRevision.addListener(
      _onThemeSettingsChanged,
    );

    _loadAppearance();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      syncMusicLibrary();
    });
  }

  // ---------------- ЗАГРУЗКА ОФОРМЛЕНИЯ ----------------

  Future<void> _loadAppearance() async {
    final mode = await SettingsService.getThemeMode();
    final color = await SettingsService.getThemeColor();

    if (!mounted) return;

    setState(() {
      _themeMode = mode;
      _seedColor = color;
    });
  }

  void _onThemeSettingsChanged() {
    _loadAppearance();
  }

  // ---------------- СИНХРОНИЗАЦИЯ БИБЛИОТЕКИ ----------------

  void _onSettingsChanged() {
    debugPrint(
      'Настройки папок изменены — пересинхронизация библиотеки',
    );

    syncMusicLibrary();
  }

  @override
  void dispose() {
    SettingsService.revision.removeListener(
      _onSettingsChanged,
    );

    SettingsService.themeRevision.removeListener(
      _onThemeSettingsChanged,
    );

    playerService.dispose();

    super.dispose();
  }

  Future<bool> requestAudioPermission() async {
    if (await Permission.audio.isGranted) {
      return true;
    }

    final status = await Permission.audio.request();

    if (status.isGranted) {
      return true;
    }

    final storageStatus =
        await Permission.storage.request();

    return storageStatus.isGranted;
  }

  Future<Directory> _getArtworkDir() async {
    final appDir =
        await getApplicationDocumentsDirectory();

    final dir = Directory(
      '${appDir.path}/artwork',
    );

    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    return dir;
  }

  Future<String?> _extractArtwork(
    OnAudioQuery audioQuery,
    int systemSongId,
    int dbSongId,
  ) async {
    try {
      final bytes = await audioQuery.queryArtwork(
        systemSongId,
        ArtworkType.AUDIO,
        size: 500,
      );

      if (bytes == null || bytes.isEmpty) {
        return null;
      }

      final dir = await _getArtworkDir();

      final file = File(
        '${dir.path}/song_$dbSongId.img',
      );

      await file.writeAsBytes(
        bytes,
        flush: true,
      );

      return file.path;
    } catch (e) {
      debugPrint(
        'Не удалось получить обложку для song=$systemSongId: $e',
      );

      return null;
    }
  }

  Future<void> syncMusicLibrary() async {
    final granted = await requestAudioPermission();

    if (!granted) {
      debugPrint(
        'Разрешение на чтение аудио не выдано',
      );
      return;
    }

    try {
      final List<String> folders =
          await SettingsService.getFolders();

      final List<Song> existingSongs =
          await MyDatabase.instance.readAllSongs();

      int removed = 0;

      for (final song in existingSongs) {
        final normalized = song.path
            .replaceAll('\\', '/')
            .toLowerCase();

        final matches = folders.any(
          (folder) => normalized.contains(folder),
        );

        if (!matches && song.id != null) {
          if (song.artworkPath != null) {
            try {
              final f = File(song.artworkPath!);

              if (await f.exists()) {
                await f.delete();
              }
            } catch (_) {}
          }

          await MyDatabase.instance.delete(song.id!);

          removed++;
        }
      }

      if (removed > 0) {
        debugPrint(
          'Удалено треков, не подходящих под фильтр: $removed',
        );
      }

      final audioQuery = OnAudioQuery();

      final List<SongModel> deviceSongs =
          await audioQuery.querySongs(
        sortType: SongSortType.TITLE,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );

      final List<Song> remaining =
          await MyDatabase.instance.readAllSongs();

      final Set<String> existingPaths =
          remaining.map((s) => s.path).toSet();

      int added = 0;

      for (final SongModel deviceSong in deviceSongs) {
        final String filePath = deviceSong.data;

        final String normalized = filePath
            .replaceAll('\\', '/')
            .toLowerCase();

        final bool matchesAnyFolder = folders.any(
          (folder) => normalized.contains(folder),
        );

        if (!matchesAnyFolder) continue;

        if (existingPaths.contains(filePath)) continue;

        final Song newSong = Song(
          path: filePath,
          title: deviceSong.title,
          author: deviceSong.artist ??
              'Неизвестный исполнитель',
          album: deviceSong.album ??
              'Неизвестный альбом',
          discription: '',
          addTime: DateTime.now(),
        );

        final created =
            await MyDatabase.instance.create(newSong);

        existingPaths.add(filePath);
        added++;

        if (created.id != null) {
          final artworkPath = await _extractArtwork(
            audioQuery,
            deviceSong.id,
            created.id!,
          );

          if (artworkPath != null) {
            await MyDatabase.instance.updateArtwork(
              created.id!,
              artworkPath,
            );
          }
        }
      }

      debugPrint(
        'Синхронизация завершена. '
        'Удалено: $removed, добавлено: $added',
      );

      if (mounted) {
        await libraryKey.currentState?.refreshSongs();
      }
    } catch (e) {
      debugPrint('Ошибка синхронизации: $e');
    }
  }

  // ---------------- ТЕМЫ FLUTTER ----------------

  ThemeData _buildTheme(Brightness brightness) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: _seedColor,
      brightness: brightness,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      brightness: brightness,
      scaffoldBackgroundColor: colorScheme.surface,

      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        centerTitle: false,
      ),

      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        margin: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        modalBackgroundColor: colorScheme.surfaceContainerLow,
        showDragHandle: true,
      ),

      floatingActionButtonTheme:
          FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: colorScheme.onPrimary,
        ),
      ),

      inputDecorationTheme: InputDecorationTheme(
        focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(
            color: colorScheme.primary,
            width: 2,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
      ),

      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.primary;
            }
            return null;
          },
        ),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) {
            if (states.contains(WidgetState.selected)) {
              return colorScheme.primary;
            }
            return null;
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MP3 Player',
      debugShowCheckedModeBanner: false,

      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),

      themeMode: _themeMode,

      home: Stack(
        children: [
          _MainScaffold(
            playerService: playerService,
            libraryKey: libraryKey,
            onRefresh: syncMusicLibrary,
          ),

          Positioned.fill(
            child: MiniPlayerHost(
              playerService: playerService,
            ),
          ),
        ],
      ),
    );
  }
}

// ======================================================
// ГЛАВНЫЙ ЭКРАН
// ======================================================

class _MainScaffold extends StatelessWidget {
  final PlayerService playerService;

  final GlobalKey<LibraryPageState> libraryKey;

  final Future<void> Function() onRefresh;

  const _MainScaffold({
    required this.playerService,
    required this.libraryKey,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('МУЗЫКА'),

          actions: <Widget>[
            IconButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const SettingsPage(),
                  ),
                );
              },
              tooltip: 'Настройки',
              icon: const Icon(Icons.settings),
            ),
          ],

          bottom: const TabBar(
            tabs: [
              Tab(child: Text('Моя музыка')),
              Tab(child: Text('Плейлисты')),
              Tab(child: Text('Альбомы')),
            ],
          ),
        ),

        body: TabBarView(
          children: [
            LibraryPage(
              key: libraryKey,
              playerService: playerService,
            ),

            PlaylistsPage(
              playerService: playerService,
            ),

            AlbumsPage(
              playerService: playerService,
            ),
          ],
        ),
      ),
    );
  }
}
