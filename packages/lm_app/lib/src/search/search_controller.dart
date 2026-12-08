import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:lm_app/src/platform/clock.dart';
import 'package:lm_app/src/search/place_search.dart';
import 'package:lm_core/lm_core.dart';

enum SearchPhase {
  /// Nothing typed.
  idle,

  /// Too little typed to search while typing.
  tooShort,
  loading,
  results,

  /// The service answered: nothing found.
  empty,
  failed,
}

@immutable
class SearchState {
  const SearchState({
    this.query = '',
    this.phase = SearchPhase.idle,
    this.places = const [],
    this.failure,
  });

  final String query;
  final SearchPhase phase;
  final List<Place> places;

  /// Set when [phase] is [SearchPhase.failed].
  final SearchFailure? failure;
}

/// The numbers of search, named and in one place.
abstract final class SearchRules {
  /// Wait after the last key before asking, so that a word costs one
  /// request, not one per letter.
  static const Duration debounce = Duration(milliseconds: 400);

  /// Fewer characters than this are not searched while typing.
  static const int minTypingLength = 3;

  /// Least time between two requests to the fallback service; its policy
  /// asks for no more than one a second.
  static const Duration fallbackGap = Duration(seconds: 1);
}

/// Owns the search screen's state. The only writer of [state].
class SearchController {
  SearchController({
    required this._typing,
    required this._fallback,
    required this._clock,
    required this._languageCode,
    required this._near,
  });

  final PlaceSearch _typing;
  final PlaceSearch _fallback;
  final Clock _clock;
  final String Function() _languageCode;
  final GeoPoint? Function() _near;

  final ValueNotifier<SearchState> _state = ValueNotifier(const SearchState());
  Timer? _debounce;

  /// Grows with every new question; an answer to an older one is dropped.
  int _question = 0;
  int? _fallbackAskedAt;

  ValueListenable<SearchState> get state => _state;

  /// The text in the field changed.
  void onChanged(String text) {
    final query = text.trim();
    _debounce?.cancel();
    _question++;
    if (query.isEmpty) {
      _state.value = const SearchState();
      return;
    }
    if (query.runes.length < SearchRules.minTypingLength) {
      _state.value = SearchState(query: query, phase: SearchPhase.tooShort);
      return;
    }
    _state.value = SearchState(
      query: query,
      phase: SearchPhase.loading,
      places: _state.value.places,
    );
    final question = _question;
    _debounce = Timer(
      SearchRules.debounce,
      () => unawaited(_ask(question, query, withFallback: false)),
    );
  }

  /// The user pressed "search": ask now, and try the second service when
  /// the first one fails.
  Future<void> submit(String text) {
    final query = text.trim();
    _debounce?.cancel();
    final question = ++_question;
    if (query.isEmpty) {
      _state.value = const SearchState();
      return Future.value();
    }
    _state.value = SearchState(
      query: query,
      phase: SearchPhase.loading,
      places: _state.value.places,
    );
    return _ask(question, query, withFallback: true);
  }

  void clear() {
    _debounce?.cancel();
    _question++;
    _state.value = const SearchState();
  }

  void dispose() {
    _debounce?.cancel();
    _question++;
    _state.dispose();
  }

  Future<void> _ask(
    int question,
    String query, {
    required bool withFallback,
  }) async {
    final language = _languageCode();
    var result = await _typing.search(
      query,
      languageCode: language,
      near: _near(),
    );
    if (question != _question) return;
    if (result is SearchFailed && withFallback) {
      final last = _fallbackAskedAt;
      final now = _clock.monotonicMs();
      final wait = last == null
          ? 0
          : SearchRules.fallbackGap.inMilliseconds - (now - last);
      if (wait > 0) {
        await Future<void>.delayed(Duration(milliseconds: wait));
        if (question != _question) return;
      }
      _fallbackAskedAt = _clock.monotonicMs();
      final second = await _fallback.search(query, languageCode: language);
      if (question != _question) return;
      // The first service's reason is the one worth telling when both fail.
      if (second is SearchFound) result = second;
    }
    _state.value = switch (result) {
      SearchFound(:final places) when places.isEmpty => SearchState(
        query: query,
        phase: SearchPhase.empty,
      ),
      SearchFound(:final places) => SearchState(
        query: query,
        phase: SearchPhase.results,
        places: places,
      ),
      SearchFailed(:final failure) => SearchState(
        query: query,
        phase: SearchPhase.failed,
        failure: failure,
      ),
    };
  }
}
