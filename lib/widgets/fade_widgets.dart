import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/fade_theme.dart';

class FadeImage extends StatelessWidget {
  const FadeImage({
    super.key,
    required this.url,
    this.height = 140,
    this.width,
    this.fit = BoxFit.cover,
    this.borderRadius = 14,
  });

  final String url;
  final double height;
  final double? width;
  final BoxFit fit;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      height: height,
      width: width,
      color: FadeTheme.surface,
      alignment: Alignment.center,
      child: const Icon(Icons.content_cut, color: FadeTheme.gold, size: 30),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: url.isEmpty
          ? placeholder
          : CachedNetworkImage(
              imageUrl: url,
              height: height,
              width: width,
              fit: fit,
              placeholder: (context, url) => placeholder,
              errorWidget: (context, url, error) => placeholder,
            ),
    );
  }
}

class FadeEmptyState extends StatelessWidget {
  const FadeEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.content_cut,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: FadeTheme.gold),
            const SizedBox(height: 14),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(color: FadeTheme.muted, height: 1.4),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class FadeSectionTitle extends StatelessWidget {
  const FadeSectionTitle(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class FadeMenuDestination {
  const FadeMenuDestination(this.label, this.icon);

  final String label;
  final IconData icon;
}

class FadeNavigationDrawer extends StatelessWidget {
  const FadeNavigationDrawer({
    super.key,
    required this.roleName,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
  });

  final String roleName;
  final List<FadeMenuDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      width: 300,
      backgroundColor: FadeTheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'FADE',
                    style: TextStyle(
                      color: FadeTheme.gold,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '$roleName WORKSPACE',
                    style: const TextStyle(
                      color: FadeTheme.muted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFF35332F)),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: destinations.length,
                itemBuilder: (context, index) {
                  final destination = destinations[index];
                  final selected = index == selectedIndex;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: ListTile(
                      selected: selected,
                      selectedTileColor: FadeTheme.gold.withValues(alpha: 0.13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Icon(
                        destination.icon,
                        color: selected ? FadeTheme.gold : FadeTheme.muted,
                      ),
                      title: Text(
                        destination.label,
                        style: TextStyle(
                          color: selected ? Colors.white : FadeTheme.muted,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onSelected(index);
                      },
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1, color: Color(0xFF35332F)),
            const Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'Premium grooming. Thoughtfully managed.',
                style: TextStyle(color: FadeTheme.muted, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget fadeStreamError(Object? error) => Center(
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: Text(
      'Could not load Fade data: $error',
      textAlign: TextAlign.center,
      style: const TextStyle(color: Colors.redAccent),
    ),
  ),
);

String displayDate(String? value) {
  if (value == null || value.length != 8) return value ?? '';
  return '${value.substring(6, 8)}/${value.substring(4, 6)}/${value.substring(0, 4)}';
}

String displayTime(String? value) {
  if (value == null || value.length != 4) return value ?? '';
  final hour = int.tryParse(value.substring(0, 2)) ?? 0;
  final minute = value.substring(2, 4);
  final suffix = hour >= 12 ? 'PM' : 'AM';
  final displayHour = hour % 12 == 0 ? 12 : hour % 12;
  return '$displayHour:$minute $suffix';
}
