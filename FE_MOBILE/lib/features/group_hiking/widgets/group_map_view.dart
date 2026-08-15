import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/theme/colors.dart';
import '../../../app/theme/radius.dart';
import '../../../data/models/safety_models.dart';

/// Real map for group member locations using flutter_map.
class GroupMapView extends StatefulWidget {
  const GroupMapView({
    super.key,
    required this.members,
    this.onMemberTap,
    this.height = 280,
  });

  final List<GroupMemberSafety> members;
  final ValueChanged<GroupMemberSafety>? onMemberTap;
  final double height;

  @override
  State<GroupMapView> createState() => _GroupMapViewState();
}

class _GroupMapViewState extends State<GroupMapView> {
  final MapController _controller = MapController();
  bool _cameraInitialized = false;
  Set<String> _fittedMemberIds = const {};

  @override
  void didUpdateWidget(covariant GroupMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final locatedIds = widget.members
        .where((m) => m.lastLocation != null)
        .map((m) => m.id)
        .toSet();
    final hadNewLocations =
        !_cameraInitialized || !_fittedMemberIds.containsAll(locatedIds);
    if (hadNewLocations) {
      // Fit only when the camera was never initialized, or when a NEW member
      // got its first location. Do NOT re-fit on every position update — that
      // was the cause of the map "zooming itself" while members moved.
      _fitCamera();
      _fittedMemberIds = locatedIds;
    }
  }

  List<GroupMemberSafety> get _locatedMembers =>
      widget.members.where((m) => m.lastLocation != null).toList();

  void _fitCamera() {
    final located = _locatedMembers;
    if (located.isEmpty) {
      _cameraInitialized = false;
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (located.length == 1) {
        final point = located.first.lastLocation!;
        _controller.move(LatLng(point.latitude, point.longitude), 15);
      } else {
        final bounds = LatLngBounds.fromPoints(
          located
              .map(
                (m) =>
                    LatLng(m.lastLocation!.latitude, m.lastLocation!.longitude),
              )
              .toList(),
        );
        _controller.fitCamera(
          CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(48)),
        );
      }
      _cameraInitialized = true;
    });
  }

  Color _statusColor(SafetyStatus status) => switch (status) {
    SafetyStatus.unknown => AppColors.outline,
    SafetyStatus.safe || SafetyStatus.approaching => AppColors.secondary,
    SafetyStatus.warning || SafetyStatus.outOfRange => AppColors.warning,
    SafetyStatus.notDetected => AppColors.error,
  };

  @override
  Widget build(BuildContext context) {
    final located = _locatedMembers;
    if (!_cameraInitialized && located.isNotEmpty) {
      _fitCamera();
    }

    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _controller,
              options: MapOptions(
                initialCenter: located.isEmpty
                    ? const LatLng(-6.2, 106.8)
                    : LatLng(
                        located.first.lastLocation!.latitude,
                        located.first.lastLocation!.longitude,
                      ),
                initialZoom: located.length <= 1 ? 14 : 12,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.jejakaman.mobile',
                ),
                if (located.isNotEmpty)
                  MarkerLayer(
                    markers: located.map((member) {
                      final point = member.lastLocation!;
                      return Marker(
                        point: LatLng(point.latitude, point.longitude),
                        width: 120,
                        height: 72,
                        child: GestureDetector(
                          onTap: () => widget.onMemberTap?.call(member),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surface.withValues(
                                    alpha: 0.95,
                                  ),
                                  borderRadius: AppRadius.pill,
                                  border: Border.all(
                                    color: _statusColor(member.status),
                                  ),
                                ),
                                child: Text(
                                  member.isLocal
                                      ? '${member.name} (Anda)'
                                      : member.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.location_on,
                                color: _statusColor(member.status),
                                size: 28,
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
            if (located.isEmpty)
              Container(
                color: AppColors.surface.withValues(alpha: 0.72),
                alignment: Alignment.center,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Belum ada lokasi anggota.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.92),
                  borderRadius: AppRadius.pill,
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: Text(
                  located.isEmpty
                      ? 'Menunggu lokasi GPS'
                      : '${located.length} marker aktif',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.onSurfaceVariant,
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
