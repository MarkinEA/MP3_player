
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import 'settings_service.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  List<String> _folders = [];

  bool _isLoading = true;

  ThemeMode _themeMode = ThemeMode.system;

  String _palette = SettingsService.defaultPalette;

  static const Map<String, String> _paletteNames = {
    'purple': 'Фиолетовая',
    'blue': 'Синяя',
    'green': 'Зелёная',
    'red': 'Красная',
    'orange': 'Оранжевая',
    'teal': 'Бирюзовая',
  };

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  // ---------------- ЗАГРУЗКА НАСТРОЕК ----------------

  Future<void> _loadSettings() async {
    final folders = await SettingsService.getFolders();
    final themeMode = await SettingsService.getThemeMode();
    final palette = await SettingsService.getThemePalette();

    if (!mounted) return;

    setState(() {
      _folders = folders;
      _themeMode = themeMode;
      _palette = palette;
      _isLoading = false;
    });
  }

  // ---------------- ТЕМА ----------------

  Future<void> _changeThemeMode(ThemeMode? mode) async {
    if (mode == null || mode == _themeMode) return;

    setState(() {
      _themeMode = mode;
    });

    await SettingsService.setThemeMode(mode);
  }

  // ---------------- ЦВЕТОВАЯ ПАЛИТРА ----------------

  Future<void> _changePalette(String palette) async {
    if (!SettingsService.palettes.containsKey(palette)) {
      return;
    }

    if (_palette == palette) return;

    setState(() {
      _palette = palette;
    });

    await SettingsService.setThemePalette(palette);
  }

  // ---------------- СБРОС ОФОРМЛЕНИЯ ----------------

  Future<void> _resetAppearance() async {
    await SettingsService.resetAppearance();

    if (!mounted) return;

    await _loadSettings();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Оформление сброшено'),
      ),
    );
  }

  // ---------------- ПАПКИ ----------------

  Future<void> _saveFolders() async {
    await SettingsService.setFolders(_folders);
  }

  Future<void> _addFolder() async {
    try {
      final String? selectedPath =
          await FilePicker.platform.getDirectoryPath();

      if (selectedPath == null) return;

      String normalized = selectedPath
          .replaceAll('\\', '/')
          .toLowerCase();

      if (!normalized.startsWith('/')) {
        normalized = '/$normalized';
      }

      if (!normalized.endsWith('/')) {
        normalized = '$normalized/';
      }

      normalized = normalized.replaceAll('//', '/');

      if (_folders.contains(normalized)) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Эта папка уже добавлена'),
          ),
        );

        return;
      }

      setState(() {
        _folders.add(normalized);
      });

      await _saveFolders();
    } catch (e) {
      debugPrint('Ошибка выбора папки: $e');
    }
  }

  Future<void> _removeFolder(int index) async {
    setState(() {
      _folders.removeAt(index);
    });

    await _saveFolders();
  }

  Future<void> _resetToDefault() async {
    await SettingsService.resetToDefault();

    if (!mounted) return;

    await _loadSettings();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Список папок сброшен к настройкам по умолчанию',
        ),
      ),
    );
  }

  // ---------------- ВЫБОР РЕЖИМА ТЕМЫ ----------------

  Widget _buildThemeSelector(
    BuildContext context,
    ColorScheme colorScheme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Режим оформления',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),

        const SizedBox(height: 12),

        RadioGroup<ThemeMode>(
          groupValue: _themeMode,
          onChanged: _changeThemeMode,
          child: const Column(
            children: [
              RadioListTile<ThemeMode>(
                value: ThemeMode.system,
                title: Text('Как в системе'),
                subtitle: Text(
                  'Автоматическое переключение',
                ),
                secondary: Icon(
                  Icons.brightness_auto,
                ),
                contentPadding: EdgeInsets.zero,
              ),

              RadioListTile<ThemeMode>(
                value: ThemeMode.light,
                title: Text('Светлая'),
                secondary: Icon(Icons.light_mode_outlined),
                contentPadding: EdgeInsets.zero,
              ),

              RadioListTile<ThemeMode>(
                value: ThemeMode.dark,
                title: Text('Тёмная'),
                secondary: Icon(Icons.dark_mode_outlined),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- ВЫБОР ПАЛИТРЫ ----------------

  Widget _buildPaletteSelector(
    BuildContext context,
    ColorScheme colorScheme,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Цветовая палитра',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),

        const SizedBox(height: 6),

        Text(
          'Выберите основной цвет приложения.',
          style: TextStyle(
            fontSize: 13,
            color: colorScheme.onSurfaceVariant,
          ),
        ),

        const SizedBox(height: 16),

        Wrap(
          spacing: 12,
          runSpacing: 16,
          children: SettingsService.palettes.entries.map(
            (entry) {
              final selected = _palette == entry.key;

              return InkWell(
                onTap: () => _changePalette(entry.key),
                borderRadius: BorderRadius.circular(12),

                child: SizedBox(
                  width: 88,
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(
                          milliseconds: 180,
                        ),
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: entry.value,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? colorScheme.onSurface
                                : colorScheme.outlineVariant,
                            width: selected ? 3 : 1,
                          ),
                        ),

                        child: selected
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                              )
                            : null,
                      ),

                      const SizedBox(height: 6),

                      Text(
                        _paletteNames[entry.key] ?? entry.key,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: selected
                              ? colorScheme.primary
                              : colorScheme.onSurface,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            },
          ).toList(),
        ),
      ],
    );
  }

  // ---------------- ЭКРАН ----------------

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Настройки'),

        actions: [
          IconButton(
            onPressed: _resetToDefault,
            tooltip: 'Сбросить настройки папок',
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),

      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ===== ВНЕШНИЙ ВИД =====

                Row(
                  children: [
                    Icon(
                      Icons.palette_outlined,
                      color: colorScheme.primary,
                    ),

                    const SizedBox(width: 10),

                    Text(
                      'Внешний вид',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                _buildThemeSelector(
                  context,
                  colorScheme,
                ),

                const Divider(height: 32),

                _buildPaletteSelector(
                  context,
                  colorScheme,
                ),

                const SizedBox(height: 20),

                OutlinedButton.icon(
                  onPressed: _resetAppearance,
                  icon: const Icon(Icons.restart_alt),
                  label: const Text(
                    'Сбросить оформление',
                  ),
                ),

                const SizedBox(height: 32),

                // ===== ПАПКИ =====

                Row(
                  children: [
                    Icon(
                      Icons.folder_outlined,
                      color: colorScheme.primary,
                    ),

                    const SizedBox(width: 10),

                    Text(
                      'Папки для сканирования',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Text(
                  'Приложение ищет музыку только в указанных '
                  'папках. Если список пуст или сброшен, '
                  'используется вся папка Music на устройстве.',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 16),

                if (_folders.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 24,
                    ),
                    child: Text(
                      'Список пуст — используется вся папка Music',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  ..._folders.asMap().entries.map(
                    (entry) {
                      final index = entry.key;
                      final folder = entry.value;

                      return Card(
                        margin: const EdgeInsets.only(
                          bottom: 8,
                        ),

                        child: ListTile(
                          leading: const Icon(
                            Icons.folder_outlined,
                          ),

                          title: Text(
                            folder,
                            style: const TextStyle(
                              fontSize: 13,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),

                          trailing: IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                            ),
                            tooltip: 'Удалить',
                            onPressed: () => _removeFolder(index),
                          ),
                        ),
                      );
                    },
                  ),

                const SizedBox(height: 16),

                OutlinedButton.icon(
                  onPressed: _addFolder,
                  icon: const Icon(Icons.add),
                  label: const Text('Добавить папку'),
                ),

                const SizedBox(height: 12),

                Text(
                  'Изменения применяются автоматически — '
                  'библиотека пересканируется при возврате '
                  'на главный экран.',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
    );
  }
}
