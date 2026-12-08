import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/l10n/gen/app_localizations.dart';
import 'package:lm_app/src/app_core.dart';
import 'package:lm_app/src/ui/home/home_screen.dart';
import 'package:lm_app/src/ui/onboarding/onboarding_screen.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/texts.dart';
import 'package:lm_app/src/ui/theme.dart';

/// The whole app as a widget. The runner opens the [AppCore] with its
/// platform's services and hands it over; everything on screen reads from
/// it and calls it.
class HammasirApp extends StatelessWidget {
  const HammasirApp({required this.core, super.key});

  final AppCore core;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [appCoreProvider.overrideWithValue(core)],
    child: const _AppView(),
  );
}

class _AppView extends ConsumerStatefulWidget {
  const _AppView();

  @override
  ConsumerState<_AppView> createState() => _AppViewState();
}

class _AppViewState extends ConsumerState<_AppView>
    with WidgetsBindingObserver {
  late final AppCore _core;

  @override
  void initState() {
    super.initState();
    _core = ref.read(appCoreProvider);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Tells the core whether the app is in front. `inactive` (a system
  /// dialog over the app, the task switcher) changes nothing.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _core.setVisible(visible: true);
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        _core.setVisible(visible: false);
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final language = ref.watch(settingsProvider.select((s) => s.language));
    return MaterialApp(
      onGenerateTitle: (context) => context.l10n.appName,
      debugShowCheckedModeBanner: false,
      locale: Locale(language.code),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: AppTheme.of(Brightness.light),
      darkTheme: AppTheme.of(Brightness.dark),
      home: const _Gate(),
    );
  }
}

/// Shows the first-run page until it was accepted, the map afterwards. The
/// map is not even built before that, so nothing is fetched.
class _Gate extends ConsumerWidget {
  const _Gate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(settingsProvider.select((s) => s.onboarded), (before, now) {
      // The account was deleted: whatever page was open belongs to it.
      if (!now) Navigator.of(context).popUntil((route) => route.isFirst);
    });
    final onboarded = ref.watch(settingsProvider.select((s) => s.onboarded));
    return onboarded ? const HomeScreen() : const OnboardingScreen();
  }
}
