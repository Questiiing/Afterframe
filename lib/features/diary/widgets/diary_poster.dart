import 'package:core/models/image_type.dart';
import 'package:flutter/material.dart';

import '../../../shared/widgets/cached_image.dart';

/// Poster with a deterministic gradient fallback, so a title without art still
/// reads as a card rather than a hole.
class DiaryPoster extends StatelessWidget {
  const DiaryPoster({
    required this.title,
    this.imageType,
    this.imageId,
    this.url,
    this.initialSize = 30,
    this.child,
    super.key,
  });

  final String title;

  /// Cache folder / key of the cover; both are set for a real item.
  final ImageType? imageType;
  final String? imageId;

  final String? url;
  final double initialSize;

  /// Painted over the art (badges).
  final Widget? child;

  static const List<List<Color>> _palette = <List<Color>>[
    <Color>[Color(0xFFC2410C), Color(0xFF43210F)],
    <Color>[Color(0xFF1D4ED8), Color(0xFF111C3A)],
    <Color>[Color(0xFF0F766E), Color(0xFF062E2B)],
    <Color>[Color(0xFF7C2D12), Color(0xFF241109)],
    <Color>[Color(0xFF4D7C0F), Color(0xFF1A2E05)],
    <Color>[Color(0xFF9F1239), Color(0xFF3B0518)],
    <Color>[Color(0xFFA16207), Color(0xFF33230A)],
    <Color>[Color(0xFF6D28D9), Color(0xFF1E1046)],
    <Color>[Color(0xFF0369A1), Color(0xFF08243D)],
    <Color>[Color(0xFFB45309), Color(0xFF3F2410)],
  ];

  /// Stable per title, so the same film keeps the same colour between builds.
  static List<Color> gradientFor(String name) {
    int hash = 0;
    for (final int unit in name.codeUnits) {
      hash = (hash * 31 + unit) % 997;
    }
    return _palette[hash % _palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final List<Color> colors = gradientFor(title);
    final Widget fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Center(
        child: Text(
          title.isEmpty ? '?' : title.substring(0, 1),
          style: TextStyle(
            color: Colors.white,
            fontSize: initialSize,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );

    final String? imageUrl = url;
    final ImageType? type = imageType;
    final Widget image = (imageUrl == null || imageUrl.isEmpty || type == null)
        ? fallback
        : CachedImage(
            imageType: type,
            imageId: imageId ?? title,
            remoteUrl: imageUrl,
            fit: BoxFit.cover,
            memCacheWidth: kPosterDecodeWidth,
            placeholder: fallback,
            errorWidget: fallback,
          );

    return ClipRRect(
      borderRadius: BorderRadius.circular(0),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          image,
          ?child,
        ],
      ),
    );
  }
}

/// Small pill drawn on top of a poster ("剧集", "重看 ×2").
class DiaryPosterBadge extends StatelessWidget {
  const DiaryPosterBadge({
    required this.text,
    this.alignment = Alignment.topLeft,
    super.key,
  });

  final String text;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.all(7),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
        ),
      ),
    );
  }
}
