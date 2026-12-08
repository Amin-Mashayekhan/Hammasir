import 'package:lm_core/src/geo/geo.dart';
import 'package:meta/meta.dart';

/// A position of a match as it arrived through the relay.
@immutable
class PeerFix {
  const PeerFix({
    required this.point,
    required this.accuracyMeters,
    required this.serverAtMs,
    required this.nextSeconds,
    this.speedMps,
    this.headingDegrees,
  });

  final GeoPoint point;
  final double accuracyMeters;
  final double? speedMps;
  final double? headingDegrees;

  /// When the relay received it, on the relay's clock. Age is computed from
  /// this, never from the sender's own clock: phone clocks differ and can be
  /// changed by their owners.
  final int serverAtMs;

  /// How many seconds the sender expected to wait before the next one.
  final int nextSeconds;

  @override
  bool operator ==(Object other) =>
      other is PeerFix &&
      other.point == point &&
      other.accuracyMeters == accuracyMeters &&
      other.speedMps == speedMps &&
      other.headingDegrees == headingDegrees &&
      other.serverAtMs == serverAtMs &&
      other.nextSeconds == nextSeconds;

  @override
  int get hashCode => Object.hash(
    point,
    accuracyMeters,
    speedMps,
    headingDegrees,
    serverAtMs,
    nextSeconds,
  );
}

/// What is known about one match. Changed only through [onPresence] and
/// [onFix], so every transition is in one place and testable.
@immutable
class PeerState {
  const PeerState({this.online = false, this.sharing = false, this.lastFix});

  final bool online;
  final bool sharing;
  final PeerFix? lastFix;

  /// The relay reported a change of connection or sharing.
  ///
  /// - Online and **not** sharing: the last position is forgotten at once.
  ///   Switching sharing off means "do not show me any more", and that
  ///   includes the last point.
  /// - Offline: the last position is kept. The app cannot tell "closed the
  ///   app" from "lost the network", so it keeps showing where the match was
  ///   last seen, marked as old.
  PeerState onPresence({required bool online, required bool sharing}) {
    if (!online) return PeerState(lastFix: lastFix);
    if (!sharing) return const PeerState(online: true);
    return PeerState(online: true, sharing: true, lastFix: lastFix);
  }

  /// A position arrived. A position proves the sender is online and sharing,
  /// so it also repairs a missed presence message. An older one is ignored.
  PeerState onFix(PeerFix fix) {
    final previous = lastFix;
    if (previous != null && fix.serverAtMs < previous.serverAtMs) return this;
    return PeerState(online: true, sharing: true, lastFix: fix);
  }

  @override
  bool operator ==(Object other) =>
      other is PeerState &&
      other.online == online &&
      other.sharing == sharing &&
      other.lastFix == lastFix;

  @override
  int get hashCode => Object.hash(online, sharing, lastFix);
}

/// The status line of a match in the people list.
enum PeerStatus {
  /// No connection to the relay. Either the app is closed or it has no
  /// network; the app does not pretend to know which.
  offline,

  /// Connected, sharing switched off.
  online,

  /// Sharing, and the position on screen is current.
  sharing,

  /// Sharing, but nothing has arrived for longer than expected.
  sharingStale,
}

/// What the screens show for one match at one moment.
@immutable
class PeerView {
  const PeerView({required this.status, this.fix, this.age});

  final PeerStatus status;

  /// The position to draw, or null when no marker may be drawn.
  final PeerFix? fix;

  /// Age of [fix]; null when there is no marker.
  final Duration? age;

  bool get hasMarker => fix != null;

  /// Whether the marker must be drawn greyed with its age next to it.
  bool get markerIsOld => fix != null && status != PeerStatus.sharing;
}

/// The shortest silence after which a sharing match is shown as old.
const Duration minimumStaleAfter = Duration(seconds: 60);

/// Slack added to the sender's own announced interval.
const Duration staleGrace = Duration(seconds: 30);

/// How long after a position the marker counts as current.
///
/// The sender says in every message when it expects to send the next one
/// (`nx`): a parked sender reports once a minute, so a fixed 60 s limit would
/// make its marker flicker between current and old.
Duration staleAfter(int nextSeconds) {
  final announced = Duration(seconds: nextSeconds < 0 ? 0 : nextSeconds);
  final withGrace = announced + staleGrace;
  return withGrace > minimumStaleAfter ? withGrace : minimumStaleAfter;
}

/// Maps the facts about a match to what is shown at [serverNowMs] (the
/// relay's clock as estimated by the app).
PeerView viewOf(PeerState state, int serverNowMs) {
  final fix = state.lastFix;
  Duration? age;
  if (fix != null) {
    final ms = serverNowMs - fix.serverAtMs;
    // A negative age means the clock estimate moved; show "now", not a
    // nonsense negative duration.
    age = Duration(milliseconds: ms < 0 ? 0 : ms);
  }
  if (!state.online) {
    return PeerView(status: PeerStatus.offline, fix: fix, age: age);
  }
  if (!state.sharing) return const PeerView(status: PeerStatus.online);
  if (fix == null) return const PeerView(status: PeerStatus.sharing);
  final stale = age! > staleAfter(fix.nextSeconds);
  return PeerView(
    status: stale ? PeerStatus.sharingStale : PeerStatus.sharing,
    fix: fix,
    age: age,
  );
}
