import 'package:material_ui/material_ui.dart';

/// The photo area of one catalogue card. It fills whatever space its parent
/// gives it, so the card keeps the same size while the photo is loading, when
/// it fails to load, and when the item has no photo at all.
class MenuImage extends StatelessWidget {
  const MenuImage({super.key, required this.url, required this.soldOut});

  /// The `image_url` the API sent, used as it is. Null means no photo.
  final String? url;

  /// A sold-out item's photo is dimmed.
  final bool soldOut;

  @override
  Widget build(BuildContext context) {
    final url = this.url;
    final picture = url == null
        ? const _NoPhoto()
        : Image.network(
            url,
            fit: BoxFit.cover,
            // A plain box holds the space until the first frame arrives.
            frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded || frame != null) return child;
              return ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              );
            },
            // A 404 or a dead network looks the same as "no photo".
            errorBuilder: (context, error, stackTrace) => const _NoPhoto(),
          );

    return SizedBox.expand(
      child: soldOut ? Opacity(opacity: 0.4, child: picture) : picture,
    );
  }
}

/// A tinted surface with a muted icon, so it reads as "no photo" rather than
/// as a picture that broke.
class _NoPhoto extends StatelessWidget {
  const _NoPhoto() : super(key: const ValueKey('menu-image-placeholder'));

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return ColoredBox(
      color: colors.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.restaurant_menu,
          size: 40,
          color: colors.onSurfaceVariant.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}
