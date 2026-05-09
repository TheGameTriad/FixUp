import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

class AuthExpiredException implements Exception {
  const AuthExpiredException();
  @override
  String toString() => 'Session expired. Please log in again.';
}

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  // Set by AuthController to trigger logout on any 401 mid-session.
  static void Function()? onUnauthorized;

  String get _apiBase => dotenv.env["API_BASE_URL"] ?? "http://10.0.2.2:3000/api";
  String get _aiBase  => dotenv.env["AI_BASE_URL"]  ?? "http://10.0.2.2:8000";

  Uri _uri(String path)   => Uri.parse("$_apiBase$path");
  Uri _aiUri(String path) => Uri.parse("$_aiBase$path");

  Map<String, String> _headers({String? token}) {
    final map = <String, String>{"Content-Type": "application/json"};
    if (token != null && token.isNotEmpty) map["Authorization"] = "Bearer $token";
    return map;
  }

  Future<http.Response> _withTimeout(
    Future<http.Response> request, {
    bool checkAuth = true,
  }) async {
    final res = await request.timeout(const Duration(seconds: 35));
    if (checkAuth && res.statusCode == 401) {
      onUnauthorized?.call();
      throw const AuthExpiredException();
    }
    return res;
  }

  // Retry on network failures only (SocketException, TimeoutException).
  // HTTP 4xx/5xx are not retried — those are server-level rejections.
  Future<T> _withRetry<T>(Future<T> Function() fn, {int maxAttempts = 3}) async {
    Exception? last;
    for (int i = 0; i < maxAttempts; i++) {
      try {
        return await fn();
      } on SocketException catch (e) {
        last = e;
      } on TimeoutException catch (e) {
        last = e;
      }
      if (i < maxAttempts - 1) {
        await Future.delayed(Duration(seconds: 1 << i)); // 1 s, 2 s
      }
    }
    throw last!;
  }

  String _extractError(http.Response res, {String fallback = "Request failed"}) {
    try {
      final data = _decode(res);
      if (data is Map<String, dynamic>) {
        final value = data["error"] ?? data["message"] ?? data["detail"];
        if (value != null) return value.toString();
      }
      if (data is String && data.isNotEmpty) return data;
    } catch (_) {}
    return "$fallback (${res.statusCode})";
  }

  dynamic _decode(http.Response res) {
    if (res.body.isEmpty) return {};
    return jsonDecode(res.body);
  }

  // ── Auth ───────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> loginClient(String email, String password) async {
    final res = await _withTimeout(
      _client.post(_uri("/auth/signin/clients"),
          headers: _headers(), body: jsonEncode({"email": email, "password": password})),
      checkAuth: false,
    );
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Client login failed"));
    return _decode(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> loginHandyman(String email, String password) async {
    final res = await _withTimeout(
      _client.post(_uri("/auth/signin/handymen"),
          headers: _headers(), body: jsonEncode({"email": email, "password": password})),
      checkAuth: false,
    );
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Handyman login failed"));
    return _decode(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> loginAdmin(String username, String password) async {
    final res = await _withTimeout(
      _client.post(_uri("/admin/login"),
          headers: _headers(), body: jsonEncode({"username": username, "password": password})),
      checkAuth: false,
    );
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Admin login failed"));
    return _decode(res) as Map<String, dynamic>;
  }

  Future<void> signupClient(Map<String, dynamic> payload) async {
    final res = await _withTimeout(
      _client.post(_uri("/clients"), headers: _headers(), body: jsonEncode(payload)),
      checkAuth: false,
    );
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Client signup failed"));
  }

  Future<void> signupHandyman(Map<String, dynamic> payload) async {
    final res = await _withTimeout(
      _client.post(_uri("/handymen"), headers: _headers(), body: jsonEncode(payload)),
      checkAuth: false,
    );
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Handyman signup failed"));
  }

  // ── Role switching ────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> fetchRoleStatus(String token) async {
    final res = await _withTimeout(
      _client.get(_uri("/auth/role-status"), headers: _headers(token: token)),
    );
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Role status check failed"));
    return _decode(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> linkHandyman(
      String token, String area, String profession) async {
    final res = await _withTimeout(
      _client.post(
        _uri("/auth/link-handyman"),
        headers: _headers(token: token),
        body: jsonEncode({"area": area, "profession": profession}),
      ),
    );
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Handyman registration failed"));
    return _decode(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> switchRole(String token, String targetRole) async {
    final res = await _withTimeout(
      _client.post(
        _uri("/auth/switch-role"),
        headers: _headers(token: token),
        body: jsonEncode({"targetRole": targetRole}),
      ),
    );
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Role switch failed"));
    return _decode(res) as Map<String, dynamic>;
  }

  // ── User ───────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> userDetails(UserSession session) async {
    final path = session.role == UserRole.client ? "/clients/${session.id}" : "/handymen/${session.id}";
    final res = await _withTimeout(_client.get(_uri(path), headers: _headers(token: session.token)));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Profile load failed"));
    return _decode(res) as Map<String, dynamic>;
  }

  Future<void> updateProfile(UserSession session, Map<String, dynamic> payload) async {
    final path = session.role == UserRole.client ? "/clients/${session.id}" : "/handymen/${session.id}";
    final res = await _withTimeout(_client.put(_uri(path),
        headers: _headers(token: session.token), body: jsonEncode(payload)));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Profile update failed"));
  }

  Future<void> deleteOwnProfile(UserSession session) async {
    final path = session.role == UserRole.client ? "/clients/${session.id}" : "/handymen/${session.id}";
    final res = await _withTimeout(_client.delete(_uri(path), headers: _headers(token: session.token)));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Profile delete failed"));
  }

  // ── Requests ───────────────────────────────────────────────────────────────

  Future<List<JobRequest>> clientRequests(String userId, String token) async {
    final res = await _withTimeout(_client.get(
      _uri("/requests/user-requests/$userId"),
      headers: _headers(token: token),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Request fetch failed"));
    final data = _decode(res);
    if (data is! Map<String, dynamic>) return [];
    final raw = data["data"];
    if (raw is! List) return [];
    return raw
        .map((entry) => entry is Map<String, dynamic> ? entry["request"] : null)
        .whereType<Map<String, dynamic>>()
        .map(JobRequest.fromJson)
        .toList();
  }

  Future<List<JobRequest>> handymanFeed(String handymanId, String token) async {
    final res = await _withTimeout(_client.get(
      _uri("/requests/feed?handymanId=$handymanId"),
      headers: _headers(token: token),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Available jobs fetch failed"));
    final data = _decode(res) as Map<String, dynamic>;
    final raw = data["requests"];
    if (raw is! List) return [];
    return raw.whereType<Map<String, dynamic>>().map(JobRequest.fromJson).toList();
  }

  Future<List<JobRequest>> handymanAssigned(String handymanId, String token) async {
    final res = await _withTimeout(_client.get(
      _uri("/handymen/$handymanId/requests"),
      headers: _headers(token: token),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Assigned jobs fetch failed"));
    final data = _decode(res);
    if (data is! List) return [];
    return data.whereType<Map<String, dynamic>>().map(JobRequest.fromJson).toList();
  }

  // ── RAG Chatbot ───────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> chatMessage({
    required String token,
    required String query,
  }) {
    return _withRetry(() async {
      final res = await _withTimeout(
        _client.post(
          _uri("/ai/chat"),
          headers: _headers(token: token),
          body: jsonEncode({"query": query}),
        ),
      );
      if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Chat request failed"));
      final data = _decode(res);
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    });
  }

  // ── AI Dispatch (with retry) ───────────────────────────────────────────────

  Future<void> createRequestFromText({
    required String token,
    required String clientId,
    required String text,
    required String area,
  }) async {
    final aiData = await analyzeText(token: token, text: text);
    await createRequestFromAiData(
      token: token,
      clientId: clientId,
      area: area,
      category: aiData["category"]?.toString() ?? "Other",
      urduSummary: aiData["urduSummary"]?.toString() ?? "",
      audioBase64: aiData["audioBase64"]?.toString() ?? "",
      rawInput: aiData["transcript"]?.toString() ?? text,
    );
  }

  Future<Map<String, dynamic>> analyzeText({
    required String token,
    required String text,
  }) {
    return _withRetry(() async {
      final aiRes = await _withTimeout(_client.post(
        _uri("/ai/dispatch-text"),
        headers: _headers(token: token),
        body: jsonEncode({"text": text}),
      ));
      if (aiRes.statusCode >= 400) throw Exception(_extractError(aiRes, fallback: "AI text processing failed"));
      final data = _decode(aiRes);
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    });
  }

  Future<void> createRequestFromAiData({
    required String token,
    required String clientId,
    required String area,
    required String category,
    required String urduSummary,
    required String audioBase64,
    required String rawInput,
  }) async {
    final reqRes = await _withTimeout(_client.post(
      _uri("/requests/fromAI"),
      headers: _headers(token: token),
      body: jsonEncode({
        "client": clientId,
        "category": category,
        "urduSummary": urduSummary,
        "audioBase64": audioBase64,
        "rawInput": rawInput,
        "area": area,
      }),
    ));
    if (reqRes.statusCode >= 400) throw Exception(_extractError(reqRes, fallback: "Creating request failed"));
  }

  Future<void> createRequestFromAudio({
    required String token,
    required String clientId,
    required File audioFile,
    required String area,
  }) {
    return _withRetry(() async {
      final req = http.MultipartRequest("POST", _uri("/ai/dispatch-audio"));
      req.headers.addAll({"Authorization": "Bearer $token"});
      req.files.add(await http.MultipartFile.fromPath("file", audioFile.path));
      final aiResponse = await _client.send(req);
      final aiBody = await aiResponse.stream.bytesToString();
      if (aiResponse.statusCode >= 400) throw Exception("AI audio processing failed");
      final aiData = jsonDecode(aiBody) as Map<String, dynamic>;

      final saveRes = await _withTimeout(_client.post(
        _uri("/requests/fromAI"),
        headers: _headers(token: token),
        body: jsonEncode({
          "client": clientId,
          "category": aiData["category"],
          "urduSummary": aiData["urduSummary"],
          "audioBase64": aiData["audioBase64"],
          "rawInput": aiData["transcript"],
          "area": area,
        }),
      ));
      if (saveRes.statusCode >= 400) throw Exception(_extractError(saveRes, fallback: "Creating request failed"));
    });
  }

  // ── Offers ─────────────────────────────────────────────────────────────────

  Future<List<Offer>> offersForJob(String jobId, String token) async {
    final base = dotenv.env["SOCKET_BASE_URL"] ?? "http://10.0.2.2:3000";
    final res = await _withTimeout(_client.get(
      Uri.parse("$base/offers/job/$jobId"),
      headers: _headers(token: token),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Offer fetch failed"));
    final data = _decode(res) as Map<String, dynamic>;
    final raw = data["offers"];
    if (raw is! List) return [];
    return raw.whereType<Map<String, dynamic>>().map(Offer.fromJson).toList();
  }

  Future<void> submitOffer({
    required String token,
    required String requestId,
    required String handymanId,
    required String price,
    required String estimatedTime,
    required String message,
  }) async {
    final base = dotenv.env["SOCKET_BASE_URL"] ?? "http://10.0.2.2:3000";
    final res = await _withTimeout(_client.post(
      Uri.parse("$base/offers"),
      headers: _headers(token: token),
      body: jsonEncode({
        "requestId": requestId,
        "jobId": requestId,
        "handymanId": handymanId,
        "price": num.tryParse(price) ?? 0,
        "estimatedTime": estimatedTime,
        "message": message,
      }),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Offer submit failed"));
  }

  Future<List<Offer>> handymanOffers(String handymanId, String token) async {
    final base = dotenv.env["SOCKET_BASE_URL"] ?? "http://10.0.2.2:3000";
    final res = await _withTimeout(_client.get(
      Uri.parse("$base/offers/handyman/$handymanId"),
      headers: _headers(token: token),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "My offers fetch failed"));
    final data = _decode(res) as Map<String, dynamic>;
    final raw = data["offers"];
    if (raw is! List) return [];
    return raw.whereType<Map<String, dynamic>>().map(Offer.fromJson).toList();
  }

  Future<void> deleteOffer(String token, String offerId) async {
    final base = dotenv.env["SOCKET_BASE_URL"] ?? "http://10.0.2.2:3000";
    final res = await _withTimeout(_client.delete(
      Uri.parse("$base/offers/$offerId"),
      headers: _headers(token: token),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Delete offer failed"));
  }

  Future<void> acceptOffer(String token, String offerId, String jobId) async {
    final base = dotenv.env["SOCKET_BASE_URL"] ?? "http://10.0.2.2:3000";
    final res = await _withTimeout(_client.post(
      Uri.parse("$base/offers/accept"),
      headers: _headers(token: token),
      body: jsonEncode({"offerId": offerId, "jobId": jobId}),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Accept offer failed"));
  }

  // ── Jobs ───────────────────────────────────────────────────────────────────

  Future<void> deleteRequest(String token, String requestId) async {
    final res = await _withTimeout(_client.delete(
      _uri("/requests/$requestId"),
      headers: _headers(token: token),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Delete request failed"));
  }

  Future<void> markComplete(String token, String jobId) async {
    final res = await _withTimeout(_client.patch(
      _uri("/requests/$jobId"),
      headers: _headers(token: token),
      body: jsonEncode(<String, dynamic>{"status": "completed"}),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Mark complete failed"));
  }

  Future<void> markReviewed(String token, String jobId, {required bool byClient}) async {
    final body = <String, dynamic>{byClient ? "reviewedByClient" : "reviewedByHandyman": true};
    final res = await _withTimeout(_client.patch(
      _uri("/requests/$jobId"),
      headers: _headers(token: token),
      body: jsonEncode(body),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Mark review failed"));
  }

  Future<void> submitReview({
    required String token,
    required bool toHandyman,
    required String targetId,
    required String senderId,
    required num rating,
    required String comment,
  }) async {
    final path = toHandyman ? "/handymen/$targetId/reviews" : "/clients/$targetId/reviews";
    final res = await _client.post(
      _uri(path),
      headers: _headers(token: token),
      body: jsonEncode({"rating": rating, "comment": comment, "sender": senderId}),
    );
    if (res.statusCode >= 400) throw Exception("Submit review failed");
  }

  Future<List<Review>> reviews({
    required String token,
    required bool handyman,
    required String userId,
  }) async {
    final path = handyman ? "/handymen/$userId/reviews" : "/clients/$userId/reviews";
    final res = await _client.get(_uri(path), headers: _headers(token: token));
    if (res.statusCode >= 400) throw Exception("Reviews fetch failed");
    final data = _decode(res);
    if (data is! List) return [];
    return data.whereType<Map<String, dynamic>>().map(Review.fromJson).toList();
  }

  // ── Mapbox Geocoding ───────────────────────────────────────────────────────

  Future<String?> reverseGeocode(double lat, double lng) async {
    final token = dotenv.env["MAPBOX_ACCESS_TOKEN"] ?? "";
    if (token.isEmpty) return null;
    try {
      final res = await _client.get(
        Uri.parse(
          "https://api.mapbox.com/geocoding/v5/mapbox.places/$lng,$lat.json"
          "?access_token=$token&types=address,place&limit=1&language=en",
        ),
      ).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      final data = _decode(res) as Map<String, dynamic>;
      final features = data["features"] as List?;
      if (features == null || features.isEmpty) return null;
      return (features.first as Map<String, dynamic>)["place_name"]?.toString();
    } catch (_) {
      return null;
    }
  }

  // ── Admin — Node backend ───────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> adminClients(String token) async {
    final res = await _client.get(_uri("/admin/clients"), headers: _headers(token: token));
    if (res.statusCode >= 400) throw Exception("Admin clients fetch failed");
    final data = _decode(res) as Map<String, dynamic>;
    return (data["clients"] as List? ?? []).whereType<Map<String, dynamic>>().toList();
  }

  Future<List<Map<String, dynamic>>> adminHandymen(String token) async {
    final res = await _client.get(_uri("/admin/handymen"), headers: _headers(token: token));
    if (res.statusCode >= 400) throw Exception("Admin handymen fetch failed");
    final data = _decode(res) as Map<String, dynamic>;
    return (data["handymen"] as List? ?? []).whereType<Map<String, dynamic>>().toList();
  }

  Future<Map<String, dynamic>> adminClientDetails(String token, String userId) async {
    final res = await _client.get(_uri("/admin/clients/$userId"), headers: _headers(token: token));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Admin client details fetch failed"));
    final data = _decode(res);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> adminHandymanDetails(String token, String userId) async {
    final res = await _client.get(_uri("/admin/handymen/$userId"), headers: _headers(token: token));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Admin handyman details fetch failed"));
    final data = _decode(res);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<void> adminDelete(String token, {required bool handyman, required String userId}) async {
    final path = handyman ? "/admin/handymen/$userId" : "/admin/clients/$userId";
    final res = await _client.delete(_uri(path), headers: _headers(token: token));
    if (res.statusCode >= 400) throw Exception("Admin delete failed");
  }

  Future<void> adminDeleteReview(String token, String reviewId) async {
    final res = await _client.delete(_uri("/admin/reviews/$reviewId"), headers: _headers(token: token));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Admin review delete failed"));
  }

  // ── Admin — AI service analytics (direct to FastAPI) ──────────────────────

  Future<Map<String, dynamic>> adminAiStats(String token) async {
    final res = await _withTimeout(
      _client.get(_uri("/ai/stats"), headers: _headers(token: token)),
    );
    if (res.statusCode >= 400) throw Exception("AI analytics fetch failed (${res.statusCode})");
    final data = _decode(res);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }

  Future<Map<String, dynamic>> adminAiCalibration(String token) async {
    final res = await _withTimeout(
      _client.get(_uri("/ai/calibration"), headers: _headers(token: token)),
    );
    if (res.statusCode >= 400) throw Exception("Calibration fetch failed (${res.statusCode})");
    final data = _decode(res);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
  }
}
