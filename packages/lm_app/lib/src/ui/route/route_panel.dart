import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/route/route_controller.dart';
import 'package:lm_app/src/ui/format.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/texts.dart';
import 'package:lm_app/src/ui/theme.dart';
import 'package:lm_core/lm_core.dart';

/// The sign for a kind of maneuver. Left and right are never mirrored for
/// a right-to-left language: a right turn is a right turn.
IconData maneuverIcon(ManeuverKind kind) => switch (kind) {
  ManeuverKind.depart => Icons.navigation,
  ManeuverKind.arrive ||
  ManeuverKind.arriveRight ||
  ManeuverKind.arriveLeft => Icons.flag,
  ManeuverKind.nameChange ||
  ManeuverKind.continueStraight ||
  ManeuverKind.keepStraight ||
  ManeuverKind.rampStraight ||
  ManeuverKind.other => Icons.straight,
  ManeuverKind.slightRight => Icons.turn_slight_right,
  ManeuverKind.right => Icons.turn_right,
  ManeuverKind.sharpRight => Icons.turn_sharp_right,
  ManeuverKind.uTurn => Icons.u_turn_left,
  ManeuverKind.sharpLeft => Icons.turn_sharp_left,
  ManeuverKind.left => Icons.turn_left,
  ManeuverKind.slightLeft => Icons.turn_slight_left,
  ManeuverKind.rampRight || ManeuverKind.exitRight => Icons.ramp_right,
  ManeuverKind.rampLeft || ManeuverKind.exitLeft => Icons.ramp_left,
  ManeuverKind.keepRight => Icons.fork_right,
  ManeuverKind.keepLeft => Icons.fork_left,
  ManeuverKind.merge ||
  ManeuverKind.mergeRight ||
  ManeuverKind.mergeLeft => Icons.merge,
  ManeuverKind.roundaboutEnter ||
  ManeuverKind.roundaboutExit => Icons.roundabout_right,
  ManeuverKind.ferryEnter || ManeuverKind.ferryExit => Icons.directions_boat,
};

IconData travelModeIcon(TravelMode mode) => switch (mode) {
  TravelMode.car => Icons.directions_car,
  TravelMode.motorcycle => Icons.two_wheeler,
  TravelMode.bicycle => Icons.directions_bike,
  TravelMode.foot => Icons.directions_walk,
};

/// The route to the chosen place before the journey starts: how to travel,
/// how far and how long, and the button that starts navigation.
class RoutePanel extends ConsumerWidget {
  const RoutePanel({
    required this.onAllowLocation,
    required this.onOpenSettings,
    super.key,
  });

  final VoidCallback onAllowLocation;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final route = ref.watch(routeProvider);
    final destination = route.destination;
    if (destination == null) return const SizedBox.shrink();
    final core = ref.read(appCoreProvider);
    final l10n = context.l10n;
    final fmt = Fmt.of(context);
    final text = Theme.of(context).textTheme;
    final plan = route.plan;
    final problem = route.problem ?? RouteProblem.unknown;
    return Card(
      key: const ValueKey('route-panel'),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.routeTo(destination.name),
                      style: text.titleMedium,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('route-close'),
                  tooltip: l10n.routeClose,
                  onPressed: core.route.clear,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (destination.detail.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12, bottom: 4),
                child: Text(destination.detail, style: text.bodySmall),
              ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final mode in TravelMode.values)
                        ChoiceChip(
                          key: ValueKey('mode-${mode.name}'),
                          avatar: Icon(travelModeIcon(mode), size: 18),
                          showCheckmark: false,
                          label: Text(l10n.travelMode(mode)),
                          selected: mode == route.mode,
                          onSelected: (_) =>
                              unawaited(core.route.setMode(mode)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  switch (route.phase) {
                    RoutePhase.idle => const SizedBox.shrink(),
                    RoutePhase.loading => Semantics(
                      liveRegion: true,
                      child: Row(
                        children: [
                          const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(l10n.routeLoading)),
                        ],
                      ),
                    ),
                    RoutePhase.failed => _Failed(
                      problem: problem,
                      onRetry: () => unawaited(core.route.retry()),
                      onAllowLocation: onAllowLocation,
                      onOpenSettings: onOpenSettings,
                    ),
                    RoutePhase.ready when plan != null => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            '${fmt.distance(plan.lengthMeters)} · '
                            '${fmt.duration(plan.durationSeconds)}',
                            key: const ValueKey('route-summary'),
                            style: text.titleLarge,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            FilledButton.icon(
                              key: const ValueKey('route-start'),
                              onPressed: () =>
                                  core.nav.start(plan, destination),
                              icon: const Icon(Icons.navigation),
                              label: Text(l10n.routeStart),
                            ),
                            OutlinedButton.icon(
                              key: const ValueKey('route-steps'),
                              onPressed: () =>
                                  unawaited(showRouteSteps(context, plan)),
                              icon: const Icon(Icons.list),
                              label: Text(l10n.routeSteps),
                            ),
                          ],
                        ),
                      ],
                    ),
                    RoutePhase.ready => const SizedBox.shrink(),
                  },
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({
    required this.problem,
    required this.onRetry,
    required this.onAllowLocation,
    required this.onOpenSettings,
  });

  final RouteProblem problem;
  final VoidCallback onRetry;
  final VoidCallback onAllowLocation;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          liveRegion: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.routeProblem(problem),
                  key: const ValueKey('route-problem'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (problem == RouteProblem.noPosition)
              FilledButton.tonal(
                onPressed: onAllowLocation,
                child: Text(l10n.routeAllowLocation),
              ),
            if (problem == RouteProblem.noEngine)
              FilledButton.tonal(
                key: const ValueKey('route-open-settings'),
                onPressed: onOpenSettings,
                child: Text(l10n.openSettings),
              )
            else
              OutlinedButton(
                key: const ValueKey('route-retry'),
                onPressed: onRetry,
                child: Text(l10n.retry),
              ),
          ],
        ),
      ],
    );
  }
}

/// The turn-by-turn list of [plan], in a sheet over the map.
Future<void> showRouteSteps(BuildContext context, RoutePlan plan) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: AppTheme.pageWidth),
      builder: (context) {
        final l10n = context.l10n;
        final fmt = Fmt.of(context);
        return SafeArea(
          child: FractionallySizedBox(
            heightFactor: 0.7,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            l10n.routeSteps,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: l10n.close,
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: plan.maneuvers.length,
                    itemBuilder: (context, index) {
                      final maneuver = plan.maneuvers[index];
                      return ListTile(
                        leading: Icon(maneuverIcon(maneuver.kind)),
                        title: Text(fmt.guidance(maneuver)),
                        subtitle: maneuver.lengthMeters > 0
                            ? Text(fmt.distance(maneuver.lengthMeters))
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
