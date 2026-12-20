import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ledger.dart';

/// Null for a picture that could not be read.
typedef Picked = List<NewAttachment?>;

/// How to look at the words of a picture. No way finds everything on every
/// slip, so they are tried in this order.
enum ReadingWay {
  /// Lines from left to right, which keeps a label and its amount together.
  lines,

  /// Every bit of text wherever it is.
  scattered,

  /// Lines again, after a drawing behind the text was made lighter.
  contrast,
}

/// The pictures that belong to entries, as files. There are none here, which
/// is what most tests need.
class AttachmentFiles {
  const AttachmentFiles();

  /// Lets the user pick pictures and keeps a copy of each. Empty when they
  /// backed out.
  Future<Picked> pick() async => const [];

  /// Lets the user pick slips, which [nextSlip] then gives one by one. False
  /// when they backed out.
  Future<bool> pickSlips() async => false;

  /// Keeps a copy of the next slip that was picked or shared with the app.
  /// Null when there is none left. The slip in it is null when the picture
  /// could not be read.
  Future<({NewSlip? slip})?> nextSlip() async => null;

  /// What the QR codes on [file] say. Empty when there are none, or when it
  /// could not be read.
  Future<List<String>> codes(String file) async => const [];

  /// The words on [file], line by line. Takes seconds. Empty when nothing
  /// could be read.
  Future<String> text(String file, ReadingWay way) async => '';

  /// [then] is called when slips are shared while the app is open.
  void onSlips(VoidCallback? then) {}

  /// Where they are. Null for nowhere.
  Future<Directory?> folder() async => null;

  /// Which of [files] are here. They are as good as new afterwards, so that
  /// [tidy] leaves them alone until they are used.
  Future<Set<String>> among(Set<String> files) async {
    final folder = await this.folder();
    final here = <String>{};
    for (final f in files) {
      if (folder == null) break;
      try {
        await File('${folder.path}/$f').setLastModified(DateTime.now());
        here.add(f);
      } on FileSystemException {
        continue;
      }
    }
    return here;
  }

  /// Moves [files] here from another folder of the app.
  Future<void> take(Directory from, Set<String> files) async {
    final folder = await this.folder();
    if (folder == null || files.isEmpty) return;
    await folder.create(recursive: true);
    for (final f in files) {
      // Also over the same one, which makes it new again for [tidy].
      await File('${from.path}/$f').rename('${folder.path}/$f');
    }
  }

  /// How long a file nobody needs is left alone: its entry may not be saved
  /// yet, or deleting it may still be taken back.
  static const grace = Duration(days: 1);

  /// Removes the files that belong to nothing any more.
  Future<void> tidy(Ledger ledger) async {
    final folder = await this.folder();
    if (folder == null || !folder.existsSync()) return;
    final since = DateTime.now().subtract(grace);
    final needed = await ledger.neededFiles(since: since);
    await for (final file in folder.list()) {
      if (file is! File || needed.contains(file.uri.pathSegments.last)) {
        continue;
      }
      try {
        if ((await file.lastModified()).isBefore(since)) await file.delete();
      } on FileSystemException {
        // Gone or finished meanwhile. The others still get their turn.
        continue;
      }
    }
  }
}

/// The other half is Attachments.kt.
class AndroidAttachmentFiles extends AttachmentFiles {
  const AndroidAttachmentFiles([this.name = 'attachments']);

  /// The made-up data of the preview must have a folder of its own: tidying
  /// up with it would remove every real picture.
  const AndroidAttachmentFiles.preview() : this('attachments-preview');

  final String name;

  static const _channel = MethodChannel('jodjang/attachments');

  @override
  Future<Picked> pick() async => [
    for (final p
        in await _channel.invokeListMethod<Map<Object?, Object?>?>('pick', {
              'folder': name,
            }) ??
            const <Map<Object?, Object?>?>[])
      p == null
          ? null
          : (file: p['file']! as String, hash: p['hash']! as String),
  ];

  @override
  Future<bool> pickSlips() async =>
      await _channel.invokeMethod<bool>('pickSlips', {'folder': name}) ?? false;

  @override
  Future<List<String>> codes(String file) async {
    try {
      return await _channel.invokeListMethod<String>('codes', {
            'folder': name,
            'file': file,
          }) ??
          const [];
    } on PlatformException {
      return const [];
    }
  }

  @override
  Future<String> text(String file, ReadingWay way) async {
    try {
      return await _channel.invokeMethod<String>('text', {
            'folder': name,
            'file': file,
            'way': way.name,
          }) ??
          '';
    } on PlatformException {
      return '';
    }
  }

  @override
  Future<({NewSlip? slip})?> nextSlip() async {
    final next = await _channel.invokeMapMethod<String, Object?>('nextSlip', {
      'folder': name,
    });
    if (next == null) return null;
    if (next['file'] == null) return (slip: null);
    final at = next['savedAt'] as int?;
    return (
      slip: (
        file: next['file']! as String,
        hash: next['hash']! as String,
        name: next['name'] as String?,
        // Other apps may say anything, also what no date can be.
        savedAt: at == null || at < 0 || at > 4102444800000
            ? null
            : DateTime.fromMillisecondsSinceEpoch(at),
      ),
    );
  }

  @override
  void onSlips(VoidCallback? then) =>
      _channel.setMethodCallHandler(then == null ? null : (_) async => then());

  @override
  Future<Directory?> folder() async =>
      switch (await _channel.invokeMethod<String>('folder', {'folder': name})) {
        final path? => Directory(path),
        null => null,
      };
}

final attachmentFilesProvider = Provider<AttachmentFiles>(
  (_) => const AttachmentFiles(),
);

/// Asked for once, when the first picture is shown.
final attachmentFolderProvider = FutureProvider<Directory?>(
  (ref) => ref.watch(attachmentFilesProvider).folder(),
);
