import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/app_core.dart';
import 'package:lm_app/src/config.dart';
import 'package:lm_app/src/location/location_hub.dart';
import 'package:lm_app/src/platform/location_source.dart';
import 'package:lm_app/src/platform/map_surface.dart';
import 'package:lm_app/src/search/place_search.dart';
import 'package:lm_app/src/share/share_engine.dart';
import 'package:lm_app/src/ui/format.dart';
import 'package:lm_app/src/ui/home/connection_banner.dart';
import 'package:lm_app/src/ui/home/nav_overlay.dart';
import 'package:lm_app/src/ui/home/share_bar.dart';
import 'package:lm_app/src/ui/map/map_scene.dart';
import 'package:lm_app/src/ui/people/people_screen.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/route/route_panel.dart';
import 'package:lm_app/src/ui/search/search_screen.dart';
import 'package:lm_app/src/ui/settings/settings_screen.dart';
import 'package:lm_app/src/ui/texts.dart';
import 'package:lm_app/src/ui/theme.dart';
import 'package:lm_app/src/ui/widgets/common.dart';
import 'package:lm_core/lm_core.dart';

/// Whose data the base map shows, in the words the tile service asks
/// for. The same in every language. The screen draws this line itself (a
/// tap opens the licence page), so the map surface draws no second one.
const String mapAttribution =
    'OpenFreeMap © OpenMapTiles · Data from OpenStreetMap';

/// The map with everything on top of it: search, people, the sharing
/// switch, the route to a place and navigation along it.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  /// What the map itself needs from the sensor while it is on screen.
  static const LocationDemand _demand = LocationDemand(
    effort: LocationEffort.high,
    interval: Duration(seconds: 5),
  );

  late final AppCore _core;
  late final GeoPoint _initialCenter;
  late final double _initialZoom;

  LocationLease? _lease;
  bool _inFront = true;

  /// The map has shown the device's position once; it does not jump there
  /// on its own again.
  bool _centredOnMe = false;
  bool _movedByUser = false;

  /// While navigating, the map keeps the traveller in view until the user
  /// moves it.
  bool _follow = true;

  /// What is wrong with the map, if anything; shown above the map.
  _MapTrouble? _mapTrouble;

  @override
  void initState() {
    super.initState();
    _core = ref.read(appCoreProvider);
    final known = _core.location.state.value.fix;
    _initialCenter = known?.point ?? AppConfig.initialCenter;
    _initialZoom = known == null ? AppConfig.initialZoom : AppConfig.placeZoom;
    _centredOnMe = known != null;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_readPositionIfAllowed());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _letGoOfSensor();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _inFront = true;
        unawaited(_readPositionIfAllowed());
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        _inFront = false;
        _letGoOfSensor();
      case AppLifecycleState.inactive:
        break;
    }
  }

  /// Reads positions for the map when the user has already allowed it.
  /// Never asks: the system's question comes only after a tap.
  Future<void> _readPositionIfAllowed() async {
    final access = await _core.location.checkAccess();
    if (!mounted || access != LocationAccess.granted) return;
    _holdSensor();
  }

  void _holdSensor() {
    if (_inFront) _lease ??= _core.location.acquire(_demand);
  }

  void _letGoOfSensor() {
    _lease?.release();
    _lease = null;
  }

  /// Asks for the permission when needed. True when positions may be read.
  Future<bool> _allowPosition() async {
    final l10n = context.l10n;
    final access = await _core.location.requestAccess();
    if (!mounted) return false;
    final problem = l10n.locationProblem(access);
    if (problem == null) {
      _holdSensor();
      return true;
    }
    showMessage(
      context,
      problem,
      action: access == LocationAccess.deniedForever
          ? SnackBarAction(
              label: l10n.openDeviceSettings,
              onPressed: () => unawaited(_core.location.openSettings()),
            )
          : null,
    );
    return false;
  }

  Future<void> _showMyPosition() async {
    final l10n = context.l10n;
    if (!await _allowPosition()) return;
    final fix = _core.location.state.value.fix ?? await _core.location.fresh();
    if (!mounted) return;
    if (fix == null) {
      showMessage(context, l10n.shareLineNoPosition);
      return;
    }
    setState(() => _follow = true);
    _core.camera.moveTo(fix.point);
  }

  Future<void> _allowPositionForRoute() async {
    if (await _allowPosition()) await _core.route.retry();
  }

  Future<void> _turnSharingOn() async {
    final l10n = context.l10n;
    if (!_core.settings.value.shareExplained) {
      final agreed = await showShareExplanation(
        context,
        sharesWithScreenOff: _core.platform.capabilities.sharesWithScreenOff,
      );
      if (!agreed || !mounted) return;
      await _core.settings.update((s) => s.copyWith(shareExplained: true));
    }
    final result = await _core.share.start(
      notice: BackgroundNotice(
        title: l10n.shareNoticeTitle,
        text: l10n.shareNoticeText,
      ),
    );
    if (!mounted) return;
    final problem = switch (result) {
      ShareStart.started => null,
      ShareStart.permissionDenied => l10n.locationDenied,
      ShareStart.permissionDeniedForever => l10n.locationDeniedForever,
      ShareStart.locationServiceOff => l10n.locationServiceOff,
      ShareStart.unsupported => l10n.locationUnsupported,
      ShareStart.noAccount => l10n.shareFailNoAccount,
    };
    if (problem == null) {
      _holdSensor();
      return;
    }
    showMessage(
      context,
      problem,
      action: result == ShareStart.permissionDeniedForever
          ? SnackBarAction(
              label: l10n.openDeviceSettings,
              onPressed: () => unawaited(_core.location.openSettings()),
            )
          : null,
    );
  }

  void _showRouteTo(Place place) {
    _core.camera.moveTo(place.point, zoom: AppConfig.placeZoom);
    unawaited(_core.route.routeTo(place));
  }

  void _onLongPress(GeoPoint point) {
    if (_core.nav.state.value.active) return;
    unawaited(
      _core.route.routeTo(
        Place(name: context.l10n.selectedPoint, point: point),
      ),
    );
  }

  void _onMovedByUser() {
    _movedByUser = true;
    if (_follow && _core.nav.state.value.active) {
      setState(() => _follow = false);
    }
  }

  /// The map engine may report a failure while the screen is being built;
  /// the change then waits for the frame to end.
  void _onMapError(String message) => _showMapTrouble(_MapTrouble.notLoaded);

  void _onMapCannotDraw(String reason) =>
      _showMapTrouble(_MapTrouble.cannotDraw);

  void _showMapTrouble(_MapTrouble trouble) {
    // "Cannot draw at all" is the stronger news and is not replaced. Asked
    // again when the change is made, because it may wait for the frame.
    bool shown() =>
        _mapTrouble == trouble || _mapTrouble == _MapTrouble.cannotDraw;
    if (shown()) return;
    void show() {
      if (mounted && !shown()) setState(() => _mapTrouble = trouble);
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => show());
    } else {
      show();
    }
  }

  void _recenter() {
    final at =
        _core.nav.state.value.progress?.snapped ??
        _core.location.state.value.fix?.point;
    setState(() => _follow = true);
    if (at != null) _core.camera.moveTo(at);
  }

  void _describePerson(String userId) {
    final name = _core.people.state.value.nameOf(userId);
    final status = context.l10n.peerStatus(
      _core.peers.views.value[userId],
      Fmt.of(context),
      relayOnline: _core.relay.status.value.isOnline,
    );
    showMessage(context, '$name · $status');
  }

  Future<void> _openSearch() async {
    final place = await Navigator.of(context).push<Place>(
      MaterialPageRoute(builder: (context) => const SearchScreen()),
    );
    if (mounted && place != null) _showRouteTo(place);
  }

  void _openPeople() {
    Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (context) => const PeopleScreen()));
  }

  void _openSettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (context) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(locationStateProvider, (before, now) {
        final fix = now.fix;
        if (fix == null || _centredOnMe) return;
        _centredOnMe = true;
        final busy =
            _movedByUser || _core.route.state.value.destination != null;
        if (!busy) _core.camera.moveTo(fix.point, zoom: AppConfig.placeZoom);
      })
      ..listen(routeProvider, (before, now) {
        final plan = now.plan;
        if (plan != null && !identical(plan, before?.plan)) {
          _core.camera.fit(plan.shape);
        }
      })
      ..listen(navProvider, (before, now) {
        if (!now.active) return;
        if (!(before?.active ?? false) && !_follow) {
          setState(() => _follow = true);
        }
        final at = now.progress?.snapped;
        if (_follow && at != null) _core.camera.moveTo(at);
      });

    final location = ref.watch(locationStateProvider);
    final people = ref.watch(peopleProvider);
    final peers = ref.watch(peerViewsProvider);
    final route = ref.watch(routeProvider);
    final nav = ref.watch(navProvider);
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final height = MediaQuery.sizeOf(context).height;

    final progress = nav.progress;
    final onRoute = nav.active && progress != null && !progress.offRoute;
    final scene = buildMapScene(
      people: people,
      peers: peers,
      routeColor: scheme.primary,
      me: onRoute ? progress.snapped : location.fix?.point,
      route: nav.active ? nav.plan : route.plan,
      destination: (nav.destination ?? route.destination)?.point,
      onPeerTap: _describePerson,
    );
    final map = _core.platform.mapSurface(
      context,
      MapSurfaceConfig(
        styleUrl: AppConfig.mapStyleUrl,
        initialCenter: _initialCenter,
        initialZoom: _initialZoom,
        scene: scene,
        camera: _core.camera,
        onLongPress: _onLongPress,
        onMovedByUser: _onMovedByUser,
        onError: _onMapError,
        onCannotDraw: _onMapCannotDraw,
      ),
    );

    final access = location.access;
    final positionOff = access != null && access != LocationAccess.granted;
    return Scaffold(
      // The bottom controls are the scaffold's bottom bar, drawn over
      // the map, so that a message never covers the sharing bar.
      extendBody: true,
      body: Stack(
        children: [
          Positioned.fill(child: map),
          Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              bottom: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: AppTheme.pageWidth + 80,
                  maxHeight: height * 0.45,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const ConnectionBanner(),
                      if (nav.active)
                        const NavBanner()
                      else
                        _SearchRow(
                          incoming: people.incoming.length,
                          onSearch: () => unawaited(_openSearch()),
                          onPeople: _openPeople,
                          onSettings: _openSettings,
                        ),
                      if (_mapTrouble case final trouble?)
                        _MapError(
                          trouble: trouble,
                          onClose: () => setState(() => _mapTrouble = null),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: AppTheme.pageWidth,
              maxHeight: height * 0.6,
            ),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.bottomStart,
                          child: _Attribution(
                            onTap: () => unawaited(
                              _core.platform.links.open(
                                AppConfig.osmCopyrightUrl,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (nav.active && !_follow) ...[
                        FloatingActionButton(
                          key: const ValueKey('nav-recenter'),
                          heroTag: null,
                          tooltip: l10n.navRecenter,
                          onPressed: _recenter,
                          child: const Icon(Icons.navigation),
                        ),
                        const SizedBox(width: 8),
                      ],
                      FloatingActionButton(
                        key: const ValueKey('my-location'),
                        heroTag: null,
                        tooltip: l10n.myLocationTooltip,
                        onPressed: () => unawaited(_showMyPosition()),
                        child: Icon(
                          positionOff
                              ? Icons.location_disabled
                              : location.fix == null
                              ? Icons.location_searching
                              : Icons.my_location,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: SingleChildScrollView(
                      reverse: true,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (nav.active)
                            const NavStopBar()
                          else if (route.destination != null)
                            RoutePanel(
                              onAllowLocation: () =>
                                  unawaited(_allowPositionForRoute()),
                              onOpenSettings: _openSettings,
                            ),
                          const SizedBox(height: 8),
                          ShareBar(
                            onTurnOn: () => unawaited(_turnSharingOn()),
                            onOpenPeople: _openPeople,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The search field's stand-in on the map, with the doors to the people
/// and settings pages.
class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.incoming,
    required this.onSearch,
    required this.onPeople,
    required this.onSettings,
  });

  final int incoming;
  final VoidCallback onSearch;
  final VoidCallback onPeople;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              child: InkWell(
                key: const ValueKey('open-search'),
                onTap: onSearch,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Icon(Icons.search, color: muted),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            l10n.searchHint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('open-people'),
            tooltip: incoming > 0
                ? '${l10n.peopleTooltip} · ${l10n.incomingBadge(incoming)}'
                : l10n.peopleTooltip,
            onPressed: onPeople,
            icon: Badge(
              isLabelVisible: incoming > 0,
              label: Text(Fmt.of(context).digits('$incoming')),
              child: const Icon(Icons.group_outlined),
            ),
          ),
          IconButton(
            key: const ValueKey('open-settings'),
            tooltip: l10n.settingsTooltip,
            onPressed: onSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

enum _MapTrouble {
  /// The style or the tiles did not arrive; usually the network.
  notLoaded,

  /// The map engine cannot run on this device.
  cannotDraw,
}

class _MapError extends StatelessWidget {
  const _MapError({required this.trouble, required this.onClose});

  final _MapTrouble trouble;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: ValueKey('map-error-${trouble.name}'),
      color: scheme.errorContainer,
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 12),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(switch (trouble) {
                  _MapTrouble.notLoaded => context.l10n.mapLoadFailed,
                  _MapTrouble.cannotDraw => context.l10n.mapCannotDraw,
                }, style: TextStyle(color: scheme.onErrorContainer)),
              ),
            ),
            IconButton(
              tooltip: context.l10n.close,
              onPressed: onClose,
              icon: Icon(Icons.close, color: scheme.onErrorContainer),
            ),
          ],
        ),
      ),
    );
  }
}

/// The line the map's data licences ask for; a tap opens their page.
class _Attribution extends StatelessWidget {
  const _Attribution({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: context.l10n.attributionTooltip,
      child: Material(
        color: theme.colorScheme.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('attribution'),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: Text(
                    mapAttribution,
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.labelSmall,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
