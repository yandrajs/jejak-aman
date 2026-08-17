import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/constants/storage_keys.dart';
import '../../../core/network/api_client.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/services/storage_service.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../services/safety/safety_monitor_service.dart';
import '../../../shared/components/headers/jejakaman_bottom_nav.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _safetyCheck = true;
  bool _proximityAlert = true;
  final _apiUrlController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _apiUrlController.text = context.read<ApiClient>().baseUrl;
      }
    });
  }

  @override
  void dispose() {
    _apiUrlController.dispose();
    super.dispose();
  }

  Future<void> _saveApiUrl() async {
    final error = await context.read<ApiClient>().setBaseUrl(
      _apiUrlController.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error ?? 'URL server disimpan.')));
  }

  Future<void> _logout() async {
    await context.read<AuthProvider>().logout();
    final storage = await StorageService.init();
    await storage.remove(StorageKeys.offlineMode);
    if (!mounted) return;
    context.go(RouteNames.login);
  }

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final displayName = user?.name ?? 'Mode Offline';
    final displaySub = user?.email ?? 'Belum login — safety core tetap aktif';

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const JejakAmanStatusBar(centerTitle: 'Pengaturan'),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.marginMobile),
        children: [
          const Text(
            'Settings',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'Account',
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryContainer,
                    child: Icon(
                      Icons.person,
                      color: AppColors.onPrimaryContainer,
                    ),
                  ),
                  title: Text(displayName),
                  subtitle: Text(displaySub),
                ),
                if (auth.isLoggedIn)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _logout,
                      icon: const Icon(Icons.logout),
                      label: const Text('Logout'),
                    ),
                  )
                else
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => context.go(RouteNames.login),
                      icon: const Icon(Icons.login),
                      label: const Text('Login untuk sync'),
                    ),
                  ),
              ],
            ),
          ),
          _Section(
            title: 'Safety Features',
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Safety Check'),
                  value: _safetyCheck,
                  onChanged: (v) => setState(() => _safetyCheck = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Proximity Alert'),
                  value: _proximityAlert,
                  onChanged: (v) => setState(() => _proximityAlert = v),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Connectivity',
            child: Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.cloud_off,
                    color: AppColors.primary,
                  ),
                  title: const Text('Offline Mode'),
                  subtitle: Text(safety.offlineStatus),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.map_outlined),
                  title: const Text('Offline Maps'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(RouteNames.offlineMap),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.wifi_tethering),
                  title: const Text('Safety Connection'),
                  subtitle: const Text('Diagnostik teknis (developer)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(RouteNames.bleDiagnostic),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Server / API',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _apiUrlController,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'API Base URL',
                    hintText: 'https://example.com/api/v1',
                    helperText:
                        'Gunakan URL ngrok / LAN / emulator. Berlaku tanpa rebuild.',
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: _saveApiUrl,
                    child: const Text('Simpan URL Server'),
                  ),
                ),
              ],
            ),
          ),
          _Section(
            title: 'Emergency Contacts',
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.contact_phone_outlined),
              title: const Text('Kelola kontak darurat'),
              subtitle: const Text('Lokal dulu, sync ke BE saat online'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(RouteNames.emergencyContacts),
            ),
          ),
          _Section(
            title: 'About',
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('JejakAman'),
                SizedBox(height: 4),
                Text(
                  'Teman Aman di Setiap Jejak',
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
                SizedBox(height: 4),
                Text('Versi 1.0.0 · Local-first safety companion'),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: const JejakAmanBottomNav(selectedIndex: 3),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 12,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}
