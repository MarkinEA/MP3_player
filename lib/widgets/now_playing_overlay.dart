import 'package:flutter/material.dart';
import 'equalizer_indicator.dart';

/// Полупрозрачная маска на обложке активного трека.
///
/// Поведение:
///  • [isPlaying] == true  → анимированный эквалайзер;
///  • [isPlaying] == false → иконка play_arrow (как «продолжить»).
class NowPlayingOverlay extends StatelessWidget {
  final double size;
  final double borderRadius;
  final bool isPlaying;

  const NowPlayingOverlay({
    super.key,
    required this.size,
    this.borderRadius = 6,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.45),
          child: Center(
            child: isPlaying
                ? EqualizerIndicator(
                    size: size * 0.5,
                    color: Colors.white,
                  )
                : Icon(
                    Icons.play_arrow,
                    color: Colors.white,
                    size: size * 0.5,
                  ),
          ),
        ),
      ),
    );
  }
}