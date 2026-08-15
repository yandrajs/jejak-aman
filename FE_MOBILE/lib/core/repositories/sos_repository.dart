import '../models/sos_alert_model.dart';

abstract class SosRepository {
  Future<SosAlertModel> triggerSos(Map<String, dynamic> data);
  Future<void> cancelSos(String id);
  Future<List<SosAlertModel>> getActiveAlerts();
}
