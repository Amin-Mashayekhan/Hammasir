import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/texts.dart';

/// The sharing switch and, while sharing is on, the bar that says so.
///
/// The bar is always on the map and never only a colour: it has a sign,
/// a sentence that says who can see the position, and the Stop button.
class ShareBar extends ConsumerWidget {
  const ShareBar({
    required this.onTurnOn,
    required this.onOpenPeople,
    super.key,
  });

  /// The user asked to switch sharing on. The home screen explains first.
  final VoidCallback onTurnOn;
  final VoidCallback onOpenPeople;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final share = ref.watch(shareProvider);
    final matches = ref.watch(peopleProvider.select((p) => p.matches.length));
    final online = ref.watch(relayStatusProvider.select((s) => s.isOnline));
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (!share.on) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: SwitchListTile(
          key: const ValueKey('share-toggle'),
          secondary: const Icon(Icons.location_off_outlined),
          title: Text(l10n.shareTitleOff),
          subtitle: Text(l10n.shareSubtitleOff),
          value: false,
          onChanged: (_) => onTurnOn(),
        ),
      );
    }

    final lines = <String>[
      if (!online || !share.announced)
        l10n.shareLineWaitingRelay
      else if (matches > 0 && share.recipients == 0)
        l10n.shareLineNobodyOnline
      else if (matches > 0)
        l10n.shareLineRecipients(share.recipients),
      if (share.positionMissing) l10n.shareLineNoPosition,
      if (share.lowBattery) l10n.shareLineLowBattery,
    ];
    final ink = scheme.onPrimaryContainer;
    return Card(
      key: const ValueKey('share-bar'),
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.share_location, color: ink),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      matches == 0
                          ? l10n.shareOnNobody
                          : l10n.shareOnTitle(matches),
                      key: const ValueKey('share-title'),
                      style: theme.textTheme.titleSmall?.copyWith(color: ink),
                    ),
                  ),
                ),
              ],
            ),
            for (final line in lines)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 32, top: 4),
                child: Text(
                  line,
                  style: theme.textTheme.bodySmall?.copyWith(color: ink),
                ),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.end,
                children: [
                  if (matches == 0)
                    TextButton(
                      key: const ValueKey('share-add-people'),
                      onPressed: onOpenPeople,
                      child: Text(l10n.shareAddPeople),
                    ),
                  Tooltip(
                    message: l10n.shareStopSemantic,
                    child: FilledButton.icon(
                      key: const ValueKey('share-stop'),
                      onPressed: ref.read(appCoreProvider).stopSharing,
                      icon: const Icon(Icons.stop),
                      label: Text(l10n.shareStop),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What switching sharing on does, shown the first time the user asks for
/// it. Returns true when the user chose to switch it on.
Future<bool> showShareExplanation(
  BuildContext context, {
  required bool sharesWithScreenOff,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) {
      final l10n = context.l10n;
      final points = [
        l10n.shareExplainWho,
        l10n.shareExplainStop,
        l10n.shareExplainClose,
        if (sharesWithScreenOff)
          l10n.shareExplainBackground
        else
          l10n.shareExplainForeground,
      ];
      return AlertDialog(
        scrollable: true,
        title: Text(l10n.shareExplainTitle),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final point in points)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(point),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            key: const ValueKey('share-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.shareExplainConfirm),
          ),
        ],
      );
    },
  );
  return answer ?? false;
}
