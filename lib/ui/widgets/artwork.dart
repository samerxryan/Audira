import 'package:flutter/material.dart' hide Thumb;

import '../../core/models.dart';

class Artwork extends StatelessWidget {
  const Artwork({
    super.key,
    required this.thumbs,
    this.size = 56,
    this.borderRadius = 8,
    this.round = false,
    this.icon = Icons.music_note_rounded,
  });

  final List<Thumb> thumbs;
  final double size;
  final double borderRadius;
  final bool round;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final url = artworkUrl(
      thumbs,
      (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(64, 1024),
    );
    final radius = round
        ? BorderRadius.circular(size)
        : BorderRadius.circular(borderRadius);
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final placeholder = dark
        ? const Color(0xFF25212C)
        : scheme.surfaceContainerHigh;
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: size,
        height: size,
        color: placeholder,
        child: url == null
            ? Icon(icon, color: scheme.onSurfaceVariant, size: size * 0.38)
            : Image.network(
                url,
                width: size,
                height: size,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
                frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                  if (wasSynchronouslyLoaded || frame != null) return child;
                  return Container(color: placeholder);
                },
                errorBuilder: (_, _, _) => Icon(
                  icon,
                  color: scheme.onSurfaceVariant,
                  size: size * 0.38,
                ),
              ),
      ),
    );
  }
}
