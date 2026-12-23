import 'package:flutter/material.dart' hide Thumb;

import '../../core/models.dart';
import '../navigation.dart';
import 'artwork.dart';

/// A horizontally scrolling row of desktop-style cards, as used on Explore
/// and Artist pages.
class AudiraCardRow extends StatelessWidget {
  const AudiraCardRow({super.key, required this.cards});

  final List<BrowseCard> cards;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth < 360 ? 134.0 : 148.0;
        return SizedBox(
          height: 244,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            scrollDirection: Axis.horizontal,
            itemCount: cards.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final c = cards[i];
              return MediaCard(
                title: c.title,
                subtitle: c.subtitle,
                thumbs: c.thumbs,
                round: c.round,
                width: cardWidth,
                onTap: () => openTarget(context, c.target),
              );
            },
          ),
        );
      },
    );
  }
}

class MediaCard extends StatelessWidget {
  const MediaCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.thumbs,
    required this.onTap,
    this.round = false,
    this.width = 150,
  });

  final String title;
  final String subtitle;
  final List<Thumb> thumbs;
  final VoidCallback onTap;
  final bool round;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final artSize = width;
    return Semantics(
      button: true,
      label: title,
      child: SizedBox(
        width: width,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Column(
                crossAxisAlignment: round
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(round ? artSize : 10),
                      boxShadow: dark && !round
                          ? const [
                              BoxShadow(
                                color: Color(0x55000000),
                                blurRadius: 14,
                                offset: Offset(0, 5),
                              ),
                            ]
                          : null,
                    ),
                    child: Artwork(
                      thumbs: thumbs,
                      size: artSize,
                      borderRadius: round ? artSize : 10,
                      round: round,
                      icon: round ? Icons.person_rounded : Icons.album_rounded,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: round ? TextAlign.center : TextAlign.start,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontFamily: 'Inter',
                      fontSize: 13.8,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.1,
                      height: 1.2,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: round ? TextAlign.center : TextAlign.start,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontFamily: 'Inter',
                        fontSize: 12.2,
                        fontWeight: FontWeight.w400,
                        height: 1.25,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
