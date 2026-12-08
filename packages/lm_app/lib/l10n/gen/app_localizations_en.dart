// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Hammasir';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get save => 'Save';

  @override
  String get retry => 'Try again';

  @override
  String get languageLabel => 'Language';

  @override
  String get onboardingTitle => 'Welcome to Hammasir';

  @override
  String get onboardingIntro =>
      'A map, routing, and live location, only between people who have accepted each other.';

  @override
  String get onboardingNote => 'Until you accept, the app connects to nothing.';

  @override
  String get onboardingAccept => 'Accept and start';

  @override
  String get disclosureTitle => 'What this app sends, and where';

  @override
  String get disclosureMap =>
      'Map: as you look at the map, the map tiles for that area are fetched from OpenFreeMap.';

  @override
  String get disclosureSearch =>
      'Search: only when you search, the text you type is sent to Photon and, if needed, Nominatim.';

  @override
  String get disclosureRoute =>
      'Routing: only when you ask for a route, its start and end points are sent to the routing server.';

  @override
  String get disclosureShare =>
      'Your position: only while you have turned on \"location sharing\", your position is sent, encrypted, through the relay, and only the people you accepted can read it.';

  @override
  String get disclosureRelay =>
      'The relay knows your public keys, your id and who you are matched with. It never sees your position, your name, or the names you give to others.';

  @override
  String get searchHint => 'Search for a place';

  @override
  String get peopleTooltip => 'People';

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get myLocationTooltip => 'My location';

  @override
  String incomingBadge(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString new requests',
      one: '1 new request',
    );
    return '$_temp0';
  }

  @override
  String get attributionTooltip => 'Map data sources';

  @override
  String get selectedPoint => 'Selected point';

  @override
  String get mapDestination => 'Destination';

  @override
  String get locationDenied => 'Location permission was not given.';

  @override
  String get locationDeniedForever =>
      'Location access is turned off for this app. Turn it on in the device settings.';

  @override
  String get openDeviceSettings => 'Device settings';

  @override
  String get locationServiceOff => 'The device\'s location service is off.';

  @override
  String get locationUnsupported =>
      'This device or browser cannot give a position.';

  @override
  String get mapLoadFailed =>
      'The map could not be loaded. Check the internet connection.';

  @override
  String get mapCannotDraw =>
      'The map can\'t be shown on this device; a newer graphics driver may help. Sharing your location and your people list still work.';

  @override
  String get shareTitleOff => 'Location sharing is off';

  @override
  String get shareSubtitleOff => 'Nobody can see your position.';

  @override
  String get shareTurnOn => 'Turn on location sharing';

  @override
  String get shareStop => 'Stop';

  @override
  String get shareStopSemantic => 'Stop location sharing';

  @override
  String shareOnTitle(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sharing your position with $countString people',
      one: 'Sharing your position with 1 person',
    );
    return '$_temp0';
  }

  @override
  String get shareOnNobody =>
      'Sharing is on, but you have no people yet, so nobody can see it.';

  @override
  String get shareAddPeople => 'Add people';

  @override
  String shareLineRecipients(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString people are connected now and receiving it.',
      one: '1 person is connected now and receiving it.',
    );
    return '$_temp0';
  }

  @override
  String get shareLineNobodyOnline =>
      'None of them is connected right now, so nothing is being sent.';

  @override
  String get shareLineWaitingRelay =>
      'Waiting for the connection to the relay…';

  @override
  String get shareLineNoPosition => 'The device is not giving a position.';

  @override
  String get shareLineLowBattery =>
      'The battery is low: positions are sent less often.';

  @override
  String get shareExplainTitle => 'Turning on location sharing';

  @override
  String get shareExplainWho =>
      'While it is on, everyone in your people list sees your live position on their own map.';

  @override
  String get shareExplainStop =>
      'Whenever you press Stop it ends at that moment, and your marker is removed from their maps.';

  @override
  String get shareExplainClose =>
      'Closing the app also ends it, and it never turns back on by itself.';

  @override
  String get shareExplainForeground =>
      'On this device, sending pauses while the app is not in front of you.';

  @override
  String get shareExplainBackground =>
      'While sharing is on, even with the screen off, a permanent notification is shown.';

  @override
  String get shareExplainConfirm => 'Turn on';

  @override
  String get shareNoticeTitle => 'Hammasir: location sharing is on';

  @override
  String get shareNoticeText =>
      'Your position is being sent to your people. Open the app to stop.';

  @override
  String get shareFailNoAccount =>
      'No account has been made on this device yet. Check the connection to the relay.';

  @override
  String get relayConnecting => 'Connecting to the relay…';

  @override
  String get relayReconnecting =>
      'The connection to the relay was lost. Trying again…';

  @override
  String get relayNoEndpoint => 'No relay address is set.';

  @override
  String get relayUpdateRequired =>
      'This version of the app no longer works with the relay. Please update the app.';

  @override
  String get relayUpdateAction => 'Get the new version';

  @override
  String get relayAuthFailed => 'The relay does not know this account.';

  @override
  String get relayAuthFailedAction => 'Make a new account';

  @override
  String get relayReplaced => 'This account is connected somewhere else.';

  @override
  String get relayReplacedAction => 'Use it here';

  @override
  String get relayOnline => 'Connected';

  @override
  String get relayStopped => 'Not connected';

  @override
  String get replaceAccountTitle => 'Make a new account?';

  @override
  String get replaceAccountBody =>
      'The old account and all its people are forgotten on this device, and you get a new id. This cannot be undone.';

  @override
  String get peopleTitle => 'People';

  @override
  String get myIdLabel => 'My id';

  @override
  String get myIdHint => 'Give this id to someone you want to be matched with.';

  @override
  String get myIdMissing =>
      'You have no id yet. It is made once the app reaches the relay.';

  @override
  String get copyId => 'Copy id';

  @override
  String get idCopied => 'Id copied.';

  @override
  String get addByIdLabel => 'Add by id';

  @override
  String get addByIdSend => 'Send request';

  @override
  String get idProblemLength => 'An id has 9 characters.';

  @override
  String get idProblemCharacter =>
      'One of these characters is not used in ids.';

  @override
  String get idProblemCheck => 'The id is mistyped: one character is wrong.';

  @override
  String get errOffline => 'You are not connected to the relay.';

  @override
  String get errTimeout => 'The relay did not answer. Try again.';

  @override
  String get errBadId => 'This id is not valid.';

  @override
  String get errSelf => 'This is your own id.';

  @override
  String get errAlreadyMatched => 'You are already matched with this person.';

  @override
  String get errAlreadyAsked => 'You have already sent a request to this id.';

  @override
  String get errBlockedByMe => 'You have blocked this id. Unblock it first.';

  @override
  String errMatchLimit(String max) {
    return 'Your people list is full (at most $max).';
  }

  @override
  String get errRateLimited =>
      'You have sent too many requests. Try again a little later.';

  @override
  String get errNoRequest => 'This request no longer exists.';

  @override
  String get errUnknown => 'That did not work. Try again.';

  @override
  String get requestSent => 'Request sent.';

  @override
  String get sectionIncoming => 'Requests for you';

  @override
  String get sectionPeople => 'People';

  @override
  String get sectionOutgoing => 'Requests you sent';

  @override
  String get sectionBlocked => 'Blocked';

  @override
  String get emptyPeople =>
      'You have no people yet. Enter someone\'s id, or give them yours.';

  @override
  String get incomingExplain =>
      'If you accept, each of you can see the other\'s position, but only while that other person has sharing turned on.';

  @override
  String get outgoingExplain =>
      'The app cannot know whether a request was seen or declined.';

  @override
  String get accept => 'Accept';

  @override
  String get reject => 'Decline';

  @override
  String get block => 'Block';

  @override
  String get unblock => 'Unblock';

  @override
  String get cancelRequest => 'Cancel request';

  @override
  String get remove => 'Remove from people';

  @override
  String personActions(String name) {
    return 'Actions for $name';
  }

  @override
  String get statusOffline => 'Not connected';

  @override
  String get statusOnline => 'Connected, sharing off';

  @override
  String get statusSharing => 'Sharing position';

  @override
  String get statusSharingStale =>
      'Sharing is on, but no recent position has arrived';

  @override
  String get statusUnknown => 'Unknown (you are not connected to the relay)';

  @override
  String statusLastSeen(String age) {
    return 'Last position: $age';
  }

  @override
  String get personShowOnMap => 'Show on map';

  @override
  String get personNoPosition => 'There is no position to show.';

  @override
  String get personRename => 'Rename';

  @override
  String get renameTitle => 'Name for this person';

  @override
  String get renameField => 'Name';

  @override
  String get renameHint =>
      'This name stays on this device only and is never sent to anyone.';

  @override
  String get personSafetyCode => 'Safety code';

  @override
  String get safetyCodeExplain =>
      'Compare this code with the one shown on their device, in person or by phone. If they are the same, nobody is in between.';

  @override
  String removeTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get removeBody =>
      'From this moment they no longer see your position, and you no longer see theirs.';

  @override
  String blockTitle(String name) {
    return 'Block $name?';
  }

  @override
  String get blockBody =>
      'The match ends and they can no longer send you requests.';

  @override
  String get searchTitle => 'Search';

  @override
  String get searchFieldHint => 'Place name or address';

  @override
  String get searchClear => 'Clear';

  @override
  String get searchIdle => 'Type a place name or an address.';

  @override
  String searchTooShort(String min) {
    return 'Type at least $min characters, or press the search key.';
  }

  @override
  String get searchLoading => 'Searching…';

  @override
  String get searchEmpty => 'Nothing was found.';

  @override
  String get searchFailOffline =>
      'The search service cannot be reached. Check the internet connection.';

  @override
  String get searchFailTimeout => 'The search service did not answer in time.';

  @override
  String get searchFailBusy =>
      'The search service is busy. Try again a little later.';

  @override
  String get searchFailRefused =>
      'The search service refused this app\'s request.';

  @override
  String get searchFailUnknown =>
      'The search service\'s answer could not be understood.';

  @override
  String get searchExplainTitle => 'Where your search text goes';

  @override
  String get searchExplainBody =>
      'What you type is sent to Photon and, if needed, Nominatim, so that places can be found. If your position is known, its rough area is sent too, so that nearer results come first.';

  @override
  String get searchExplainConfirm => 'I understand';

  @override
  String routeTo(String name) {
    return 'Route to $name';
  }

  @override
  String get modeCar => 'Car';

  @override
  String get modeMotorcycle => 'Motorcycle';

  @override
  String get modeBicycle => 'Bicycle';

  @override
  String get modeFoot => 'On foot';

  @override
  String get routeLoading => 'Finding a route…';

  @override
  String get routeStart => 'Start';

  @override
  String get routeSteps => 'Steps';

  @override
  String get routeClose => 'Close route';

  @override
  String get routeAllowLocation => 'Allow location';

  @override
  String get routeProblemNoPosition =>
      'Your position is not known, so there is no starting point.';

  @override
  String get routeProblemOffline =>
      'The routing server cannot be reached. Check the internet connection.';

  @override
  String get routeProblemTimeout =>
      'The routing server did not answer in time.';

  @override
  String get routeProblemBusy =>
      'The routing server is busy. Try again a little later.';

  @override
  String get routeProblemOutsideCoverage =>
      'This point is far from any road, or outside the routing server\'s area.';

  @override
  String get routeProblemNoRoute =>
      'No route was found between these two points for this way of travelling.';

  @override
  String get routeProblemNoEngine =>
      'No routing server is set up. Enter its address in the settings.';

  @override
  String get routeProblemUnknown =>
      'The routing server\'s answer could not be understood.';

  @override
  String get openSettings => 'Open settings';

  @override
  String navRemaining(String distance, String duration) {
    return '$distance · $duration left';
  }

  @override
  String get navWaiting => 'Waiting for a position…';

  @override
  String get navContinue => 'Continue to the destination';

  @override
  String get navRerouting => 'Finding a new route…';

  @override
  String get navRerouteFailed =>
      'No new route was found. The old one is still shown.';

  @override
  String get navArrived => 'You have arrived.';

  @override
  String get navStop => 'End navigation';

  @override
  String get navRecenter => 'Back to my position';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get sectionRelay => 'Relay';

  @override
  String relayStatusLabel(String status) {
    return 'Status: $status';
  }

  @override
  String get relayAddressLabel => 'Relay address';

  @override
  String get relayAddressHelp =>
      'Leave empty to use this build\'s own address.';

  @override
  String get relayAddressInvalid =>
      'The address must start with wss:// or ws://.';

  @override
  String get saved => 'Saved.';

  @override
  String get relayTest => 'Test connection';

  @override
  String relayTestOk(String ms) {
    return 'Round trip: $ms ms';
  }

  @override
  String get relayTestFail => 'No answer came back.';

  @override
  String get sectionRouting => 'Routing server';

  @override
  String get routingAddressLabel => 'Routing server address (Valhalla)';

  @override
  String get routingAddressHelp =>
      'Public demo servers are not meant for a published app. Enter the address of your own server.';

  @override
  String get routingAddressInvalid =>
      'The address must start with https:// or http://.';

  @override
  String get sectionAbout => 'About';

  @override
  String aboutVersion(String version) {
    return 'Version $version';
  }

  @override
  String get aboutData =>
      'Map data: © OpenStreetMap contributors (ODbL licence). Tiles and map style: OpenFreeMap, built on OpenMapTiles. Search: Photon and Nominatim.';

  @override
  String get aboutOsm => 'OpenStreetMap copyright';

  @override
  String get aboutLicenses => 'Software package licences';

  @override
  String get sectionPrivacy => 'Privacy';

  @override
  String get privacyDevice =>
      'On this device: your private keys, the names you gave to people, the ids you sent requests to, and your settings.';

  @override
  String get privacyRelay =>
      'On the relay: your public keys and id, your people list, requests and blocks. A position is never kept there.';

  @override
  String get privacyKeysBrowser =>
      'On this device the keys are kept in the app\'s or browser\'s own storage, and are as safe as that storage.';

  @override
  String get sectionDanger => 'Delete account';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountBody =>
      'Your account is erased from the relay, your people lose you, and the keys and data on this device are deleted. This cannot be undone.';

  @override
  String get deleteAccountCheck => 'I know this cannot be undone';

  @override
  String get deleteAccountConfirm => 'Delete for ever';

  @override
  String get deleteFailOffline =>
      'You are not connected to the relay, so the account was not deleted.';

  @override
  String get deleteFailTimeout =>
      'The relay did not answer, so the account was not deleted.';

  @override
  String get deleteFailUnknown => 'The account could not be deleted.';
}
