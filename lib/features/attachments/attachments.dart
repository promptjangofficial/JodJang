import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/ledger.dart';
import '../../data/slip_reference.dart';
import '../../data/slip_source.dart';
import '../../l10n/gen/strings.dart';
import '../../state/providers.dart';
import '../../theme/tokens.dart';
import '../../ui/chip.dart';
import '../../ui/panel.dart';
import '../../ui/press.dart';
import '../../ui/toast.dart';
import '../slips/slip_note.dart';
import '../slips/slip_reading.dart';
import 'attachment_files.dart';

/// The pictures of a saved entry.
final attachmentsProvider = StreamProvider.autoDispose
    .family<List<AttachmentRow>, String>(
      (ref, entryId) => ref.watch(ledgerProvider).watchAttachments(entryId),
    );

/// Lets the user pick pictures, and says so when one could not be read.
Future<List<NewAttachment>> pickAttachments(
  AttachmentFiles files,
  Strings s,
) async {
  try {
    final picked = await files.pick();
    final kept = [for (final p in picked) ?p];
    if (kept.length < picked.length) showToast(s.pictureFailed);
    return kept;
  } on PlatformException catch (e) {
    // Tapped twice: the first one is still at it.
    if (e.code != 'busy') showToast(s.pictureFailed);
    return const [];
  } on Object {
    showToast(s.pictureFailed);
    return const [];
  }
}

/// Puts pictures with an entry that is saved already.
Future<void> attachTo(String entryId, WidgetRef ref, Strings s) async {
  final ledger = ref.read(ledgerProvider);
  final added = await pickAttachments(ref.read(attachmentFilesProvider), s);
  if (added.isEmpty) return;
  try {
    await ledger.addAttachments(entryId, added);
  } on Object {
    showToast(s.saveFailed);
  }
}

Future<void> _detach(Ledger ledger, AttachmentRow row, Strings s) async {
  try {
    await ledger.deleteAttachment(row.id);
  } on Object {
    return showToast(s.saveFailed);
  }
  showToast(
    s.pictureRemoved,
    action: s.undo,
    onAction: () => ledger.restoreAttachment(row.id),
  );
}

/// The pictures of a saved entry in one line. Adding and removing counts at
/// once. Nothing at all without any.
class EntryAttachments extends ConsumerWidget {
  const EntryAttachments(this.entryId, {super.key, this.edge = Space.m});

  final String entryId;
  final double edge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Strings.of(context);
    final rows = ref.watch(attachmentsProvider(entryId)).value ?? const [];
    ({String of, Widget text})? note;
    // One after another, up to the first slip.
    for (final r in rows) {
      final read = ref.watch(savedSlipProvider(r.file));
      if (read.isLoading) break;
      final code = read.value?.code;
      final source = read.value?.source;
      final reference =
          code?.reference ??
          switch (r.reference) {
            final text? => SlipReference(text).number,
            null => null,
          };
      if (source != null || reference != null) {
        note = (
          of: r.file,
          text: SlipSender(
            name: code != null
                ? senderOf(s, code)
                : switch (source) {
                    SlipSource.trueMoney => s.trueMoney,
                    SlipSource.paoTang => s.paoTang,
                    _ => null,
                  },
            reference: reference,
          ),
        );
        break;
      }
    }
    return AttachmentStrip(
      files: [for (final r in rows) r.file],
      note: note,
      edge: edge,
      onRemove: (file) {
        for (final r in rows) {
          if (r.file == file) _detach(ref.read(ledgerProvider), r, s);
        }
      },
    );
  }
}

/// Pictures as small squares in one line. Tapping one shows it large.
class AttachmentStrip extends StatelessWidget {
  const AttachmentStrip({
    super.key,
    required this.files,
    this.note,
    this.onRemove,
    this.edge = Space.m,
  });

  final List<String> files;

  /// Something to say beside one of them.
  final ({String of, Widget text})? note;

  /// Gets the file. Not its place, which can change while it is looked at.
  /// Null when they can only be looked at.
  final ValueChanged<String>? onRemove;
  final double edge;

  static const double _size = 60;

  static const double _tallest = 2 * _size;

  /// With the room below it, and with a note in large text beside it.
  static double height(TextScaler scaler, {required bool noted}) =>
      Space.s + (noted ? scaler.scale(_size).clamp(_size, _tallest) : _size);

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return const SizedBox.shrink();
    final s = Strings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s),
      child: Align(
        alignment: Alignment.centerLeft,
        child: LayoutBuilder(
          builder: (context, box) => ChipLine(
            edge: edge,
            children: [
              for (final (i, file) in files.indexed) ...[
                Press(
                  key: ValueKey(file),
                  label: s.pictureOf(i + 1, files.length),
                  style: PressStyle.marks,
                  radius: Corner.s,
                  color: context.colors.surface,
                  onTap: () => showAttachments(
                    context,
                    files: files,
                    at: i,
                    onRemove: onRemove,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Corner.s),
                    child: SizedBox.square(
                      dimension: _size,
                      child: _Picture(file, width: _size),
                    ),
                  ),
                ),
                if (note case (:final of, :final text) when of == file)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: _size,
                      // The rest of the line, up to the next picture.
                      maxWidth: math.max(
                        0,
                        box.maxWidth -
                            2 * edge -
                            (_size + Space.s) * math.min(files.length, 2),
                      ),
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: 1,
                      heightFactor: 1,
                      // With very large text it scrolls, or it would push the keypad
                      // off the screen.
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: _tallest),
                        child: SingleChildScrollView(child: text),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Adds pictures. Sits at the end of the note field.
class AttachButton extends StatelessWidget {
  const AttachButton({super.key, required this.onTap});

  /// Null while pictures are being read.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = Strings.of(context).addPictures;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Press(
        label: label,
        radius: 22,
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 44,
          child: Icon(
            Icons.attach_file_rounded,
            size: 22,
            color: onTap == null
                ? context.colors.border
                : context.colors.textSoft,
          ),
        ),
      ),
    );
  }
}

class _Picture extends ConsumerWidget {
  const _Picture(this.file, {this.width});

  final String file;

  /// Fills a square this wide. Null shows all of it, as large as it fits.
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folder = ref.watch(attachmentFolderProvider);
    final missing = Center(
      child: Icon(
        Icons.broken_image_outlined,
        size: 24,
        color: context.colors.textSoft,
      ),
    );
    if (folder.isLoading) return const SizedBox.shrink();
    final path = folder.value?.path;
    if (path == null) return missing;
    final width = this.width;
    return Image.file(
      File('$path/$file'),
      fit: width == null ? BoxFit.contain : BoxFit.cover,
      // A small one does not need all the memory of a large one.
      cacheWidth: width == null
          ? null
          : (width * MediaQuery.devicePixelRatioOf(context)).ceil(),
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => missing,
    );
  }
}

/// Shows pictures as large as the screen, starting with the one [at].
void showAttachments(
  BuildContext context, {
  required List<String> files,
  required int at,
  ValueChanged<String>? onRemove,
}) {
  final still = MediaQuery.disableAnimationsOf(context);
  Navigator.of(context)
      .push<void>(
        PageRouteBuilder(
          transitionDuration: still ? Duration.zero : Motion.move,
          reverseTransitionDuration: still ? Duration.zero : Motion.quick,
          pageBuilder: (_, _, _) =>
              AttachmentPage(files: files, at: at, onRemove: onRemove),
          transitionsBuilder: (_, animation, _, child) => FadeTransition(
            opacity: animation.drive(CurveTween(curve: Motion.curve)),
            child: child,
          ),
        ),
      )
      .ignore();
}

class AttachmentPage extends StatefulWidget {
  const AttachmentPage({
    super.key,
    required this.files,
    required this.at,
    this.onRemove,
  });

  final List<String> files;
  final int at;
  final ValueChanged<String>? onRemove;

  @override
  State<AttachmentPage> createState() => _AttachmentPageState();
}

class _AttachmentPageState extends State<AttachmentPage> {
  late final _pages = PageController(initialPage: widget.at);
  late int _at = widget.at;

  /// A finger moves an enlarged picture, not on to the next one.
  bool _large = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final remove = widget.onRemove;
    return Scaffold(
      body: Column(
        children: [
          PanelHeader(
            title: s.pictureOf(_at + 1, widget.files.length),
            onClose: () => Navigator.pop(context),
            actions: [
              if (remove != null)
                RoundButton(
                  label: s.removePicture,
                  icon: Icons.delete_outline_rounded,
                  onTap: () {
                    Navigator.pop(context);
                    remove(widget.files[_at]);
                  },
                ),
            ],
          ),
          const SizedBox(height: Space.s),
          Expanded(
            child: SafeArea(
              top: false,
              child: PageView(
                controller: _pages,
                physics: _large ? const NeverScrollableScrollPhysics() : null,
                onPageChanged: (i) => setState(() => _at = i),
                children: [
                  for (final (i, file) in widget.files.indexed)
                    _Zoom(
                      key: ValueKey(file),
                      onLarge: (large) {
                        if (large != _large) setState(() => _large = large);
                      },
                      child: Semantics(
                        image: true,
                        label: s.pictureOf(i + 1, widget.files.length),
                        child: _Picture(file),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two fingers or a double tap make it larger.
class _Zoom extends StatefulWidget {
  const _Zoom({super.key, required this.child, required this.onLarge});

  final Widget child;
  final ValueChanged<bool> onLarge;

  @override
  State<_Zoom> createState() => _ZoomState();
}

class _ZoomState extends State<_Zoom> {
  final _view = TransformationController();
  Offset _at = Offset.zero;

  static const double _close = 2.5;

  @override
  void initState() {
    super.initState();
    _view.addListener(
      () => widget.onLarge(_view.value.getMaxScaleOnAxis() > 1.01),
    );
  }

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  void _toggle() {
    final large = _view.value.getMaxScaleOnAxis() > 1.01;
    _view.value = large
        ? Matrix4.identity()
        // What was tapped stays where it is.
        : (Matrix4.identity()
            ..translateByDouble(
              -_at.dx * (_close - 1),
              -_at.dy * (_close - 1),
              0,
              1,
            )
            ..scaleByDouble(_close, _close, 1, 1));
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onDoubleTapDown: (d) => _at = d.localPosition,
    onDoubleTap: _toggle,
    child: InteractiveViewer(
      transformationController: _view,
      maxScale: 6,
      child: SizedBox.expand(child: widget.child),
    ),
  );
}
