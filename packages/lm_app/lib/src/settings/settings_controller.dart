import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lm_app/src/config.dart';
import 'package:lm_app/src/platform/storage.dart';
import 'package:lm_app/src/util/serial_queue.dart';
import 'package:lm_core/lm_core.dart';

/// The languages the app has texts for, in the order the picker shows
/// them. The code of a value, never a display string, identifies it in
/// storage. Persian is the default and the language the texts are written
/// in first.
enum AppLanguage {
  fa('fa'),
  ar('ar'),
  en('en');

  AppLanguage(this.code);

  final String code;

  static AppLanguage ofCode(Object? code) =>
      values.firstWhere((l) => l.code == code, orElse: () => fa);
}

@immutable
class AppSettings {
  const AppSettings({
    this.language = AppLanguage.fa,
    this.onboarded = false,
    this.shareExplained = false,
    this.searchExplained = false,
    this.travelMode = TravelMode.car,
    this.relayUrl,
    this.routingUrl,
  });

  /// Reads what [toJson] wrote. Anything missing or of the wrong kind
  /// falls back to its default, so an older or damaged document still
  /// opens.
  factory AppSettings.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const AppSettings();
    final relay = json['relayUrl'];
    final routing = json['routingUrl'];
    return AppSettings(
      language: AppLanguage.ofCode(json['language']),
      onboarded: json['onboarded'] == true,
      shareExplained: json['shareExplained'] == true,
      searchExplained: json['searchExplained'] == true,
      travelMode: TravelMode.values.firstWhere(
        (m) => m.name == json['travelMode'],
        orElse: () => TravelMode.car,
      ),
      relayUrl: relay is String && relay.trim().isNotEmpty ? relay : null,
      routingUrl: routing is String && routing.trim().isNotEmpty
          ? routing
          : null,
    );
  }

  final AppLanguage language;

  /// The first-run page was read and accepted. Until then the app opens no
  /// connection at all.
  final bool onboarded;

  /// The user has read what switching sharing on does.
  final bool shareExplained;

  /// The user has read where search text is sent.
  final bool searchExplained;

  final TravelMode travelMode;

  /// Addresses the user typed in the settings; null means "this build's
  /// own".
  final String? relayUrl;
  final String? routingUrl;

  /// The relay address in use, or null when none is set up or it is not a
  /// WebSocket address.
  Uri? get relayUri {
    final text = (relayUrl ?? AppConfig.defaultRelayUrl).trim();
    final uri = text.isEmpty ? null : Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) return null;
    return uri.scheme == 'wss' || uri.scheme == 'ws' ? uri : null;
  }

  /// The routing engine's address in use, or null when none is set up.
  Uri? get routingUri {
    final text = (routingUrl ?? AppConfig.defaultRoutingUrl).trim();
    final uri = text.isEmpty ? null : Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) return null;
    return uri.scheme == 'https' || uri.scheme == 'http' ? uri : null;
  }

  AppSettings copyWith({
    AppLanguage? language,
    bool? onboarded,
    bool? shareExplained,
    bool? searchExplained,
    TravelMode? travelMode,
    String? Function()? relayUrl,
    String? Function()? routingUrl,
  }) => AppSettings(
    language: language ?? this.language,
    onboarded: onboarded ?? this.onboarded,
    shareExplained: shareExplained ?? this.shareExplained,
    searchExplained: searchExplained ?? this.searchExplained,
    travelMode: travelMode ?? this.travelMode,
    relayUrl: relayUrl == null ? this.relayUrl : relayUrl(),
    routingUrl: routingUrl == null ? this.routingUrl : routingUrl(),
  );

  Map<String, Object?> toJson() => {
    'v': 1,
    'language': language.code,
    'onboarded': onboarded,
    'shareExplained': shareExplained,
    'searchExplained': searchExplained,
    'travelMode': travelMode.name,
    'relayUrl': relayUrl,
    'routingUrl': routingUrl,
  };
}

/// Owns the settings document. The only writer of [state].
class SettingsController {
  SettingsController({required this._store});

  static const String storeName = 'settings';

  final JsonStore _store;
  final SerialQueue _saves = SerialQueue();
  final ValueNotifier<AppSettings> _state = ValueNotifier(const AppSettings());

  ValueListenable<AppSettings> get state => _state;

  AppSettings get value => _state.value;

  Future<void> load() async {
    _state.value = AppSettings.fromJson(await _store.read(storeName));
  }

  /// Changes the settings and writes them. The returned future completes
  /// when they are on disk.
  Future<void> update(AppSettings Function(AppSettings now) change) {
    final next = change(_state.value);
    _state.value = next;
    return _saves.add(() => _store.write(storeName, next.toJson()));
  }

  /// Back to a fresh install's settings, keeping only the language.
  Future<void> reset() => update((now) => AppSettings(language: now.language));

  void dispose() => _state.dispose();
}
