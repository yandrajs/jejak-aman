enum BleStatus {
  connected,
  disconnected,
  searching;

  static BleStatus fromString(String value) {
    switch (value.toLowerCase()) {
      case 'connected':
        return BleStatus.connected;
      case 'searching':
        return BleStatus.searching;
      default:
        return BleStatus.disconnected;
    }
  }

  String get label {
    switch (this) {
      case BleStatus.connected:
        return 'Terhubung';
      case BleStatus.searching:
        return 'Mencari';
      case BleStatus.disconnected:
        return 'Terputus';
    }
  }
}
