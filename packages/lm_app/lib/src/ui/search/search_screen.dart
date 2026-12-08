import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/app_core.dart';
import 'package:lm_app/src/search/place_search.dart';
import 'package:lm_app/src/search/search_controller.dart';
import 'package:lm_app/src/ui/format.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/texts.dart';
import 'package:lm_app/src/ui/theme.dart';

/// Place search. Closes with the chosen [Place]; the home screen then
/// shows the route to it.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  late final AppCore _core;

  @override
  void initState() {
    super.initState();
    _core = ref.read(appCoreProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_open()));
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Starts with an empty search and, the first time, says where the
  /// typed text goes before anything can be typed.
  Future<void> _open() async {
    if (!mounted) return;
    _core.search.clear();
    if (!_core.settings.value.searchExplained) {
      final agreed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          final l10n = context.l10n;
          return AlertDialog(
            scrollable: true,
            title: Text(l10n.searchExplainTitle),
            content: Text(l10n.searchExplainBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                key: const ValueKey('search-confirm'),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(l10n.searchExplainConfirm),
              ),
            ],
          );
        },
      );
      if (!mounted) return;
      if (agreed != true) {
        Navigator.of(context).pop();
        return;
      }
      await _core.settings.update((s) => s.copyWith(searchExplained: true));
      if (!mounted) return;
    }
    _focus.requestFocus();
  }

  void _clear() {
    _text.clear();
    _core.search.clear();
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final search = ref.watch(searchProvider);
    final l10n = context.l10n;
    final failure = search.failure ?? SearchFailure.unknown;
    final message = switch (search.phase) {
      SearchPhase.idle => l10n.searchIdle,
      SearchPhase.tooShort => l10n.searchTooShort(
        Fmt.of(context).digits('${SearchRules.minTypingLength}'),
      ),
      SearchPhase.loading => l10n.searchLoading,
      SearchPhase.results => null,
      SearchPhase.empty => l10n.searchEmpty,
      SearchPhase.failed => l10n.searchFailure(failure),
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.searchTitle)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppTheme.pageWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: TextField(
                    key: const ValueKey('search-field'),
                    controller: _text,
                    focusNode: _focus,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: l10n.searchFieldHint,
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        key: const ValueKey('search-clear'),
                        tooltip: l10n.searchClear,
                        onPressed: _clear,
                        icon: const Icon(Icons.clear),
                      ),
                    ),
                    onChanged: _core.search.onChanged,
                    onSubmitted: (value) =>
                        unawaited(_core.search.submit(value)),
                  ),
                ),
                if (search.phase == SearchPhase.loading)
                  const LinearProgressIndicator(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      if (message != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              message,
                              key: const ValueKey('search-message'),
                            ),
                          ),
                        ),
                      if (search.phase == SearchPhase.failed)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: OutlinedButton(
                              key: const ValueKey('search-retry'),
                              onPressed: () =>
                                  unawaited(_core.search.submit(_text.text)),
                              child: Text(l10n.retry),
                            ),
                          ),
                        ),
                      for (final (index, place) in search.places.indexed)
                        ListTile(
                          key: ValueKey('search-result-$index'),
                          leading: const Icon(Icons.place_outlined),
                          title: Text(place.name),
                          subtitle: place.detail.isEmpty
                              ? null
                              : Text(place.detail),
                          onTap: () => Navigator.of(context).pop(place),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
