import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/ui/format.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/route/route_panel.dart';
import 'package:lm_app/src/ui/texts.dart';

/// The instruction at the top of the map while navigating: what to do
/// next, how much is left, and whether a new route is being looked for.
class NavBanner extends ConsumerWidget {
  const NavBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nav = ref.watch(navProvider);
    if (!nav.active) return const SizedBox.shrink();
    final l10n = context.l10n;
    final fmt = Fmt.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final progress = nav.progress;
    final next = nav.nextManeuver;

    final IconData icon;
    final String instruction;
    if (nav.arrived) {
      icon = Icons.flag;
      instruction = l10n.navArrived;
    } else if (progress == null) {
      icon = Icons.location_searching;
      instruction = l10n.navWaiting;
    } else if (next == null) {
      icon = Icons.straight;
      instruction = l10n.navContinue;
    } else {
      icon = maneuverIcon(next.kind);
      instruction = fmt.guidance(
        next,
        distanceMeters: progress.distanceToNextManeuver,
      );
    }
    final ink = scheme.onPrimary;
    return Card(
      key: const ValueKey('nav-banner'),
      color: scheme.primary,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: ink, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      instruction,
                      key: const ValueKey('nav-instruction'),
                      style: theme.textTheme.titleMedium?.copyWith(color: ink),
                    ),
                  ),
                  if (progress != null && !nav.arrived)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        l10n.navRemaining(
                          fmt.distance(progress.remainingMeters),
                          fmt.duration(progress.remainingSeconds),
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(color: ink),
                      ),
                    ),
                  if (nav.rerouting)
                    _Line(
                      key: const ValueKey('nav-rerouting'),
                      icon: Icons.sync,
                      text: l10n.navRerouting,
                      color: ink,
                    )
                  else if (nav.rerouteFailed)
                    _Line(
                      key: const ValueKey('nav-reroute-failed'),
                      icon: Icons.warning_amber,
                      text: l10n.navRerouteFailed,
                      color: ink,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({
    required this.icon,
    required this.text,
    required this.color,
    super.key,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: color),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The button that ends navigation, at the bottom of the map.
class NavStopBar extends ConsumerWidget {
  const NavStopBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final arrived = ref.watch(navProvider.select((n) => n.arrived));
    final core = ref.read(appCoreProvider);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: FilledButton.icon(
          key: const ValueKey('nav-stop'),
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: () {
            core.nav.stop();
            // After arriving there is nothing left to preview.
            if (arrived) core.route.clear();
          },
          icon: const Icon(Icons.close),
          label: Text(context.l10n.navStop),
        ),
      ),
    );
  }
}
