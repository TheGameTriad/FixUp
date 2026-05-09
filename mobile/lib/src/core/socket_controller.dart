import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

class SocketController {
  io.Socket? _socket;

  void connect({
    required String token,
    required String userId,
    required void Function(String event) onSignal,
  }) {
    final base = dotenv.env["SOCKET_BASE_URL"] ?? "http://10.0.2.2:3000";
    _socket?.disconnect();
    _socket = io.io(
      base,
      io.OptionBuilder()
          .setTransports(["websocket"])
          .setExtraHeaders({"Authorization": "Bearer $token"})
          .enableAutoConnect()
          .build(),
    );

    _socket?.onConnect((_) {
      _socket?.emit("join-user-room", userId);
    });

    const events = [
      "request-created",
      "request-deleted",
      "new-offer",
      "offer-deleted",
      "offer-accepted",
      "job-assigned",
      "job-completed",
      "job-expired",
      "review-added",
      "new-request",
      "handyman-review-updated",
    ];
    for (final e in events) {
      _socket?.on(e, (_) => onSignal(e));
    }
  }

  void dispose() {
    _socket?.dispose();
    _socket = null;
  }
}

