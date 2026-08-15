import 'package:flutter/material.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/routing/route_names.dart';
import '../../../core/repositories/member_repository.dart';
import '../../../core/services/ble_service.dart';
import '../../../data/local/local_safety_repository.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../data/models/safety_models.dart';
import '../../../services/group/ble_message_codec.dart';
import '../../../services/safety/safety_monitor_service.dart';
import '../../../shared/components/headers/session_action_bar.dart';
import '../widgets/group_map_view.dart';

class GroupDashboardScreen extends StatefulWidget {
  const GroupDashboardScreen({super.key});

  @override
  State<GroupDashboardScreen> createState() => _GroupDashboardScreenState();
}

class _GroupDashboardScreenState extends State<GroupDashboardScreen> {
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleAlerts();
      context.read<SafetyMonitorService>().refreshLocalLocationPreview();
    });
    _refreshGroup();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _refreshGroup(),
    );
  }

  Future<void> _handleAlerts() async {
    final safety = context.read<SafetyMonitorService>();
    // SESSION_END received via BLE: leave the dashboard immediately.
    if (safety.consumeSessionEndedByHost()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pendakian kelompok telah diselesaikan oleh host.'),
          ),
        );
        context.go(RouteNames.history);
      }
      return;
    }
    // Incoming SOS from a peer: surface the alarm UI.
    final sosMember = safety.consumeRemoteSos();
    if (sosMember != null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$sosMember mengirim sinyal SOS. Periksa kondisi kelompok.',
            ),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
        context.push(RouteNames.sos);
      }
      return;
    }
    if (safety.consumePendingDisconnectAlert ||
        safety.consumeOutOfRangeAlert()) {
      if (mounted) context.push(RouteNames.groupAlert);
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  /// Produces a human-readable reason for a finish-session failure without
  /// swallowing the original exception. The backend message is preferred when
  /// available; otherwise a clear offline/network explanation is returned.
  String _friendlyFinishError(Object error) {
    final raw = error.toString();
    final lower = raw.toLowerCase();

    if (lower.contains('not found') || raw.contains('404')) {
      const backend =
          'Kelompok tidak dikenali server (404). Periksa koneksi dan pastikan kelompok masih aktif.';
      return backend;
    }

    if (lower.contains('socket') ||
        lower.contains('connection') ||
        lower.contains('network') ||
        lower.contains('dioexception') ||
        lower.contains('timeout')) {
      return 'Tidak dapat menghubungi server. Data pendakian tetap tersimpan di perangkat dan akan disinkronkan saat online.';
    }

    return raw
        .replaceFirst('DioException [bad response]: ', '')
        .replaceFirst('Exception: ', '')
        .replaceFirst('Bad state: ', '')
        .trim();
  }

  Future<void> _refreshGroup() async {
    // Capture all context-dependent references BEFORE any await.
    final safety = context.read<SafetyMonitorService>();
    final id = safety.groupId;
    if (id == null || id.isEmpty) return;
    final ble = context.read<BleService>();
    final memberRepo = context.read<MemberRepository>();
    final localSafetyRepo = context.read<LocalSafetyRepository>();
    final localUserId = context.read<AuthProvider>().user?.id.toString();

    try {
      final localDeviceId = await ble.localDeviceId;
      if (!mounted) return;
      // Best-effort device registration; ignore failures (offline case).
      // NOTE: `Future<void>.catchError((_) {})` throws at runtime
      // ("must return a value of the future's type"), so a type-safe
      // `.then<void>(onError:)` handler is used instead.
      unawaited(
        memberRepo
            .registerDevice(localDeviceId)
            .then<void>(
              (_) {},
              onError: (Object e, StackTrace s) {
                debugPrint('[group] registerDevice best-effort failed: $e');
              },
            ),
      );

      final group = await memberRepo.getGroup(id);
      if (!mounted) return;

      await localSafetyRepo.cacheGroup(group);
      if (!mounted) return;

      final rawMembers = group['members'];
      if (rawMembers is List) {
        safety.mergeMembersFromApi(rawMembers);
      }
      safety.setGroupInfo(
        name: '${group['name']}',
        code: '${group['code']}',
        id: '${group['id']}',
        userId: localUserId,
      );
      unawaited(safety.refreshLocalLocationPreview());

      if (group['session_status'] == 'completed') {
        try {
          if (safety.isSessionActive) {
            await safety.finishSession();
          } else {
            // Member never started a local session, but the group is done.
            // Clear the persisted active-group pin so the completed group is
            // not restored as ACTIVE on the next app start.
            await safety.clearActiveGroup();
          }
        } catch (_) {
          // Kegagalan teardown lokal tidak boleh menghalangi keluar dashboard.
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Pendakian kelompok telah diselesaikan oleh host.'),
            ),
          );
          context.go(RouteNames.history);
        }
        return;
      }

      if (group['session_status'] == 'active' && !safety.isSessionActive) {
        await safety.startSession(
          hikingMode: HikingMode.group,
          name: '${group['name']}',
          groupId: '${group['id']}',
        );
      }
    } catch (_) {
      // Cached membership remains usable when offline.
    } finally {
      // BLE SESSION_END / disconnect alerts must be handled even when the
      // API poll failed (offline), otherwise members would stay stuck.
      if (mounted) await _handleAlerts();
    }
  }

  Future<void> _startSession(SafetyMonitorService safety) async {
    if (safety.groupId == null) return;
    // Capture context-dependent values before await.
    final memberRepo = context.read<MemberRepository>();
    final localSafetyRepo = context.read<LocalSafetyRepository>();
    final groupId = safety.groupId!;
    final groupName = safety.groupName;

    try {
      // Try to notify backend; if offline, start session locally.
      try {
        final group = await memberRepo
            .startGroupSession(groupId)
            .timeout(const Duration(seconds: 8));
        if (!mounted) return;
        await localSafetyRepo.cacheGroup(group);
      } catch (_) {
        // Backend unavailable — start session locally (offline-first).
      }
      if (!mounted) return;
      await safety.startSession(
        hikingMode: HikingMode.group,
        name: groupName,
        groupId: groupId,
      );
      if (mounted) await _refreshGroup();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final safety = context.watch<SafetyMonitorService>();
    final members = safety.members;
    final monitoredMembers = members.where((m) => !m.isLocal).toList();
    final connected = monitoredMembers
        .where(
          (m) =>
              m.status == SafetyStatus.safe ||
              m.status == SafetyStatus.approaching,
        )
        .length;
    final overall = safety.overallStatus;
    final isHost = members.any((m) => m.isLocal && m.isLeader);

    return PopScope(
      canPop: !safety.isSessionActive,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !context.mounted || !safety.isSessionActive) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Pendakian masih berlangsung'),
            content: const Text(
              'Kembali tanpa mengakhiri pendakian? Sistem keselamatan tetap berjalan.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Tetap Mendaki'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Kembali'),
              ),
            ],
          ),
        );
        if (leave == true && context.mounted) context.pop();
      },
      child: Scaffold(
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Kembali',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => context.pop(),
                    ),
                    const Icon(
                      Icons.cloud_off,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'JejakAman',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: AppColors.secondary,
                            ),
                          ),
                          const Text(
                            '🟢 OFFLINE — Safety system active',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryContainer,
                        borderRadius: AppRadius.pill,
                      ),
                      child: Text(
                        '${members.length} Anggota',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: GroupMapView(
                      members: members,
                      height: double.infinity,
                      onMemberTap: (member) {
                        context.push('${RouteNames.memberDetail}/${member.id}');
                      },
                    ),
                  ),
                  DraggableScrollableSheet(
                    initialChildSize: 0.34,
                    minChildSize: 0.22,
                    maxChildSize: 0.72,
                    builder: (context, scrollController) {
                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.97),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                          border: Border.all(color: AppColors.outlineVariant),
                          boxShadow: const [
                            BoxShadow(
                              blurRadius: 12,
                              offset: Offset(0, -2),
                              color: Color(0x22000000),
                            ),
                          ],
                        ),
                        child: ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(
                            AppSpacing.marginMobile,
                          ),
                          children: [
                            Center(
                              child: Container(
                                width: 42,
                                height: 4,
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: AppColors.outlineVariant,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ),
                            Text(
                              safety.groupName ?? 'Kelompok',
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              safety.groupCode == null
                                  ? 'Kode kelompok tidak tersedia'
                                  : 'Kode: ${safety.groupCode}',
                              style: const TextStyle(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            if (safety.groupCode != null)
                              TextButton.icon(
                                onPressed: () async {
                                  final code = safety.groupCode;
                                  if (code == null) return;
                                  await Clipboard.setData(
                                    ClipboardData(text: code),
                                  );
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Kode grup disalin.'),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.copy, size: 16),
                                label: const Text('Bagikan kode'),
                              ),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '$connected/${monitoredMembers.length} terdeteksi BLE',
                                    style: const TextStyle(
                                      color: AppColors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: overall.isUnsafe
                                        ? AppColors.errorContainer
                                        : overall.isWarning
                                        ? AppColors.warning.withValues(
                                            alpha: 0.18,
                                          )
                                        : AppColors.secondaryContainer,
                                    borderRadius: AppRadius.pill,
                                  ),
                                  child: Text(
                                    overall.shortLabel,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: overall.isUnsafe
                                          ? AppColors.onErrorContainer
                                          : overall.isWarning
                                          ? AppColors.warning
                                          : AppColors.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'GROUP MEMBERS',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            ...members.map(
                              (m) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _MemberTile(
                                  member: m,
                                  onTap: () => context.push(
                                    '${RouteNames.memberDetail}/${m.id}',
                                  ),
                                ),
                              ),
                            ),
                            if (!safety.isSessionActive && isHost)
                              ElevatedButton.icon(
                                icon: const Icon(Icons.play_arrow),
                                label: const Text('Mulai Pendakian'),
                                onPressed: () => _startSession(safety),
                              ),
                            if (!safety.isSessionActive && !isHost)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Text(
                                  'Menunggu host memulai pendakian.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            if (safety.isSessionActive && isHost)
                              OutlinedButton.icon(
                                icon: const Icon(Icons.stop_circle_outlined),
                                label: const Text('Selesaikan Pendakian'),
                                onPressed: () async {
                                  final ok = await showDialog<bool>(
                                    context: context,
                                    builder: (dialogContext) => AlertDialog(
                                      title: const Text(
                                        'Selesaikan pendakian?',
                                      ),
                                      content: const Text(
                                        'Track dan event akan disimpan di perangkat.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(
                                            dialogContext,
                                            false,
                                          ),
                                          child: const Text('Batal'),
                                        ),
                                        ElevatedButton(
                                          onPressed: () => Navigator.pop(
                                            dialogContext,
                                            true,
                                          ),
                                          child: const Text('Selesaikan'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (ok == true && context.mounted) {
                                    if (safety.groupId != null) {
                                      unawaited(
                                        context
                                            .read<BleService>()
                                            .broadcastMessage(
                                              BleMessageCodec.sessionEnd(
                                                groupId: safety.groupId!,
                                                timestamp: DateTime.now(),
                                              ),
                                            ),
                                      );
                                      try {
                                        await context
                                            .read<MemberRepository>()
                                            .finishGroupSession(safety.groupId!)
                                            .timeout(
                                              const Duration(seconds: 10),
                                            );
                                      } catch (error) {
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Pendakian gagal diselesaikan di server: ${_friendlyFinishError(error)}',
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    }
                                    // Finish the local session regardless of
                                    // backend outcome so the user is never stuck
                                    // in an active session on their own device.
                                    await safety.finishSession();
                                    if (context.mounted) {
                                      context.go(RouteNames.history);
                                    }
                                  }
                                },
                              ),
                            TextButton(
                              onPressed: () =>
                                  context.push(RouteNames.groupAlert),
                              child: const Text('Lihat peringatan disconnect'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SessionActionBar(
          onSayaAman: () {
            // Real "Saya Aman" check-in: persist + broadcast to peers so the
            // group sees this member as safe and refreshes their last-seen.
            final safetyCtx = context.read<SafetyMonitorService>();
            unawaited(safetyCtx.checkInSafe());
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Status AMAN tercatat dan dikirim ke anggota.'),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member, required this.onTap});

  final GroupMemberSafety member;
  final VoidCallback onTap;

  Color get _accent => member.isLocal
      ? AppColors.secondary
      : switch (member.status) {
          SafetyStatus.unknown => AppColors.outline,
          SafetyStatus.safe || SafetyStatus.approaching => AppColors.secondary,
          SafetyStatus.outOfRange || SafetyStatus.warning => AppColors.warning,
          SafetyStatus.notDetected => AppColors.error,
        };

  String get _roleLabel {
    if (member.isLeader) return 'HOST';
    return 'MEMBER';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Material(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(
              color: (!member.isLocal && member.status.isUnsafe)
                  ? _accent
                  : AppColors.outlineVariant,
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: _accent.withValues(alpha: 0.15),
                child: Icon(
                  member.isLocal ? Icons.person : Icons.sensors,
                  color: _accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.isLocal ? '${member.name} (Anda)' : member.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      !member.isLocal && member.distanceMeters > 0
                          ? '$_roleLabel · ±${member.distanceMeters.toStringAsFixed(0)}m (BLE)'
                          : _roleLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      member.formatLastLocationAge(now),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.12),
                  borderRadius: AppRadius.pill,
                ),
                child: Text(
                  member.isLocal ? 'Aman' : member.status.shortLabel,
                  style: TextStyle(
                    color: _accent,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
