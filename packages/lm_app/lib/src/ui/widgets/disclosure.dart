import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/settings/settings_controller.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/texts.dart';

/// What leaves the device and where it goes, in the same words on the
/// first-run page and on the about page.
class DisclosureList extends StatelessWidget {
  const DisclosureList({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final rows = <(IconData, String)>[
      (Icons.map_outlined, l10n.disclosureMap),
      (Icons.search, l10n.disclosureSearch),
      (Icons.directions_outlined, l10n.disclosureRoute),
      (Icons.share_location, l10n.disclosureShare),
      (Icons.dns_outlined, l10n.disclosureRelay),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.disclosureTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final (icon, text) in rows)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: 22,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(text)),
              ],
            ),
          ),
      ],
    );
  }
}

/// The language of the app, one chip per language, each in its own name.
class LanguagePicker extends ConsumerWidget {
  const LanguagePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(settingsProvider.select((s) => s.language));
    final l10n = context.l10n;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final language in AppLanguage.values)
          ChoiceChip(
            key: ValueKey('language-${language.code}'),
            label: Text(l10n.languageName(language)),
            selected: language == current,
            onSelected: (_) => ref
                .read(appCoreProvider)
                .settings
                .update((s) => s.copyWith(language: language)),
          ),
      ],
    );
  }
}
