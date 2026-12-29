import 'dart:io';

import 'package:flutter/services.dart';

/// What was in the file of a backup. Its pictures are [files] in [folder],
/// which is only there until the backup is restored or not.
typedef OpenedBackup = ({Uint8List data, Directory folder, Set<String> files});

/// Android's own file picker, so the user decides where files go and the app
/// needs no storage permission. The other half is MainActivity.kt.
abstract final class Files {
  static const _channel = MethodChannel('jodjang/files');

  /// False when the user backed out.
  static Future<bool> save({
    required String name,
    required String type,
    required Uint8List bytes,
  }) async =>
      await _channel.invokeMethod<bool>('save', {
        'name': name,
        'type': type,
        'bytes': bytes,
      }) ??
      false;

  /// Saves a backup with its pictures, which are [files] in [folder].
  static Future<bool> saveBackup({
    required String name,
    required Uint8List data,
    required Directory? folder,
    required List<String> files,
  }) async =>
      await _channel.invokeMethod<bool>('save', {
        'name': name,
        'type': 'application/zip',
        'bytes': data,
        'folder': folder?.path,
        'files': files,
      }) ??
      false;

  /// Lets the user pick a folder, which the app may use until
  /// [releaseFolder]. Null when they backed out.
  static Future<({String uri, String name})?> pickFolder() async {
    final picked = await _channel.invokeMapMethod<String, String>('pickFolder');
    return picked == null
        ? null
        : (uri: picked['uri']!, name: picked['name'] ?? '');
  }

  static Future<void> releaseFolder(String uri) =>
      _channel.invokeMethod<void>('releaseFolder', {'uri': uri});

  /// Saves a backup made at [time] into a folder that was picked for it, without asking. Of
  /// the files with this [id] only the newest [keep] stay.
  static Future<void> saveInto(
    String into, {
    required String id,
    required String time,
    required int keep,
    required Uint8List data,
    required Directory? folder,
    required List<String> files,
  }) => _channel.invokeMethod<void>('saveInto', {
    'into': into,
    'id': id,
    'time': time,
    'keep': keep,
    'bytes': data,
    'folder': folder?.path,
    'files': files,
  });

  /// Null when the user backed out.
  static Future<OpenedBackup?> openBackup() async {
    final opened = await _channel.invokeMapMethod<String, Object?>('open');
    return opened == null
        ? null
        : (
            data: opened['data']! as Uint8List,
            folder: Directory(opened['folder']! as String),
            files: {...(opened['files']! as List<Object?>).cast<String>()},
          );
  }
}
