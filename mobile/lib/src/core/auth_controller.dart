import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'models.dart';

class AuthController extends ChangeNotifier {
  AuthController() {
    ApiClient.onUnauthorized = () => logout();
    restoreSession();
  }

  final ApiClient _api = ApiClient();
  UserSession? _session;
  bool _busy = false;
  bool _switching = false;

  UserSession? get session    => _session;
  bool get isBusy            => _busy;
  bool get isSwitching       => _switching;
  bool get isAuthenticated   => _session != null;

  // ── Session persistence ────────────────────────────────────────────────────

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString("session");
    if (raw == null) return;
    final json = jsonDecode(raw) as Map<String, dynamic>;

    // Backward-compatible: old sessions don't have linkedId / availableRoles
    final roleStr = json["role"] as String? ?? "client";
    final role = UserRole.values.firstWhere(
      (e) => e.name == roleStr,
      orElse: () => UserRole.client,
    );
    final linkedId = json["linkedId"] as String?;
    final rawRoles = json["availableRoles"] as List<dynamic>?;
    final availableRoles = rawRoles != null
        ? rawRoles
            .map((r) => UserRole.values.firstWhere(
                  (e) => e.name == r.toString(),
                  orElse: () => role,
                ))
            .toList()
        : [role];

    _session = UserSession(
      id:             json["id"] as String,
      token:          json["token"] as String,
      role:           role,
      firstName:      json["firstName"] as String? ?? "",
      lastName:       json["lastName"] as String? ?? "",
      linkedId:       linkedId,
      availableRoles: availableRoles,
    );
    notifyListeners();
  }

  Future<void> _save(UserSession value) async {
    _session = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      "session",
      jsonEncode({
        "id":             value.id,
        "token":          value.token,
        "role":           value.role.name,
        "firstName":      value.firstName,
        "lastName":       value.lastName,
        "linkedId":       value.linkedId,
        "availableRoles": value.availableRoles.map((r) => r.name).toList(),
      }),
    );
    notifyListeners();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove("session");
    _session = null;
    notifyListeners();
  }

  // ── Auth ───────────────────────────────────────────────────────────────────

  Future<void> login({
    required UserRole role,
    required String email,
    required String password,
  }) async {
    _busy = true;
    notifyListeners();
    try {
      final data = role == UserRole.client
          ? await _api.loginClient(email, password)
          : await _api.loginHandyman(email, password);

      final token = data["accessToken"]?.toString() ?? "";
      var session = UserSession(
        id:        data["_id"].toString(),
        token:     token,
        role:      role,
        firstName: data["firstName"]?.toString() ?? "",
        lastName:  data["lastName"]?.toString() ?? "",
        availableRoles: [role],
      );

      // Fetch role status to populate linkedId + availableRoles
      session = await _enrichWithRoleStatus(session);
      await _save(session);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> loginAdmin({
    required String username,
    required String password,
  }) async {
    _busy = true;
    notifyListeners();
    try {
      final data = await _api.loginAdmin(username, password);
      await _save(UserSession(
        id:             data["username"].toString(),
        token:          data["token"].toString(),
        role:           UserRole.admin,
        firstName:      data["username"].toString(),
        availableRoles: [UserRole.admin],
      ));
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> signupClient(Map<String, dynamic> payload)   => _api.signupClient(payload);
  Future<void> signupHandyman(Map<String, dynamic> payload) => _api.signupHandyman(payload);

  // ── Role switching ─────────────────────────────────────────────────────────

  /// Refreshes linkedId and availableRoles from the server without changing role.
  Future<void> fetchRoleStatus() async {
    if (_session == null) return;
    _session = await _enrichWithRoleStatus(_session!);
    await _save(_session!);
  }

  /// Switches the active role. Throws if no linked profile exists.
  /// Returns normally on success — callers can check session.role.
  Future<void> switchRole(UserRole targetRole) async {
    final current = _session;
    if (current == null) return;
    _switching = true;
    notifyListeners();
    try {
      final data = await _api.switchRole(current.token, targetRole.name);
      final profile = data["profile"] as Map<String, dynamic>? ?? {};
      final newSession = current.copyWith(
        id:             data["profile"] != null
                          ? profile["_id"]?.toString() ?? current.id
                          : current.id,
        token:          data["token"]?.toString() ?? current.token,
        role:           targetRole,
        firstName:      profile["firstName"]?.toString() ?? current.firstName,
        lastName:       profile["lastName"]?.toString() ?? current.lastName,
        linkedId:       data["linkedId"]?.toString() ?? current.id,
        availableRoles: current.availableRoles.contains(targetRole)
                          ? current.availableRoles
                          : [...current.availableRoles, targetRole],
      );
      await _save(newSession);
    } finally {
      _switching = false;
      notifyListeners();
    }
  }

  /// Creates a handyman profile linked to the current client account,
  /// then immediately switches into handyman mode.
  Future<void> registerAsHandyman({
    required String area,
    required String profession,
  }) async {
    final current = _session;
    if (current == null || current.role != UserRole.client) return;
    _switching = true;
    notifyListeners();
    try {
      final data = await _api.linkHandyman(current.token, area, profession);
      final handyman = data["handyman"] as Map<String, dynamic>? ?? {};
      final newSession = UserSession(
        id:             handyman["_id"]?.toString() ?? current.id,
        token:          data["token"]?.toString() ?? current.token,
        role:           UserRole.handyman,
        firstName:      handyman["firstName"]?.toString() ?? current.firstName,
        lastName:       handyman["lastName"]?.toString() ?? current.lastName,
        linkedId:       data["linkedId"]?.toString() ?? current.id,
        availableRoles: [UserRole.client, UserRole.handyman],
      );
      await _save(newSession);
    } finally {
      _switching = false;
      notifyListeners();
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Future<UserSession> _enrichWithRoleStatus(UserSession session) async {
    if (session.role == UserRole.admin) return session;
    try {
      final status = await _api.fetchRoleStatus(session.token);
      final rawRoles = status["availableRoles"] as List<dynamic>? ?? [];
      final roles = rawRoles
          .map((r) => UserRole.values.firstWhere(
                (e) => e.name == r.toString(),
                orElse: () => session.role,
              ))
          .toList();
      return session.copyWith(
        linkedId:       status["linkedId"]?.toString(),
        availableRoles: roles.isEmpty ? [session.role] : roles,
      );
    } catch (_) {
      // Role status is best-effort — don't break login if it fails
      return session;
    }
  }
}

