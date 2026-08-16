import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:provider/provider.dart';

import '../../../core/services/ble_service.dart';
import '../../../shared/components/headers/custom_app_bar.dart';

/// Developer diagnostic for Safety Connection (BLE) — not a user-facing feature.
class BleDiagnosticScreen extends StatefulWidget {
  const BleDiagnosticScreen({super.key});

  @override
  State<BleDiagnosticScreen> createState() => _BleDiagnosticScreenState();
}

class _BleDiagnosticScreenState extends State<BleDiagnosticScreen> {
  final _messageController = TextEditingController();
  final List<String> _logs = [];
  StreamSubscription<String>? _logSubscription;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _logSubscription ??= context.read<BleService>().logsStream.listen((log) {
      if (mounted) setState(() => _logs.insert(0, log));
    });
  }

  @override
  void dispose() {
    _logSubscription?.cancel();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ble = context.read<BleService>();

    return Scaffold(
      appBar: const CustomAppBar(title: 'Diagnostik Safety Connection'),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StreamBuilder(
              stream: ble.statusStream,
              initialData: ble.status,
              builder: (context, snapshot) {
                final status = snapshot.data ?? ble.status;
                return Card(
                  child: ListTile(
                    leading: Icon(
                      status.name.contains('connected') ||
                              status.name.contains('host')
                          ? Icons.bluetooth_connected
                          : Icons.bluetooth,
                    ),
                    title: const Text('Safety Connection'),
                    subtitle: Text(status.name.toUpperCase()),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: ble.startHost,
                    child: const Text('Mulai Sesi'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: ble.stopHost,
                    child: const Text('Stop Host'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: ble.scanDevices,
                icon: const Icon(Icons.search),
                label: const Text('Temukan Anggota'),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Anggota / Perangkat',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              flex: 2,
              child: StreamBuilder<List<ScanResult>>(
                stream: ble.devicesStream,
                initialData: ble.devices,
                builder: (context, snapshot) {
                  final devices = snapshot.data ?? [];
                  if (devices.isEmpty) {
                    return const Center(
                      child: Text('Belum ada anggota terdeteksi'),
                    );
                  }
                  return ListView.builder(
                    itemCount: devices.length,
                    itemBuilder: (context, index) {
                      final result = devices[index];
                      final name = result.device.platformName.isNotEmpty
                          ? result.device.platformName
                          : result.advertisementData.advName;
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.bluetooth),
                          title: Text(
                            name.isEmpty ? 'Unknown BLE Device' : name,
                          ),
                          subtitle: Text(
                            '${result.device.remoteId}\nRSSI: ${result.rssi}',
                          ),
                          trailing: ElevatedButton(
                            onPressed: () => ble.connectToDevice(result.device),
                            child: const Text('CONNECT'),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            TextField(
              controller: _messageController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Pesan...',
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        ble.sendMessage(_messageController.text.trim()),
                    icon: const Icon(Icons.send),
                    label: const Text('SEND'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: ble.disconnect,
                  child: const Text('DISCONNECT'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text('LOG', style: TextStyle(fontWeight: FontWeight.bold)),
            Expanded(
              flex: 2,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListView.builder(
                  itemCount: _logs.length,
                  itemBuilder: (_, i) => Text(
                    _logs[i],
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
