import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hirewire/utils/constants.dart';
import 'package:web_socket_channel/status.dart' as status;
import 'package:web_socket_channel/web_socket_channel.dart';

class SocketService {
  static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;
  SocketService._internal();

  WebSocketChannel? channel;

  // Callback function that screens can hook into to listen for incoming messages.
  Function(Map<String, dynamic>)? onMessageReceived;

  // Accept userId so the Go backend knows who this socket pipe belongs to.
  void connect(String userId) {
    // If already connected, don't spin up duplicate sockets.
    if (channel != null) return;

    final wsUrlWithAuth = "${API.wsUrl}?user_id=$userId";
    channel = WebSocketChannel.connect(Uri.parse(wsUrlWithAuth));

    channel!.stream.listen(
      (message) {
        try {
          final Map<String, dynamic> data = jsonDecode(message);
          if (onMessageReceived != null) {
            onMessageReceived!(data);
          }
        } catch (e) {
          debugPrint("Error parsing global socket data: $e");
        }
      },
      onError: (err) => debugPrint("Global Socket Error: $err"),
      onDone: () {
        debugPrint("Global Socket Connection Closed");
        channel = null;
      },
    );
  }

  void sendMessage(String message) {
    channel?.sink.add(message);
  }

  void close() {
    channel?.sink.close(status.goingAway);
    channel = null;
  }
}

class CurrentScreenTracker {
  static String? activeRoomId;
}
