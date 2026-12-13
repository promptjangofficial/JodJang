import 'package:flutter/services.dart';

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

  /// Null when the user backed out.
  static Future<Uint8List?> open() => _channel.invokeMethod<Uint8List>('open');
}
