/// Runtime switches for local-first development.
abstract final class AppEnvironment {
  /// When true: GPS, BLE proximity, notifications, and repositories use mocks.
  static const bool mockMode = bool.fromEnvironment(
    'USE_MOCK_SERVICES',
    defaultValue: false,
  );
}
