import 'dart:async';
import 'package:flutter/material.dart';

/// Текст с горизонтальной бегущей строкой для длинных названий.
///
/// Реализация на [SingleChildScrollView] + [ScrollController]:
///  • платформа сама определяет переполнение через `maxScrollExtent`;
///  • если текст помещается — ничего не анимируется;
///  • если не помещается — включается цикл «пауза → влево → пауза → вправо»;
///  • [enabled] == false или системная настройка «уменьшить движение»
///    отключают анимацию — рендерится обычный `Text` с ellipsis.
///
/// Виджет НЕ использует LayoutBuilder, кастомные AnimationController,
/// Transform или ClipRect, поэтому не конфликтует с layout-фазами
/// внешних виджетов (например, `flutter_miniplayer`).
class MarqueeTitle extends StatefulWidget {
  final String text;
  final TextStyle? style;

  /// Включает/выключает анимацию. Если false — обычный `Text` с ellipsis.
  final bool enabled;

  /// Пауза перед началом движения и после возврата.
  final Duration pauseDuration;

  /// Скорость прокрутки в пикселях в секунду.
  final double velocity;

  /// Выравнивание, когда текст помещается (без прокрутки).
  final TextAlign? textAlign;

  const MarqueeTitle({
    super.key,
    required this.text,
    this.style,
    this.enabled = true,
    this.pauseDuration = const Duration(seconds: 2),
    this.velocity = 40.0,
    this.textAlign,
  });

  @override
  State<MarqueeTitle> createState() => _MarqueeTitleState();
}

class _MarqueeTitleState extends State<MarqueeTitle> {
  final ScrollController _controller = ScrollController();

  /// Поколение цикла. Увеличивается при смене текста/флага/dispose —
  /// старый асинхронный цикл завершится, увидев, что поколение устарело.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    // Стартуем после первого кадра, когда SingleChildScrollView уже
    // измерил содержимое и знает maxScrollExtent.
    WidgetsBinding.instance.addPostFrameCallback((_) => _restartLoop());
  }

  @override
  void didUpdateWidget(covariant MarqueeTitle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text ||
        oldWidget.enabled != widget.enabled ||
        oldWidget.velocity != widget.velocity) {
      _restartLoop();
    }
  }

  void _restartLoop() {
    if (!mounted) return;
    _generation++;
    final myGen = _generation;
    if (widget.enabled && !MediaQuery.of(context).disableAnimations) {
      // Даём кадр, чтобы ScrollView успел пересчитать maxScrollExtent
      // после смены текста.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || myGen != _generation) return;
        _runLoop(myGen);
      });
    }
  }

  Future<void> _runLoop(int myGen) async {
    while (mounted && myGen == _generation) {
      if (!_controller.hasClients) return;
      final maxExtent = _controller.position.maxScrollExtent;
      if (!maxExtent.isFinite || maxExtent <= 0) return;

      final duration = _scrollDuration(maxExtent);

      // Пауза в начале
      await Future<void>.delayed(widget.pauseDuration);
      if (!mounted || myGen != _generation) return;
      if (!_controller.hasClients) return;

      // Вперёд
      try {
        await _controller.animateTo(
          maxExtent,
          duration: duration,
          curve: Curves.linear,
        );
      } catch (_) {
        return;
      }
      if (!mounted || myGen != _generation) return;

      // Пауза в конце
      await Future<void>.delayed(widget.pauseDuration);
      if (!mounted || myGen != _generation) return;
      if (!_controller.hasClients) return;

      // Назад
      try {
        await _controller.animateTo(
          0,
          duration: duration,
          curve: Curves.linear,
        );
      } catch (_) {
        return;
      }
    }
  }

  Duration _scrollDuration(double extent) {
    final ms = (extent / widget.velocity * 1000).round().clamp(1000, 30000);
    return Duration(milliseconds: ms);
  }

  @override
  void dispose() {
    _generation++;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? DefaultTextStyle.of(context).style;
    final shouldAnimate =
        widget.enabled && !MediaQuery.of(context).disableAnimations;

    // Не анимируем → обычный Text (с ellipsis и учётом textAlign).
    if (!shouldAnimate) {
      return Text(
        widget.text,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
        textAlign: widget.textAlign,
      );
    }

    // Анимируем → SingleChildScrollView. Если текст помещается,
    // maxScrollExtent == 0, и цикл просто ничего не делает.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      controller: _controller,
      child: Text(
        widget.text,
        style: style,
        maxLines: 1,
        softWrap: false,
      ),
    );
  }
}