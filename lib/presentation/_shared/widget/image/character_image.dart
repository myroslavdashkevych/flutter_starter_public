import 'dart:async';

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

/// Retries a failed download, because the demo image host answers 429 to a
/// burst of requests (`retry-after: 10`) and a visible image would otherwise
/// stay broken until it is rebuilt.
class CharacterImage extends StatefulWidget {
  const CharacterImage({
    required this.url,
    this.borderRadius,
    this.cacheManager,
    super.key,
  });

  final String url;

  /// Rounds the corners of the image and of its placeholder.
  final BorderRadius? borderRadius;

  /// Replaces the default cache manager in tests.
  final BaseCacheManager? cacheManager;

  static const retryDelay = Duration(seconds: 10);
  static const maxRetries = 3;

  @override
  State<CharacterImage> createState() => _CharacterImageState();
}

class _CharacterImageState extends State<CharacterImage> {
  int _retries = 0;
  Timer? _retryTimer;

  @override
  void didUpdateWidget(CharacterImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _retryTimer?.cancel();
      _retryTimer = null;
      _retries = 0;
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    super.dispose();
  }

  void _scheduleRetry() {
    _retryTimer ??= Timer(CharacterImage.retryDelay, () {
      setState(() {
        _retries++;
        _retryTimer = null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final image = ColoredBox(
      color: colorScheme.surfaceContainerHighest,
      child: CachedNetworkImage(
        // A new key starts a new download: a failed one is not kept in memory.
        key: ValueKey(_retries),
        imageUrl: widget.url,
        cacheManager: widget.cacheManager,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          if (_retries < CharacterImage.maxRetries) {
            _scheduleRetry();
            return const SizedBox.shrink();
          }
          return Icon(Icons.broken_image_outlined, color: colorScheme.outline);
        },
      ),
    );
    final borderRadius = widget.borderRadius;
    if (borderRadius == null) return image;
    return ClipRRect(borderRadius: borderRadius, child: image);
  }
}
