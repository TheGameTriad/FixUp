import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'models.dart';

class AuthController extends ChangeNotifier {
  AuthController() {
    restoreSession();
  }

  final ApiClient _api = ApiClient();
  UserSession? _session;
  bool _busy = false;

  UserSession? get session => _session;
  bool get isBusy => _busy;
  bool get isAuthenticated => _session != null;

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString("session");
    if (raw == null) return;
    final json = jsonDecode(raw) as Map<String, dynamic>;
    _session = UserSession(
      id: json["id"] as String,
      token: json["token"] as String,
      role: UserRole.values.firstWhere((e) => e.name == json["role"]),
      firstName: json["firstName"] as String,
      lastName: json["lastName"] as String? ?? "",
    );
    notifyListeners();
  }

  Future<void> _save(UserSession value) async {
    _session = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      "session",
      jsonEncode({
        "id": value.id,
        "token": value.token,
        "role": value.role.name,
        "firstName": value.firstName,
        "lastName": value.lastName,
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
      await _save(
        UserSession(
          id: data["_id"].toString(),
          token: data["accessToken"]?.toString() ?? "",
          role: role,
          firstName: data["firstName"]?.toString() ?? "",
          lastName: data["lastName"]?.toString() ?? "",
        ),
      );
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
      await _save(
        UserSession(
          id: data["username"].toString(),
          token: data["token"].toString(),
          role: UserRole.admin,
          firstName: data["username"].toString(),
        ),
      );
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> signupClient(Map<String, dynamic> payload) => _api.signupClient(payload);

  Future<void> signupHandyman(Map<String, dynamic> payload) => _api.signupHandyman(payload);
}

