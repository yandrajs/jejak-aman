import 'package:flutter/services.dart';

abstract interface class NotificationService {
  Future<void> showLocal({required String title, required String body});

  /// Legacy helper used by older call sites.
  Future<void> showLocalSafetyAlert(String message);
}

/// Development implementation: keeps notifications local to the app session.
class MockNotificationService implements NotificationService {
  final List<String> events = [];

  @override
  Future<void> showLocal({required String title, required String body}) async {
    events.add('$title — $body');
  }

  @override
  Future<void> showLocalSafetyAlert(String message) async =>
      events.add(message);
}

/// Uses the Android notification bridge in the existing native module.
class PlatformNotificationService implements NotificationService {
  static const _channel = MethodChannel('ble_poc/native');

  @override
  Future<void> showLocal({required String title, required String body}) async {
    try {
      await _channel.invokeMethod('sendNotification', {
        'title': title,
        'body': body,
      });
    } on MissingPluginException {
      // Non-Android targets do not have a notification bridge.
    }
  }

  @override
  Future<void> showLocalSafetyAlert(String message) =>
      showLocal(title: 'JejakAman', body: message);
}
