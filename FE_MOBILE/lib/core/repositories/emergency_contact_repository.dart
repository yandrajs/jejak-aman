import '../network/api_client.dart';
import '../network/api_endpoints.dart';
import '../../data/local/local_safety_repository.dart';

/// Local-first emergency contacts with best-effort API sync when online.
class EmergencyContactRepository {
  EmergencyContactRepository(this._local, this._api);

  final LocalSafetyRepository _local;
  final ApiClient _api;

  Future<List<Map<String, dynamic>>> listLocal() => _local.listEmergencyContacts();

  Future<String> saveLocal({
    required String name,
    required String phone,
    String? relationship,
    bool isPrimary = false,
    String? clientUuid,
  }) {
    return _local.upsertEmergencyContact(
      name: name,
      phone: phone,
      relationship: relationship,
      isPrimary: isPrimary,
      clientUuid: clientUuid,
    );
  }

  Future<void> deleteLocal(String clientUuid) =>
      _local.deleteEmergencyContact(clientUuid);

  /// Pull server contacts into local SQLite when authenticated & online.
  Future<int> syncFromServer() async {
    final response = await _api.get(ApiEndpoints.emergencyContacts);
    final body = Map<String, dynamic>.from(response.data as Map);
    final data = body['data'];
    if (data is! List) return 0;

    var count = 0;
    for (final raw in data) {
      if (raw is! Map) continue;
      final item = Map<String, dynamic>.from(raw);
      final name = '${item['name'] ?? ''}'.trim();
      final phone = '${item['phone'] ?? ''}'.trim();
      if (name.isEmpty || phone.isEmpty) continue;
      await _local.upsertEmergencyContact(
        name: name,
        phone: phone,
        relationship: item['relationship'] as String?,
        isPrimary: item['is_primary'] == true || item['is_primary'] == 1,
        clientUuid: item['client_uuid']?.toString() ??
            'server-${item['id']}',
      );
      count++;
    }
    return count;
  }

  /// Push one local contact to Laravel (requires auth token).
  Future<void> pushToServer({
    required String name,
    required String phone,
    String? relationship,
    bool isPrimary = false,
  }) async {
    await _api.post(
      ApiEndpoints.emergencyContacts,
      data: {
        'name': name,
        'phone': phone,
        'relationship': ?relationship,
        'is_primary': isPrimary,
      },
    );
  }
}
