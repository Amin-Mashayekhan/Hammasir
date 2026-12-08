import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/texts.dart';
import 'package:lm_app/src/ui/widgets/common.dart';
import 'package:lm_app/src/ui/widgets/disclosure.dart';

/// The first-run page. Until the user accepts, the app opens no connection
/// and builds no map.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: PageBody(
        children: [
          Text(l10n.languageLabel, style: text.labelLarge),
          const SizedBox(height: 4),
          const LanguagePicker(),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(l10n.onboardingTitle, style: text.headlineSmall),
          ),
          const SizedBox(height: 8),
          Text(l10n.onboardingIntro, style: text.bodyLarge),
          const SizedBox(height: 24),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: DisclosureList(),
            ),
          ),
          const SizedBox(height: 16),
          Note(l10n.onboardingNote),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('onboarding-accept'),
            onPressed: () =>
                unawaited(ref.read(appCoreProvider).completeOnboarding()),
            child: Text(l10n.onboardingAccept),
          ),
        ],
      ),
    );
  }
}
