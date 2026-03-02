import 'dart:convert';
import 'dart:io';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

import 'models.dart';

class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  String get _apiBase => dotenv.env["API_BASE_URL"] ?? "http://10.0.2.2:3000/api";

  Uri _uri(String path) => Uri.parse("$_apiBase$path");

  Map<String, String> _headers({String? token}) {
    final map = <String, String>{"Content-Type": "application/json"};
    if (token != null && token.isNotEmpty) {
      map["Authorization"] = "Bearer $token";
    }
    return map;
  }

  Future<http.Response> _withTimeout(Future<http.Response> request) {
    return request.timeout(const Duration(seconds: 35));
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

  Future<Map<String, dynamic>> loginClient(String email, String password) async {
    final res = await _withTimeout(_client.post(
      _uri("/auth/signin/clients"),
      headers: _headers(),
      body: jsonEncode({"email": email, "password": password}),
    ));
    if (res.statusCode >= 400) {
      throw Exception(_extractError(res, fallback: "Client login failed"));
    }
    return _decode(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> loginHandyman(String email, String password) async {
    final res = await _withTimeout(_client.post(
      _uri("/auth/signin/handymen"),
      headers: _headers(),
      body: jsonEncode({"email": email, "password": password}),
    ));
    if (res.statusCode >= 400) {
      throw Exception(_extractError(res, fallback: "Handyman login failed"));
    }
    return _decode(res) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> loginAdmin(String username, String password) async {
    final res = await _withTimeout(_client.post(
      _uri("/admin/login"),
      headers: _headers(),
      body: jsonEncode({"username": username, "password": password}),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Admin login failed"));
    return _decode(res) as Map<String, dynamic>;
  }

  Future<void> signupClient(Map<String, dynamic> payload) async {
    final res = await _withTimeout(_client.post(
      _uri("/clients"),
      headers: _headers(),
      body: jsonEncode(payload),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Client signup failed"));
  }

  Future<void> signupHandyman(Map<String, dynamic> payload) async {
    final res = await _withTimeout(_client.post(
      _uri("/handymen"),
      headers: _headers(),
      body: jsonEncode(payload),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Handyman signup failed"));
  }

  Future<Map<String, dynamic>> userDetails(UserSession session) async {
    final path = session.role == UserRole.client ? "/clients/${session.id}" : "/handymen/${session.id}";
    final res = await _withTimeout(_client.get(_uri(path), headers: _headers(token: session.token)));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Profile load failed"));
    return _decode(res) as Map<String, dynamic>;
  }

  Future<void> updateProfile(UserSession session, Map<String, dynamic> payload) async {
    final path = session.role == UserRole.client ? "/clients/${session.id}" : "/handymen/${session.id}";
    final res = await _withTimeout(_client.put(
      _uri(path),
      headers: _headers(token: session.token),
      body: jsonEncode(payload),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Profile update failed"));
  }

  Future<void> deleteOwnProfile(UserSession session) async {
    final path = session.role == UserRole.client ? "/clients/${session.id}" : "/handymen/${session.id}";
    final res = await _withTimeout(_client.delete(_uri(path), headers: _headers(token: session.token)));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Profile delete failed"));
  }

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
  }) async {
    final aiRes = await _withTimeout(_client.post(
      _uri("/ai/dispatch-text"),
      headers: _headers(token: token),
      body: jsonEncode({"text": text}),
    ));
    if (aiRes.statusCode >= 400) throw Exception(_extractError(aiRes, fallback: "AI text processing failed"));
    final data = _decode(aiRes);
    return data is Map<String, dynamic> ? data : <String, dynamic>{};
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
  }) async {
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
  }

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

  Future<void> markComplete(String token, String jobId) async {
    final body = <String, dynamic>{"status": "completed"};
    final res = await _withTimeout(_client.patch(
      _uri("/requests/$jobId"),
      headers: _headers(token: token),
      body: jsonEncode(body),
    ));
    if (res.statusCode >= 400) throw Exception(_extractError(res, fallback: "Mark complete failed"));
  }

  Future<void> markReviewed(String token, String jobId, {required bool byClient}) async {
    final body = <String, dynamic>{
      byClient ? "reviewedByClient" : "reviewedByHandyman": true,
    };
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
}

