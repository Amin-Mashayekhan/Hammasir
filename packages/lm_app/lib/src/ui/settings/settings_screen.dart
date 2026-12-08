import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/app_core.dart';
import 'package:lm_app/src/config.dart';
import 'package:lm_app/src/settings/settings_controller.dart';
import 'package:lm_app/src/ui/format.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/texts.dart';
import 'package:lm_app/src/ui/widgets/common.dart';
import 'package:lm_app/src/ui/widgets/disclosure.dart';

/// Settings and "about": language, the two server addresses, where the
/// data comes from and goes, and deleting the account.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final AppCore _core;
  late final TextEditingController _relay;
  late final TextEditingController _routing;

  bool _relayInvalid = false;
  bool _routingInvalid = false;
  bool _testing = false;

  /// What the last connection test found: null before any test, otherwise
  /// the round trip (null inside: no answer came back).
  ({Duration? roundTrip})? _test;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _core = ref.read(appCoreProvider);
    final settings = _core.settings.value;
    _relay = TextEditingController(text: settings.relayUrl ?? '');
    _routing = TextEditingController(text: settings.routingUrl ?? '');
  }

  @override
  void dispose() {
    _relay.dispose();
    _routing.dispose();
    super.dispose();
  }

  Future<void> _saveRelay() async {
    final l10n = context.l10n;
    final text = _relay.text.trim();
    // The settings' own rule decides what an address is.
    final valid = text.isEmpty || AppSettings(relayUrl: text).relayUri != null;
    setState(() {
      _relayInvalid = !valid;
      _test = null;
    });
    if (!valid) return;
    await _core.setRelayUrl(text);
    if (mounted) showMessage(context, l10n.saved);
  }

  Future<void> _saveRouting() async {
    final l10n = context.l10n;
    final text = _routing.text.trim();
    final valid =
        text.isEmpty || AppSettings(routingUrl: text).routingUri != null;
    setState(() => _routingInvalid = !valid);
    if (!valid) return;
    await _core.setRoutingUrl(text);
    if (mounted) showMessage(context, l10n.saved);
  }

  Future<void> _testRelay() async {
    setState(() {
      _testing = true;
      _test = null;
    });
    final roundTrip = await _core.relay.ping();
    if (!mounted) return;
    setState(() {
      _testing = false;
      _test = (roundTrip: roundTrip);
    });
  }

  Future<void> _deleteAccount() async {
    final l10n = context.l10n;
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => const _DeleteAccountDialog(),
    );
    if (yes != true || !mounted) return;
    setState(() => _deleting = true);
    final error = await _core.deleteAccount();
    // Without an error the app is back at its first page and this page
    // is gone.
    if (!mounted) return;
    setState(() => _deleting = false);
    if (error != null) showMessage(context, l10n.accountError(error));
  }

  @override
  Widget build(BuildContext context) {
    final relay = ref.watch(relayStatusProvider);
    final l10n = context.l10n;
    final fmt = Fmt.of(context);
    final scheme = Theme.of(context).colorScheme;
    final test = _test;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: PageBody(
        children: [
          SectionHeader(l10n.languageLabel),
          const LanguagePicker(),

          SectionHeader(l10n.sectionRelay),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.relayStatusLabel(l10n.relayStatus(relay)),
              key: const ValueKey('settings-relay-status'),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('settings-relay-field'),
            controller: _relay,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: l10n.relayAddressLabel,
              helperText: l10n.relayAddressHelp,
              helperMaxLines: 4,
              errorText: _relayInvalid ? l10n.relayAddressInvalid : null,
              errorMaxLines: 4,
            ),
            onSubmitted: (_) => unawaited(_saveRelay()),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton.tonal(
                key: const ValueKey('settings-relay-save'),
                onPressed: () => unawaited(_saveRelay()),
                child: Text(l10n.save),
              ),
              OutlinedButton(
                key: const ValueKey('settings-relay-test'),
                onPressed: _testing ? null : () => unawaited(_testRelay()),
                child: Text(l10n.relayTest),
              ),
            ],
          ),
          if (test != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(switch (test.roundTrip) {
                  null => l10n.relayTestFail,
                  final time => l10n.relayTestOk(
                    fmt.digits('${time.inMilliseconds}'),
                  ),
                }, key: const ValueKey('settings-relay-test-result')),
              ),
            ),

          SectionHeader(l10n.sectionRouting),
          TextField(
            key: const ValueKey('settings-routing-field'),
            controller: _routing,
            textDirection: TextDirection.ltr,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: l10n.routingAddressLabel,
              helperText: l10n.routingAddressHelp,
              helperMaxLines: 6,
              errorText: _routingInvalid ? l10n.routingAddressInvalid : null,
              errorMaxLines: 4,
            ),
            onSubmitted: (_) => unawaited(_saveRouting()),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonal(
              key: const ValueKey('settings-routing-save'),
              onPressed: () => unawaited(_saveRouting()),
              child: Text(l10n.save),
            ),
          ),

          SectionHeader(l10n.sectionAbout),
          Text(l10n.appName, style: Theme.of(context).textTheme.titleLarge),
          Note(l10n.aboutVersion(AppConfig.version)),
          Note(l10n.aboutData),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                key: const ValueKey('settings-osm'),
                onPressed: () => unawaited(
                  _core.platform.links.open(AppConfig.osmCopyrightUrl),
                ),
                child: Text(l10n.aboutOsm),
              ),
              TextButton(
                key: const ValueKey('settings-licenses'),
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: l10n.appName,
                  applicationVersion: AppConfig.version,
                ),
                child: Text(l10n.aboutLicenses),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const DisclosureList(),

          SectionHeader(l10n.sectionPrivacy),
          Note(l10n.privacyDevice),
          Note(l10n.privacyRelay),
          if (!_core.platform.capabilities.keysInSystemKeyStore)
            Note(l10n.privacyKeysBrowser),

          SectionHeader(l10n.sectionDanger),
          Note(l10n.deleteAccountBody),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const ValueKey('settings-delete'),
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error),
              ),
              onPressed: _deleting ? null : () => unawaited(_deleteAccount()),
              icon: const Icon(Icons.delete_forever_outlined),
              label: Text(l10n.deleteAccount),
            ),
          ),
        ],
      ),
    );
  }
}

/// Deleting the account takes two deliberate taps: the box that says the
/// user knows it cannot be undone, then the button it unlocks.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.deleteAccount),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.deleteAccountBody),
          const SizedBox(height: 8),
          CheckboxListTile(
            key: const ValueKey('delete-check'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _understood,
            onChanged: (value) => setState(() => _understood = value ?? false),
            title: Text(l10n.deleteAccountCheck),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('delete-confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: _understood ? () => Navigator.of(context).pop(true) : null,
          child: Text(l10n.deleteAccountConfirm),
        ),
      ],
    );
  }
}
