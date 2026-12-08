import 'package:flutter/widgets.dart';
import 'package:lm_app/l10n/gen/app_localizations.dart';
import 'package:lm_app/src/app_core.dart';
import 'package:lm_app/src/people/people_controller.dart';
import 'package:lm_app/src/platform/location_source.dart';
import 'package:lm_app/src/realtime/relay_client.dart';
import 'package:lm_app/src/route/route_controller.dart';
import 'package:lm_app/src/search/place_search.dart';
import 'package:lm_app/src/settings/settings_controller.dart';
import 'package:lm_app/src/ui/format.dart';
import 'package:lm_core/lm_core.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

/// The sentence for each value the state layer can report. One place, so
/// that no value is forgotten: every `switch` here is exhaustive.
extension StateTexts on AppLocalizations {
  /// A language's own name; not translated, so not in the text files.
  String languageName(AppLanguage language) => switch (language) {
    AppLanguage.fa => 'فارسی',
    AppLanguage.ar => 'العربية',
    AppLanguage.en => 'English',
  };

  String peopleError(PeopleError error, Fmt fmt) => switch (error) {
    PeopleError.offline => errOffline,
    PeopleError.timeout => errTimeout,
    PeopleError.badId => errBadId,
    PeopleError.self => errSelf,
    PeopleError.alreadyMatched => errAlreadyMatched,
    PeopleError.alreadyAsked => errAlreadyAsked,
    PeopleError.blockedByMe => errBlockedByMe,
    PeopleError.matchLimit => errMatchLimit(fmt.digits('$maxMatches')),
    PeopleError.rateLimited => errRateLimited,
    PeopleError.noRequest => errNoRequest,
    PeopleError.unknown => errUnknown,
  };

  /// The hint under the id field, or null when there is nothing to say.
  String? idProblem(UserIdProblem? problem) => switch (problem) {
    null || UserIdProblem.empty => null,
    UserIdProblem.wrongLength => idProblemLength,
    UserIdProblem.badCharacter => idProblemCharacter,
    UserIdProblem.badCheck => idProblemCheck,
  };

  /// Why the device gives no position, or null when it may.
  String? locationProblem(LocationAccess access) => switch (access) {
    LocationAccess.granted => null,
    LocationAccess.denied => locationDenied,
    LocationAccess.deniedForever => locationDeniedForever,
    LocationAccess.serviceOff => locationServiceOff,
    LocationAccess.unsupported => locationUnsupported,
  };

  String searchFailure(SearchFailure failure) => switch (failure) {
    SearchFailure.offline => searchFailOffline,
    SearchFailure.timeout => searchFailTimeout,
    SearchFailure.busy => searchFailBusy,
    SearchFailure.refused => searchFailRefused,
    SearchFailure.unknown => searchFailUnknown,
  };

  String routeProblem(RouteProblem problem) => switch (problem) {
    RouteProblem.noPosition => routeProblemNoPosition,
    RouteProblem.offline => routeProblemOffline,
    RouteProblem.timeout => routeProblemTimeout,
    RouteProblem.busy => routeProblemBusy,
    RouteProblem.outsideCoverage => routeProblemOutsideCoverage,
    RouteProblem.noRoute => routeProblemNoRoute,
    RouteProblem.noEngine => routeProblemNoEngine,
    RouteProblem.unknown => routeProblemUnknown,
  };

  String travelMode(TravelMode mode) => switch (mode) {
    TravelMode.car => modeCar,
    TravelMode.motorcycle => modeMotorcycle,
    TravelMode.bicycle => modeBicycle,
    TravelMode.foot => modeFoot,
  };

  String accountError(AccountError error) => switch (error) {
    AccountError.offline => deleteFailOffline,
    AccountError.timeout => deleteFailTimeout,
    AccountError.unknown => deleteFailUnknown,
  };

  /// One line for where the connection to the relay stands.
  String relayStatus(RelayStatus status) => switch (status.phase) {
    RelayPhase.online => relayOnline,
    RelayPhase.connecting || RelayPhase.handshaking =>
      status.attempt == 0 ? relayConnecting : relayReconnecting,
    RelayPhase.waiting => relayReconnecting,
    RelayPhase.stopped => switch (status.halt) {
      RelayHalt.none || RelayHalt.notStarted => relayStopped,
      RelayHalt.noEndpoint => relayNoEndpoint,
      RelayHalt.updateRequired => relayUpdateRequired,
      RelayHalt.authFailed => relayAuthFailed,
      RelayHalt.replaced => relayReplaced,
    },
  };

  /// The status line of a match. While this device is cut off from the
  /// relay nothing is known about anyone, and the line says so.
  String peerStatus(PeerView? view, Fmt fmt, {required bool relayOnline}) {
    final age = view?.age;
    final seen = view != null && view.markerIsOld && age != null
        ? statusLastSeen(fmt.ago(age))
        : null;
    final status = !relayOnline || view == null
        ? statusUnknown
        : switch (view.status) {
            PeerStatus.offline => statusOffline,
            PeerStatus.online => statusOnline,
            PeerStatus.sharing => statusSharing,
            PeerStatus.sharingStale => statusSharingStale,
          };
    return seen == null ? status : '$status · $seen';
  }
}
