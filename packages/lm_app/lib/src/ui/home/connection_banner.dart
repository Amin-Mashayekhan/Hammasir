import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/realtime/relay_client.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/texts.dart';
import 'package:lm_app/src/ui/widgets/common.dart';

/// Says so on the map when the relay cannot be reached or refuses this
/// device. A stop that needs the user (an unknown account, the account in
/// use elsewhere, an app too old) is always shown; "connecting" only to
/// someone who has people or is sharing, since nobody else is waiting for
/// the relay.
class ConnectionBanner extends ConsumerWidget {
  const ConnectionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(relayStatusProvider);
    if (status.isOnline || status.halt == RelayHalt.notStarted) {
      return const SizedBox.shrink();
    }
    final needsUser =
        status.halt == RelayHalt.updateRequired ||
        status.halt == RelayHalt.authFailed ||
        status.halt == RelayHalt.replaced;
    if (!needsUser) {
      final waitsForRelay =
          ref.watch(shareProvider.select((s) => s.on)) ||
          ref.watch(
            peopleProvider.select(
              (p) =>
                  p.matches.isNotEmpty ||
                  p.incoming.isNotEmpty ||
                  p.outgoing.isNotEmpty,
            ),
          );
      if (!waitsForRelay) return const SizedBox.shrink();
    }

    final core = ref.read(appCoreProvider);
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final update = Uri.tryParse(status.appUrl ?? '');
    final action = switch (status.halt) {
      RelayHalt.authFailed => (
        l10n.relayAuthFailedAction,
        () => unawaited(_replaceAccount(context, ref)),
      ),
      RelayHalt.replaced => (l10n.relayReplacedAction, core.relay.restart),
      RelayHalt.updateRequired
          when update != null && update.scheme == 'https' =>
        (
          l10n.relayUpdateAction,
          () => unawaited(core.platform.links.open(update)),
        ),
      _ => null,
    };
    final ink = needsUser ? scheme.onErrorContainer : scheme.onSurface;
    return Card(
      key: const ValueKey('connection-banner'),
      color: needsUser ? scheme.errorContainer : null,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    needsUser ? Icons.error_outline : Icons.cloud_off_outlined,
                    color: ink,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.relayStatus(status),
                      style: TextStyle(color: ink),
                    ),
                  ),
                ],
              ),
            ),
            if (action != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: const ValueKey('connection-action'),
                  onPressed: action.$2,
                  child: Text(action.$1),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _replaceAccount(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final core = ref.read(appCoreProvider);
    final yes = await confirm(
      context,
      title: l10n.replaceAccountTitle,
      body: l10n.replaceAccountBody,
      confirmLabel: l10n.relayAuthFailedAction,
      danger: true,
    );
    if (yes) await core.replaceLostAccount();
  }
}
