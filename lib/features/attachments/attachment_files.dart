import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/ledger.dart';

/// Null for a picture that could not be read.
typedef Picked = List<NewAttachment?>;

/// The pictures that belong to entries, as files. There are none here, which
/// is what most tests need.
class AttachmentFiles {
  const AttachmentFiles();

  /// Lets the user pick pictures and keeps a copy of each. Empty when they
  /// backed out.
  Future<Picked> pick() async => const [];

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
    final needed = await ledger.attachedFiles(since: since);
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
