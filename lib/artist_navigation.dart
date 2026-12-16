import 'package:flutter/material.dart';
import 'package:mp3_player/models/artist.dart';
import 'package:mp3_player/models/song.dart';
import 'database.dart';
import 'player.dart';
import 'artist_page.dart';

/// Открывает страницу исполнителя по треку.
///
/// Логика по приоритетам:
/// 1. Связи `song_artists` (для «правильных» записей из БД).
/// 2. Поиск по `song.author` — fallback для старых треков из
///    file picker или после ручных правок. Заодно «лечит»
///    пропавшую связь `song_artists`.
/// 3. Создание артиста «на лету» из текстового поля `author`
///    (если в БД нет ни связи, ни одноимённого артиста).
///
/// Если у трека несколько исполнителей — показывает пикер.
/// Возвращает `true`, если навигация состоялась.
Future<bool> openArtistForSong({
  required BuildContext context,
  required PlayerService playerService,
  required Song song,
}) async {
  List<Artist> artists = [];

  // 1. Через junction-таблицу (приоритетный путь).
  if (song.id != null) {
    artists = await MyDatabase.instance.getArtistsForSong(song.id!);
  }

  // 2. Fallback по имени + самолечение связи.
  if (artists.isEmpty) {
    final authorName = (song.author ?? '').trim();
    if (authorName.isNotEmpty &&
        authorName != 'Неизвестный исполнитель') {
      artists = await MyDatabase.instance.findArtistsByName(authorName);
      if (artists.isNotEmpty &&
          song.id != null &&
          artists.first.id != null) {
        await MyDatabase.instance
            .addArtistToSong(song.id!, artists.first.id!);
      }
    }
  }

  // 3. Ничего нет — создаём артиста из `song.author`.
  if (artists.isEmpty) {
    final authorName = (song.author ?? '').trim();
    if (authorName.isEmpty ||
        authorName == 'Неизвестный исполнитель') {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('У трека не указан исполнитель'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      return false;
    }
    try {
      final created = await MyDatabase.instance.createArtist(
        Artist(name: authorName, createdAt: DateTime.now()),
      );
      if (song.id != null && created.id != null) {
        await MyDatabase.instance
            .addArtistToSong(song.id!, created.id!);
      }
      artists = [created];
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Не удалось создать исполнителя: $e')),
        );
      }
      return false;
    }
  }

  if (artists.isEmpty || !context.mounted) return false;

  // 4. Если артистов несколько — пикер.
  Artist? selected;
  if (artists.length == 1) {
    selected = artists.first;
  } else {
    selected = await showModalBottomSheet<Artist>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Выберите исполнителя',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Divider(height: 1),
            for (final a in artists)
              ListTile(
                leading: const Icon(Icons.person),
                title: Text(a.name),
                onTap: () => Navigator.pop(ctx, a),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  if (selected == null || !context.mounted) return false;

  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ArtistPage(
        artist: selected!,
        playerService: playerService,
      ),
    ),
  );

  return true;
}