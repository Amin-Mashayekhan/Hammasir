import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lm_app/src/app_core.dart';
import 'package:lm_app/src/config.dart';
import 'package:lm_app/src/identity/identity_controller.dart';
import 'package:lm_app/src/people/people_controller.dart';
import 'package:lm_app/src/realtime/relay_client.dart';
import 'package:lm_app/src/ui/format.dart';
import 'package:lm_app/src/ui/map/map_scene.dart';
import 'package:lm_app/src/ui/providers.dart';
import 'package:lm_app/src/ui/settings/settings_screen.dart';
import 'package:lm_app/src/ui/texts.dart';
import 'package:lm_app/src/ui/theme.dart';
import 'package:lm_app/src/ui/widgets/common.dart';
import 'package:lm_core/lm_core.dart';

/// An id written for people, always left to right.
String displayId(String userId) => UserId.tryParse(userId)?.display ?? userId;

/// The people page: this device's id, adding someone by their id, and the
/// lists of requests, matches and blocks.
class PeopleScreen extends ConsumerStatefulWidget {
  const PeopleScreen({super.key});

  @override
  ConsumerState<PeopleScreen> createState() => _PeopleScreenState();
}

enum _PersonAction { showOnMap, rename, safetyCode, remove, block }

class _PeopleScreenState extends ConsumerState<PeopleScreen> {
  final TextEditingController _id = TextEditingController();
  late final AppCore _core;

  /// Why the last request was not sent; cleared by the next keystroke.
  PeopleError? _askError;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    _core = ref.read(appCoreProvider);
  }

  @override
  void dispose() {
    _id.dispose();
    super.dispose();
  }

  /// Runs an action of the lists and says so when it did not happen.
  Future<void> _do(Future<PeopleError?> action) async {
    final l10n = context.l10n;
    final fmt = Fmt.of(context);
    final error = await action;
    if (!mounted || error == null) return;
    showMessage(context, l10n.peopleError(error, fmt));
  }

  Future<void> _ask() async {
    if (_asking || UserId.problemOf(_id.text) != null) return;
    final l10n = context.l10n;
    setState(() {
      _asking = true;
      _askError = null;
    });
    final error = await _core.people.ask(_id.text);
    if (!mounted) return;
    setState(() {
      _asking = false;
      _askError = error;
    });
    if (error != null) return;
    _id.clear();
    showMessage(context, l10n.requestSent);
  }

  Future<void> _copyId(String userId) async {
    final l10n = context.l10n;
    await Clipboard.setData(ClipboardData(text: displayId(userId)));
    if (mounted) showMessage(context, l10n.idCopied);
  }

  Future<void> _openActions(Person person) async {
    final name = _core.people.state.value.nameOf(person.userId);
    final action = await showModalBottomSheet<_PersonAction>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: AppTheme.pageWidth),
      builder: (context) => _PersonSheet(name: name),
    );
    if (!mounted || action == null) return;
    final l10n = context.l10n;
    switch (action) {
      case _PersonAction.showOnMap:
        final fix = _core.peers.views.value[person.userId]?.fix;
        if (fix == null) {
          showMessage(context, l10n.personNoPosition);
        } else {
          _core.camera.moveTo(fix.point, zoom: AppConfig.placeZoom);
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      case _PersonAction.rename:
        final typed = await showDialog<String>(
          context: context,
          builder: (context) => _RenameDialog(
            initial: _core.people.state.value.nicknames[person.userId] ?? '',
          ),
        );
        if (typed != null) _core.people.rename(person.userId, typed);
      case _PersonAction.safetyCode:
        final me = _core.identity.state.value;
        if (me == null) return;
        await showDialog<void>(
          context: context,
          builder: (context) => _SafetyCodeDialog(me: me, person: person),
        );
      case _PersonAction.remove:
        final yes = await confirm(
          context,
          title: l10n.removeTitle(name),
          body: l10n.removeBody,
          confirmLabel: l10n.remove,
          danger: true,
        );
        if (yes && mounted) await _do(_core.people.remove(person.userId));
      case _PersonAction.block:
        final yes = await confirm(
          context,
          title: l10n.blockTitle(name),
          body: l10n.blockBody,
          confirmLabel: l10n.block,
          danger: true,
        );
        if (yes && mounted) await _do(_core.people.block(person.userId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(peopleProvider);
    final peers = ref.watch(peerViewsProvider);
    final relay = ref.watch(relayStatusProvider);
    final myId = ref.watch(identityProvider.select((i) => i?.userId));
    final l10n = context.l10n;
    final fmt = Fmt.of(context);
    final text = Theme.of(context).textTheme;

    final typed = UserId.problemOf(_id.text);
    final askError = _askError;
    final fieldError = askError != null
        ? l10n.peopleError(askError, fmt)
        : typed == UserIdProblem.wrongLength
        ? null
        : l10n.idProblem(typed);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.peopleTitle)),
      body: PageBody(
        children: [
          if (!relay.isOnline)
            _RelayNote(
              text: l10n.relayStatus(relay),
              onOpenSettings: relay.halt == RelayHalt.noEndpoint
                  ? () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (context) => const SettingsScreen(),
                      ),
                    )
                  : null,
            ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.myIdLabel, style: text.labelLarge),
                  const SizedBox(height: 4),
                  if (myId == null)
                    Text(l10n.myIdMissing, key: const ValueKey('my-id-missing'))
                  else ...[
                    SelectableText(
                      displayId(myId),
                      key: const ValueKey('my-id'),
                      textDirection: TextDirection.ltr,
                      style: text.headlineSmall?.copyWith(letterSpacing: 1.5),
                    ),
                    Note(l10n.myIdHint),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: OutlinedButton.icon(
                        key: const ValueKey('copy-id'),
                        onPressed: () => unawaited(_copyId(myId)),
                        icon: const Icon(Icons.copy),
                        label: Text(l10n.copyId),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('add-id-field'),
            controller: _id,
            textDirection: TextDirection.ltr,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.send,
            decoration: InputDecoration(
              labelText: l10n.addByIdLabel,
              errorText: fieldError,
              errorMaxLines: 4,
              helperText: typed == UserIdProblem.wrongLength
                  ? l10n.idProblemLength
                  : null,
              helperMaxLines: 4,
            ),
            onChanged: (_) => setState(() => _askError = null),
            onSubmitted: (_) => unawaited(_ask()),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              key: const ValueKey('add-id-send'),
              onPressed: typed == null && !_asking
                  ? () => unawaited(_ask())
                  : null,
              icon: const Icon(Icons.person_add_alt),
              label: Text(l10n.addByIdSend),
            ),
          ),
          if (people.incoming.isNotEmpty) ...[
            SectionHeader(l10n.sectionIncoming),
            Note(l10n.incomingExplain),
            for (final request in people.incoming)
              _RequestCard(
                key: ValueKey('incoming-${request.userId}'),
                id: request.userId,
                actions: [
                  FilledButton(
                    key: ValueKey('accept-${request.userId}'),
                    onPressed: () =>
                        unawaited(_do(_core.people.accept(request.userId))),
                    child: Text(l10n.accept),
                  ),
                  OutlinedButton(
                    key: ValueKey('reject-${request.userId}'),
                    onPressed: () =>
                        unawaited(_do(_core.people.reject(request.userId))),
                    child: Text(l10n.reject),
                  ),
                  TextButton(
                    onPressed: () =>
                        unawaited(_do(_core.people.block(request.userId))),
                    child: Text(l10n.block),
                  ),
                ],
              ),
          ],
          SectionHeader(l10n.sectionPeople),
          if (people.matches.isEmpty)
            Note(l10n.emptyPeople, key: const ValueKey('people-empty'))
          else
            for (final person in people.matches)
              _PersonCard(
                key: ValueKey('person-${person.userId}'),
                name: people.nameOf(person.userId),
                label: markerLabel(people, person.userId),
                id: people.nicknames.containsKey(person.userId)
                    ? person.userId
                    : null,
                status: l10n.peerStatus(
                  peers[person.userId],
                  fmt,
                  relayOnline: relay.isOnline,
                ),
                sharing:
                    relay.isOnline &&
                    peers[person.userId]?.status == PeerStatus.sharing,
                onActions: () => unawaited(_openActions(person)),
              ),
          if (people.outgoing.isNotEmpty) ...[
            SectionHeader(l10n.sectionOutgoing),
            Note(l10n.outgoingExplain),
            for (final request in people.outgoing)
              _RequestCard(
                key: ValueKey('outgoing-${request.userId}'),
                id: request.userId,
                actions: [
                  TextButton(
                    key: ValueKey('cancel-${request.userId}'),
                    onPressed: () =>
                        unawaited(_do(_core.people.cancel(request.userId))),
                    child: Text(l10n.cancelRequest),
                  ),
                ],
              ),
          ],
          if (people.blocked.isNotEmpty) ...[
            SectionHeader(l10n.sectionBlocked),
            for (final userId in people.blocked)
              _RequestCard(
                key: ValueKey('blocked-$userId'),
                id: userId,
                actions: [
                  TextButton(
                    key: ValueKey('unblock-$userId'),
                    onPressed: () =>
                        unawaited(_do(_core.people.unblock(userId))),
                    child: Text(l10n.unblock),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _RelayNote extends StatelessWidget {
  const _RelayNote({required this.text, this.onOpenSettings});

  final String text;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final open = onOpenSettings;
    return Card(
      key: const ValueKey('people-relay-note'),
      color: scheme.surfaceContainerHighest,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.cloud_off_outlined),
                  const SizedBox(width: 8),
                  Expanded(child: Text(text)),
                ],
              ),
            ),
            if (open != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: open,
                  child: Text(context.l10n.openSettings),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// An id with the buttons that act on it: a request or a block.
class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.id, required this.actions, super.key});

  final String id;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 8),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            displayId(id),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.start,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.end,
              children: actions,
            ),
          ),
        ],
      ),
    ),
  );
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.name,
    required this.label,
    required this.status,
    required this.sharing,
    required this.onActions,
    this.id,
    super.key,
  });

  final String name;
  final String label;

  /// The id, when [name] is a name the user gave.
  final String? id;
  final String status;
  final bool sharing;
  final VoidCallback onActions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final id = this.id;
    return Card(
      margin: const EdgeInsets.only(top: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onActions,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 4, 12),
          child: Row(
            children: [
              ExcludeSemantics(
                child: CircleAvatar(
                  backgroundColor: sharing
                      ? scheme.primary
                      : scheme.surfaceContainerHighest,
                  foregroundColor: sharing
                      ? scheme.onPrimary
                      : scheme.onSurfaceVariant,
                  child: Text(label, textScaler: TextScaler.noScaling),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: theme.textTheme.titleMedium),
                    if (id != null)
                      Text(
                        displayId(id),
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.bodySmall,
                      ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          sharing
                              ? Icons.share_location
                              : Icons.location_off_outlined,
                          size: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            status,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.l10n.personActions(name),
                onPressed: onActions,
                icon: const Icon(Icons.more_vert),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonSheet extends StatelessWidget {
  const _PersonSheet({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = Theme.of(context).colorScheme.error;
    Widget item(
      _PersonAction action,
      IconData icon,
      String label, {
      Color? color,
    }) => ListTile(
      key: ValueKey('person-${action.name}'),
      leading: Icon(icon, color: color),
      title: Text(label, style: color == null ? null : TextStyle(color: color)),
      onTap: () => Navigator.of(context).pop(action),
    );

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Semantics(
                header: true,
                child: Text(
                  name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            item(
              _PersonAction.showOnMap,
              Icons.map_outlined,
              l10n.personShowOnMap,
            ),
            item(_PersonAction.rename, Icons.edit_outlined, l10n.personRename),
            item(
              _PersonAction.safetyCode,
              Icons.verified_user_outlined,
              l10n.personSafetyCode,
            ),
            item(
              _PersonAction.remove,
              Icons.person_remove_outlined,
              l10n.remove,
              color: error,
            ),
            item(_PersonAction.block, Icons.block, l10n.block, color: error),
          ],
        ),
      ),
    );
  }
}

/// Asks for the name the user wants to see for someone. Pops with the
/// typed text (empty: no name), or null when cancelled.
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _name = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.renameTitle),
      content: TextField(
        key: const ValueKey('rename-field'),
        controller: _name,
        autofocus: true,
        maxLength: PeopleController.maxNicknameLength,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          labelText: l10n.renameField,
          helperText: l10n.renameHint,
          helperMaxLines: 6,
        ),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('rename-save'),
          onPressed: () => Navigator.of(context).pop(_name.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// The code both sides compare to be sure the relay gave each of them the
/// other's real keys.
class _SafetyCodeDialog extends StatefulWidget {
  const _SafetyCodeDialog({required this.me, required this.person});

  final Identity me;
  final Person person;

  @override
  State<_SafetyCodeDialog> createState() => _SafetyCodeDialogState();
}

class _SafetyCodeDialogState extends State<_SafetyCodeDialog> {
  late final Future<String> _code = safetyCode(
    userIdA: widget.me.userId ?? '',
    signPubA: widget.me.signPub,
    encPubA: widget.me.encPub,
    userIdB: widget.person.userId,
    signPubB: widget.person.signPub,
    encPubB: widget.person.encPub,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.personSafetyCode),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FutureBuilder<String>(
            future: _code,
            builder: (context, snapshot) {
              final code = snapshot.data;
              if (code == null) {
                return const SizedBox(
                  height: 40,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              // The same Latin digits on both devices, whatever their
              // language, so the two people compare like with like.
              return FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: SelectableText(
                  code,
                  key: const ValueKey('safety-code'),
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(letterSpacing: 2),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Text(l10n.safetyCodeExplain),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.close),
        ),
      ],
    );
  }
}
