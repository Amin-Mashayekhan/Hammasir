import 'package:flutter/material.dart';
import 'package:lm_app/src/people/people_controller.dart';
import 'package:lm_app/src/platform/map_surface.dart';
import 'package:lm_app/src/ui/format.dart';
import 'package:lm_app/src/ui/texts.dart';
import 'package:lm_core/lm_core.dart';

/// The ids of what the home screen draws on the map.
abstract final class MapIds {
  static const String me = 'me';
  static const String destination = 'destination';
  static const String route = 'route';

  static String peer(String userId) => 'peer:$userId';
}

/// Decides what is drawn on top of the base map. A pure function of the
/// app's state, so the rules are tested without a map:
/// - a person gets a marker only while matched and only when the core says
///   a marker may be drawn for them;
/// - a marker that is not current is drawn as old, with its age;
/// - the device's own dot is drawn last, on top of everything.
MapScene buildMapScene({
  required PeopleState people,
  required Map<String, PeerView> peers,
  required Color routeColor,
  GeoPoint? me,
  RoutePlan? route,
  GeoPoint? destination,
  void Function(String userId)? onPeerTap,
}) {
  final markers = <MapMarker>[
    if (destination != null)
      MapMarker(
        id: MapIds.destination,
        point: destination,
        size: DestinationMarker.size,
        child: const DestinationMarker(),
      ),
    for (final person in people.matches)
      if (peers[person.userId] case final view?)
        if (view.fix case final fix?)
          MapMarker(
            id: MapIds.peer(person.userId),
            point: fix.point,
            size: PeerMarker.size,
            child: PeerMarker(
              name: people.nameOf(person.userId),
              label: markerLabel(people, person.userId),
              old: view.markerIsOld,
              age: view.age,
              onTap: onPeerTap == null ? null : () => onPeerTap(person.userId),
            ),
          ),
    if (me != null)
      MapMarker(
        id: MapIds.me,
        point: me,
        size: MeMarker.size,
        child: const MeMarker(),
      ),
  ];
  final shape = route?.shape ?? const <GeoPoint>[];
  return MapScene(
    markers: markers,
    lines: [
      if (shape.length >= 2)
        MapLine(id: MapIds.route, points: shape, color: routeColor, width: 6),
    ],
  );
}

/// The one or two characters written inside a person's marker: the first
/// character of the name the user gave, else the start of the id.
String markerLabel(PeopleState people, String userId) {
  final nickname = people.nicknames[userId]?.trim() ?? '';
  if (nickname.isNotEmpty) return nickname.characters.first;
  return userId.length <= 2 ? userId : userId.substring(0, 2);
}

/// A matched person on the map. An old position is told apart by more
/// than colour: it carries a clock sign and its age in words.
class PeerMarker extends StatelessWidget {
  const PeerMarker({
    required this.name,
    required this.label,
    required this.old,
    this.age,
    this.onTap,
    super.key,
  });

  static const Size size = Size(120, 84);

  final String name;
  final String label;
  final bool old;
  final Duration? age;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final age = this.age;
    final ageText = old && age != null ? Fmt.of(context).ago(age) : null;
    final status = !old
        ? l10n.statusSharing
        : ageText == null
        ? l10n.statusOffline
        : l10n.statusLastSeen(ageText);
    final fill = old ? scheme.surfaceContainerHighest : scheme.primary;
    final ink = old ? scheme.onSurfaceVariant : scheme.onPrimary;
    return Tooltip(
      message: '$name · $status',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: fill,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: old ? scheme.outline : scheme.surface,
                    width: 3,
                  ),
                  boxShadow: const [
                    BoxShadow(color: Color(0x40000000), blurRadius: 4),
                  ],
                ),
                child: Text(
                  label,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (old)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.history, size: 14, color: scheme.onSurface),
                      if (ageText != null) ...[
                        const SizedBox(width: 4),
                        Text(
                          ageText,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// This device's own position.
class MeMarker extends StatelessWidget {
  const MeMarker({super.key});

  static const Size size = Size(48, 48);

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.myLocationTooltip,
    child: Center(
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: const Color(0xFF1A73E8),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFFFFFF), width: 3),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 4)],
        ),
      ),
    ),
  );
}

/// Where the route on screen ends.
class DestinationMarker extends StatelessWidget {
  const DestinationMarker({super.key});

  static const Size size = Size(48, 48);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: context.l10n.mapDestination,
      child: Center(
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: scheme.error,
            shape: BoxShape.circle,
            border: Border.all(color: scheme.surface, width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x55000000), blurRadius: 4),
            ],
          ),
          child: Icon(Icons.flag, color: scheme.onError, size: 20),
        ),
      ),
    );
  }
}
