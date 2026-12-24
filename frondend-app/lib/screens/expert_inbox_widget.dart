import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hirewire/screens/chat_screen.dart';
import 'package:hirewire/utils/app_colors.dart';
import 'package:hirewire/utils/constants.dart';
import 'package:http/http.dart' as http;

class ExpertInboxWidget extends StatefulWidget {
  const ExpertInboxWidget({super.key});

  @override
  State<ExpertInboxWidget> createState() => _ExpertInboxWidgetState();
}

class _ExpertInboxWidgetState extends State<ExpertInboxWidget> {
  final _storage = const FlutterSecureStorage();
  List<dynamic> _activeRooms = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchActiveRooms();
  }

  Future<void> _fetchActiveRooms() async {
    final myId = await _storage.read(key: 'user_id');
    if (myId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final response = await http.get(
        Uri.parse("${API.baseUrl}/expert-rooms/$myId"),
      );

      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() {
          _activeRooms = jsonDecode(response.body);
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Error fetching expert inbox: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.mainRed),
      );
    }

    if (_activeRooms.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.chat_bubble_outline,
                size: 64,
                color: AppColors.surfaceCard,
              ),
              const SizedBox(height: 16),
              Text(
                "No active consultations yet",
                style: TextStyle(
                  color: Colors.grey[600],
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                "When students text you, rooms will show up here.",
                style: TextStyle(color: AppColors.textMuted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _activeRooms.length,
      itemBuilder: (context, index) {
        final room = _activeRooms[index];
        final studentName = (room['student_name'] ?? "Student").toString();
        final roomId = room['room_id'];
        final avatarLetter = studentName.isNotEmpty
            ? studentName[0].toUpperCase()
            : 'S';

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10, width: 0.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: CircleAvatar(
              backgroundColor: AppColors.mainRed.withValues(alpha: 0.1),
              foregroundColor: AppColors.mainRed,
              child: Text(
                avatarLetter,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            title: Text(
              studentName,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: AppColors.textMuted,
              ),
            ),
            subtitle: const Text(
              "Tap to join consultation room",
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            ),
            trailing: const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: AppColors.textMuted,
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      ChatScreen(roomId: roomId, expertName: studentName),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
