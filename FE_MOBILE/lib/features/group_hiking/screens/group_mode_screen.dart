import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/repositories/hiking_repository.dart';
import '../../../core/repositories/member_repository.dart';
import '../../../core/services/ble_service.dart';
import '../../../data/local/local_safety_repository.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../services/group/group_member_mapper.dart';
import '../../../services/group/group_requirements_checker.dart';
import '../../../services/safety/safety_monitor_service.dart';
import '../../../shared/components/headers/jejakaman_status_bar.dart';

class GroupModeScreen extends StatefulWidget {
  const GroupModeScreen({super.key});

  @override
  State<GroupModeScreen> createState() => _GroupModeScreenState();
}

class _GroupModeScreenState extends State<GroupModeScreen> {
  final _joinCode = TextEditingController();
  final _groupName = TextEditingController();
  final _destination = TextEditingController();
  bool _busy = false;
  String? _errorMessage;

  @override
  void dispose() {
    _joinCode.dispose();
    _groupName.dispose();
    _destination.dispose();
    super.dispose();
  }

  // -----------------------------------------------------------------------
  // BACKEND-AUTHORITATIVE GROUP CREATION
  // The backend (Laravel) is the source of truth for group identity. A group
  // created here is persisted server-side immediately, so its code is stable
  // and joinable by other devices. We never fabricate a local-only group with
  // a made-up code: such a group would be invisible to the backend and could
  // never be joined by other devices (this was the root cause of "kode tidak
  // ditemukan" when other users tried to join).
  // -----------------------------------------------------------------------
  Future<Map<String, dynamic>> _createGroupOnServer({
    required String name,
    required String destination,
    required MemberRepository memberRepo,
    required HikingRepository hikingRepo,
  }) async {
    final routeId = await hikingRepo.firstActiveRouteId();
    if (routeId == null) {
      throw StateError(
        'Tidak ada rute pendakian tersedia di server. '
        'Hubungi operator basecamp untuk mendaftarkan rute.',
      );
    }

    final expedition = await memberRepo.createExpedition(
      routeId: routeId,
      mode: 'group',
    );
    final expeditionId = expedition['id'];
    if (expeditionId == null) {
      throw StateError('Server tidak mengembalikan data pendakian yang valid.');
    }

    return memberRepo.createGroup({
      'expedition_id': expeditionId,
      'name': name,
      'destination': destination,
      'member_limit': 20,
    });
  }

  Future<void> _start({required bool create}) async {
    if (_busy) return;

    // Validate inputs before any async work
    if (create && _groupName.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Nama kelompok wajib diisi.');
      return;
    }
    if (!create && _joinCode.text.trim().isEmpty) {
      setState(() => _errorMessage = 'Kode kelompok wajib diisi.');
      return;
    }

    setState(() {
      _busy = true;
      _errorMessage = null;
    });

    try {
      final ble = context.read<BleService>();
      final checker = GroupRequirementsChecker(ble);
      final requirements = await checker.check();
      if (!mounted) return;
      if (!requirements.ready) {
        setState(
          () => _errorMessage =
              requirements.blockingReason ?? 'Persyaratan belum terpenuhi.',
        );
        return;
      }

      // Read all providers before any await gap
      final safetyMonitor = context.read<SafetyMonitorService>();
      final localSafety = context.read<LocalSafetyRepository>();
      final authProvider = context.read<AuthProvider>();
      final memberRepo = context.read<MemberRepository>();
      final hikingRepo = context.read<HikingRepository>();
      final localUserId = authProvider.user?.id.toString() ?? '';

      // Register device ID (best-effort, ignore failures)
      unawaited(_tryRegisterDevice(ble, memberRepo));

      late final Map<String, dynamic> group;

      if (create) {
        final nameText = _groupName.text.trim();
        final destText = _destination.text.trim().isEmpty
            ? 'Tidak ditentukan'
            : _destination.text.trim();
        group = await _createGroupOnServer(
          name: nameText,
          destination: destText,
          memberRepo: memberRepo,
          hikingRepo: hikingRepo,
        );
      } else {
        final code = _joinCode.text.trim().toUpperCase();
        // Join via THE BACKEND only. The backend is the source of truth for
        // group membership: a code must exist server-side (created by a host).
        // We never try to "join" a group that happens to exist in this device's
        // local SQLite — that was a fabrication that could never work across
        // devices and reported false positives.
        group = await memberRepo.joinGroup(code);
      }

      if (!mounted) return;
      final groupId = '${group['id'] ?? ''}';
      final groupName = '${group['name'] ?? _groupName.text.trim()}';
      final groupCode = '${group['code'] ?? ''}';

      if (groupId.isEmpty || groupCode.isEmpty) {
        setState(
          () => _errorMessage =
              'Server tidak mengembalikan kelompok yang valid. Coba lagi.',
        );
        return;
      }

      await localSafety.cacheGroup(group);
      if (!mounted) return;

      safetyMonitor.setGroupInfo(
        name: groupName,
        code: groupCode,
        id: groupId,
        userId: localUserId,
      );

      final rawMembers = group['members'];
      if (rawMembers is List) {
        safetyMonitor.setMembers(
          GroupMemberMapper.fromApiMembers(
            rawMembers,
            localUserId: localUserId,
          ),
        );
      }

      if (!mounted) return;
      context.push(RouteNames.groupDashboard);
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = _friendlyError(error));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _tryRegisterDevice(BleService ble, MemberRepository repo) async {
    try {
      final deviceId = await ble.localDeviceId;
      await repo.registerDevice(deviceId).timeout(const Duration(seconds: 5));
    } catch (_) {
      // Best-effort only; registration failure must not block group creation.
    }
  }

  String _friendlyError(Object error) {
    // Prefer the backend's human-readable message when the server responded.
    if (error is DioException && error.response?.data is Map) {
      final body = Map<String, dynamic>.from(error.response!.data as Map);
      final message = body['message'];
      if (message is String && message.isNotEmpty) return message;
    }

    final msg = error.toString().toLowerCase();
    if (msg.contains('kode') ||
        msg.contains('code') ||
        msg.contains('expedition')) {
      return _stripPrefix(error.toString());
    }
    if (msg.contains('socket') ||
        msg.contains('network') ||
        msg.contains('connection') ||
        msg.contains('dioexception')) {
      return 'Tidak dapat terhubung ke server. Pastikan Laravel berjalan dan '
          'API_BASE_URL sudah dikonfigurasi dengan benar.';
    }
    if (msg.contains('timeout')) {
      return 'Koneksi lambat. Pastikan server dapat dijangkau lalu coba lagi.';
    }
    if (msg.contains('stateError') || msg.contains('state error')) {
      return _stripPrefix(error.toString());
    }
    return 'Terjadi kesalahan: ${_stripPrefix(error.toString())}';
  }

  String _stripPrefix(String raw) => raw
      .replaceAll('Exception: ', '')
      .replaceAll('Bad state: ', '')
      .replaceAll('StateError: ', '');

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    final hasActiveGroup = safety.groupId != null;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const JejakAmanStatusBar(
        showBack: true,
        centerTitle: 'Group Mode',
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.marginMobile),
        children: [
          const Text(
            'Group Mode',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
          ),
          if (hasActiveGroup) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: Column(
                children: [
                  Text(
                    'Anda sedang berada dalam kelompok ${safety.groupName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.onPrimaryContainer,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => context.push(RouteNames.groupDashboard),
                      child: const Text('Kembali ke Dashboard'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
          ],
          const SizedBox(height: 8),
          const Text(
            'Buat atau gabung kelompok. GPS dan Bluetooth wajib aktif.',
            style: TextStyle(color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.secondaryContainer,
              borderRadius: AppRadius.pill,
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.wifi_tethering,
                  size: 18,
                  color: AppColors.onSecondaryContainer,
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Safety Connection — Offline-First',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.onSecondaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: AppColors.onErrorContainer,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: AppColors.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
          // Create / join forms are only shown when no active group exists.
          // This prevents accidentally creating a brand-new group (with a new
          // code) while the user already belongs to an active group.
          if (!hasActiveGroup) ...[
            const SizedBox(height: AppSpacing.stackMd),
            _Card(
              title: 'Buat Kelompok',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Nama kelompok',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _groupName,
                    decoration: const InputDecoration(
                      hintText: 'cth: Tim Pendaki Rinjani',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tujuan (opsional)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _destination,
                    decoration: const InputDecoration(
                      hintText: 'cth: Puncak Rinjani',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Kode dibuat otomatis. Bagikan ke anggota agar dapat bergabung.',
                    style: TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _busy ? null : () => _start(create: true),
                      child: _busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Create Group'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _Card(
              title: 'Gabung Kelompok',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Masukkan kode',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _joinCode,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(hintText: 'JG7K2P'),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _start(create: false),
                      child: const Text('Join Group'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
