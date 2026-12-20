import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../art/pictures.dart';
import '../../data/database.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/card.dart';
import '../../ui/panel.dart';
import '../../ui/toast.dart';
import '../attachments/attachment_files.dart';
import '../entry/entry_form.dart';
import 'slip_reading.dart';

/// The slips that wait to become entries, oldest first.
final slipsProvider = StreamProvider<List<SlipRow>>(
  (ref) => ref.watch(ledgerProvider).watchSlips(),
);

final slipIntakeProvider = Provider<SlipIntake>(SlipIntake.new);

/// Takes in what was shared or picked, one slip after another. They are stored
/// at once, also while the app is locked, and shown when [onFresh] is there.
class SlipIntake {
  SlipIntake(this._ref);

  final Ref _ref;
  bool _running = false;
  bool _more = false;

  /// Whether the first one of what came in last was shown.
  bool _shown = false;
  SlipRow? _fresh;

  /// Whether [showSlips] has them open.
  bool _queueOpen = false;
  ValueChanged<SlipRow>? _open;

  /// [open] is called with the first slip as soon as it is there, while others
  /// may still be on their way.
  void onFresh(ValueChanged<SlipRow>? open) {
    _open = open;
    _tell();
  }

  void _tell() {
    final slip = _fresh;
    if (slip == null || _open == null) return;
    _fresh = null;
    _open!(slip);
  }

  Future<void> run(Strings s) async {
    _more = true;
    _shown = false;
    if (_running) return;
    _running = true;
    final files = _ref.read(attachmentFilesProvider);
    final ledger = _ref.read(ledgerProvider);
    var failed = false;
    try {
      while (_more) {
        _more = false;
        for (
          var next = await files.nextSlip();
          next != null;
          next = await files.nextSlip()
        ) {
          final slip = next.slip;
          if (slip == null) {
            failed = true;
            continue;
          }
          try {
            final row = await ledger.addSlip(slip);
            if (_shown) continue;
            _shown = true;
            _fresh = row;
            _tell();
          } on Object {
            failed = true;
          }
        }
      }
    } on Object {
      failed = true;
    } finally {
      _running = false;
    }
    if (failed) showToast(s.pictureFailed);
  }

  /// Lets the user pick slips.
  Future<void> pick(Strings s) async {
    try {
      if (!await _ref.read(attachmentFilesProvider).pickSlips()) return;
    } on PlatformException catch (e) {
      // Tapped twice: the pictures are open already.
      if (e.code != 'busy') showToast(s.pictureFailed);
      return;
    } on Object {
      return showToast(s.pictureFailed);
    }
    await run(s);
  }
}

/// Takes in slips as long as the app is there. Has to be outside the lock, or
/// what was shared would be lost when the user does not unlock.
class SlipWatch extends ConsumerStatefulWidget {
  const SlipWatch({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SlipWatch> createState() => _SlipWatchState();
}

class _SlipWatchState extends ConsumerState<SlipWatch> {
  late final AttachmentFiles _files;

  @override
  void initState() {
    super.initState();
    _files = ref.read(attachmentFilesProvider)..onSlips(_take);
    WidgetsBinding.instance.addPostFrameCallback((_) => _take());
  }

  void _take() {
    if (mounted) ref.read(slipIntakeProvider).run(Strings.of(context)).ignore();
  }

  @override
  void dispose() {
    _files.onSlips(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Opens the slips that wait, one after another, beginning with [first]. Once
/// only: what comes in meanwhile joins the line.
void showSlips(BuildContext context, {SlipRow? first}) {
  final intake = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(slipIntakeProvider);
  if (intake._queueOpen) return;
  intake._queueOpen = true;
  showPanel<void>(
    context,
    (_) => SlipQueue(first: first),
    // The picture takes room as well.
    maxHeight: 900,
  ).whenComplete(() => intake._queueOpen = false).ignore();
}

/// The entry form for one slip after another.
class SlipQueue extends ConsumerStatefulWidget {
  const SlipQueue({super.key, this.first});

  /// Newer ones come next, then the older.
  final SlipRow? first;

  @override
  ConsumerState<SlipQueue> createState() => _SlipQueueState();
}

class _SlipQueueState extends ConsumerState<SlipQueue> {
  /// Those that were here already: written down, removed or left for later.
  final Set<String> _passed = {};

  /// Those of them that do not wait any more.
  final Set<String> _gone = {};
  late SlipRow? _now = widget.first;

  /// Those that waited before the first one. Null until that is in line.
  Set<String>? _older;
  bool _closed = false;

  List<SlipRow> _ahead(List<SlipRow> waiting) {
    final left = [
      for (final slip in waiting)
        if (!_passed.contains(slip.id) && slip.id != _now?.id) slip,
    ];
    bool older(SlipRow slip) => _older?.contains(slip.id) ?? false;
    return [...left.where((s) => !older(s)), ...left.where(older)];
  }

  /// Finds out who waited before, and puts those back in line that wait again
  /// because of Undo.
  void _sort(List<SlipRow> waiting) {
    final ids = {for (final slip in waiting) slip.id};
    if (_older == null && ids.contains(widget.first?.id)) {
      _older = ids.takeWhile((id) => id != widget.first!.id).toSet();
    }
    _passed.removeWhere((id) => ids.contains(id) && _gone.remove(id));
    _gone.addAll(_passed.difference(ids));
  }

  /// Goes on from [slip]. Nothing when that happened already, as the buttons
  /// can be tapped until it is out of sight.
  void _next(SlipRow slip) {
    if (!mounted || _closed || _now?.id != slip.id) return;
    _passed.add(slip.id);
    final next = _ahead(ref.read(slipsProvider).value ?? const []).firstOrNull;
    if (next == null) return _close();
    setState(() => _now = next);
  }

  void _close() {
    if (!mounted || _closed) return;
    _closed = true;
    Navigator.pop(context);
  }

  Future<void> _remove(SlipRow slip) async {
    if (_closed || _now?.id != slip.id) return;
    final s = Strings.of(context);
    final ledger = ref.read(ledgerProvider);
    try {
      await ledger.deleteSlip(slip.id);
    } on Object {
      return showToast(s.saveFailed);
    }
    showToast(
      s.slipRemoved,
      action: s.undo,
      onAction: () => ledger.restoreSlip(slip.id),
    );
    _next(slip);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final waiting = ref.watch(slipsProvider).value;
    if (waiting != null) _sort(waiting);
    final now = _now ??= _ahead(waiting ?? const []).firstOrNull;
    if (now == null) {
      // The last one went while this was opening.
      if (waiting != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _close());
      }
      return const SizedBox.shrink();
    }
    final others = _ahead(waiting ?? const []);
    final ahead = others.length;
    final read = ref.watch(
      slipReadingProvider(now).select((r) => r.value?.done ?? false),
    );
    if (others.firstOrNull case final next? when read) {
      // Ready when this one is written down.
      ref.listen(slipReadingProvider(next), (_, _) {});
    }
    final at = _passed.length + 1;
    return ToastsOnTop(
      on: ahead > 0,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : Motion.move,
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.curve,
        child: EntryForm(
          key: ValueKey(now.id),
          slip: now,
          title: at + ahead == 1 ? s.slip : s.slipOf(at, at + ahead),
          actions: [
            if (ahead > 0)
              RoundButton(
                label: s.slipLater,
                onTap: () => _next(now),
                icon: Icons.skip_next_rounded,
              ),
            RoundButton(
              label: s.slipRemove,
              onTap: () => _remove(now),
              icon: Icons.delete_outline_rounded,
            ),
          ],
          onClose: _close,
          onDone: () => _next(now),
        ),
      ),
    );
  }
}

/// On the home page as long as slips wait.
class SlipsCard extends ConsumerWidget {
  const SlipsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final count = ref.watch(slipsProvider).value?.length ?? 0;
    return FlatCard(
      onTap: () => showSlips(context),
      child: Row(
        children: [
          const Art('receipt', size: 52, tinted: true),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.slipsWaiting(count), style: context.type.titleMedium),
                const SizedBox(height: 2),
                Text(s.slipsWaitingBody, style: context.type.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
