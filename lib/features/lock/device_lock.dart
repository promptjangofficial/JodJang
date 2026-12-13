import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What came of asking for the screen lock.
enum LockAnswer {
  yes,
  no,

  /// The device has no screen lock, so there is nothing to ask for.
  none,
}

/// The screen lock of the device. Does nothing here, which is what tests need.
class DeviceLock {
  const DeviceLock();

  /// Whether the device has a screen lock at all.
  Future<bool> available() async => true;

  /// Asks the user to unlock. [title] says what for.
  Future<LockAnswer> ask(String title) async => LockAnswer.yes;

  /// Keeps what the app shows out of the list of recent apps.
  Future<void> cover({required bool on}) async {}
}

/// The other half is DeviceLock.kt.
class AndroidDeviceLock extends DeviceLock {
  const AndroidDeviceLock();

  static const _channel = MethodChannel('jodjang/lock');

  @override
  Future<bool> available() async =>
      await _channel.invokeMethod<bool>('available') ?? false;

  @override
  Future<LockAnswer> ask(String title) async =>
      switch (await _channel.invokeMethod<String>('ask', {'title': title})) {
        'yes' => LockAnswer.yes,
        'none' => LockAnswer.none,
        _ => LockAnswer.no,
      };

  @override
  Future<void> cover({required bool on}) =>
      _channel.invokeMethod('cover', {'on': on});
}

final deviceLockProvider = Provider<DeviceLock>((_) => const DeviceLock());
