import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Три вертикальные полоски, анимированные sin-волной с разными фазами.
/// Рисуется поверх затемнённой обложки активного трека.
///
/// Использует только [AnimationController] + [AnimatedBuilder] —
/// без LayoutBuilder, без setState в layout-фазе. Не конфликтует
/// с внешними виджетами (в отличие от MarqueeTitle-версии с Transform).
class EqualizerIndicator extends StatefulWidget {
  /// Сторона квадрата, в который вписываются полоски.
  final double size;

  /// Цвет полосок.
  final Color color;

  const EqualizerIndicator({
    super.key,
    this.size = 24,
    this.color = Colors.white,
  });

  @override
  State<EqualizerIndicator> createState() => _EqualizerIndicatorState();
}

class _EqualizerIndicatorState extends State<EqualizerIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          // При t=1 sin(2π + phase) == sin(phase) → нет скачка при repeat.
          final t = _controller.value * 2 * math.pi;
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(3, (i) {
              final phase = i * 1.2;
              final normalized = (math.sin(t + phase) + 1) / 2;
              final barHeight =
                  widget.size * (0.3 + normalized * 0.7);
              return Container(
                width: widget.size / 6,
                height: barHeight,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius:
                      BorderRadius.circular(widget.size / 12),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}