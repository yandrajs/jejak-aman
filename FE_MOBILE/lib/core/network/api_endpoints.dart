abstract final class ApiEndpoints {
  static const login = 'auth/login';
  static const register = 'auth/register';
  static const logout = 'auth/logout';
  static const profile = 'auth/me';
  static const mountains = 'mountains';
  static String mountainDetail(String id) => 'mountains/$id';
  static String mountainTrails(String id) => 'mountains/$id/trails';
  static const sessions = 'hiking-sessions';
  static String sessionDetail(String id) => 'hiking-sessions/$id';
  static String sessionSos(String id) => 'hiking-sessions/$id/sos';
  static const groups = 'groups';
  static String groupDetail(String id) => 'groups/$id';
  static String startGroupSession(String id) => 'groups/$id/session/start';
  static String finishGroupSession(String id) => 'groups/$id/session/finish';
  static String groupLocation(String id) => 'groups/$id/locations';
  static String groupSos(String id) => 'groups/$id/sos';
  static const joinGroup = 'groups/join';
  static String leaveGroup(String id) => 'groups/$id/leave';
  static const emergencyContacts = 'emergency-contacts';
  static const sync = 'sync';

  // Compatibility aliases for screens still being migrated to session APIs.
  static const trips = sessions;
  static String tripDetail(String id) => sessionDetail(id);
  static const activeTrip = 'hiking-sessions?status=active';
  static String safetyCheck(String id) => 'hiking-sessions/$id/safety-check';
  static String groupMembers(String id) => 'groups/$id/members';
  static String groupAlerts(String id) => 'groups/$id/alerts';
  static String sosDetail(String id) => 'sos/$id';
  static const sos = 'sos';
  static const history = sessions;
  static String historyDetail(String id) => sessionDetail(id);
}
