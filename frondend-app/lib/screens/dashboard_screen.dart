import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hirewire/screens/chat_screen.dart';
import 'package:hirewire/screens/expert_inbox_widget.dart';
import 'package:hirewire/services/socket_services.dart';
import 'package:hirewire/utils/app_colors.dart';
import 'package:hirewire/utils/constants.dart';
import 'package:http/http.dart' as http;
import 'package:overlay_support/overlay_support.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final storage = const FlutterSecureStorage();
  String _name = "Loading...";
  String _role = "";
  bool _isLoading = true;

  PlatformFile? _selectedFile;
  bool _isUploading = false;
  String? _uploadedFileUrl;

  List<dynamic> _experts = [];
  bool _isLoadingExperts = true;

  final SocketService _socketService = SocketService();

  @override
  void initState() {
    super.initState();
    _fetchUserData();
    _fetchExperts();
    _initFirebaseMessaging();
  }

  @override
  void dispose() {
    _socketService.close();
    super.dispose();
  }

  Future<void> _initFirebaseMessaging() async {
    final FirebaseMessaging messaging = FirebaseMessaging.instance;

    await messaging.requestPermission(alert: true, badge: true, sound: true);

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('Foreground cloud push notification caught!');

      if (message.notification != null) {
        final String? incomingRoomId = message.data["room_id"]?.toString();

        // Mute the popup if the user is already inside this chat room.
        if (CurrentScreenTracker.activeRoomId == incomingRoomId &&
            incomingRoomId != null) {
          debugPrint(
            "User is already in chat room $incomingRoomId. Banner suppressed.",
          );
          return;
        }

        _showNotificationBanner(
          message.notification!.title ?? "New Notification",
          message.notification!.body ?? "",
        );
      }
    });
  }

  void _showNotificationBanner(String senderName, String messageContent) {
    showOverlayNotification((context) {
      final avatarLetter = senderName.isNotEmpty
          ? senderName[0].toUpperCase()
          : "M";
      return Card(
        color: AppColors.surfaceCard,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: SafeArea(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppColors.mainRed,
              foregroundColor: Colors.white,
              child: Text(avatarLetter),
            ),
            title: Text(
              senderName,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            subtitle: Text(
              messageContent,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textMuted),
            ),
            trailing: IconButton(
              icon: const Icon(Icons.close, color: Colors.white70),
              onPressed: () {
                OverlaySupportEntry.of(context)?.dismiss();
              },
            ),
          ),
        ),
      );
    }, duration: const Duration(milliseconds: 4000));
  }

  void _showSnackBar(String message, {Color? backgroundColor}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: backgroundColor),
    );
  }

  Future<void> _uploadResume() async {
    if (_selectedFile == null) return;

    setState(() => _isUploading = true);

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${API.baseUrl}/upload'),
      );

      if (kIsWeb) {
        if (_selectedFile!.bytes != null) {
          request.files.add(
            http.MultipartFile.fromBytes(
              'file',
              _selectedFile!.bytes!,
              filename: _selectedFile!.name,
            ),
          );
        } else {
          throw Exception("No bytes found in selected file for web upload.");
        }
      } else {
        if (_selectedFile!.path != null) {
          request.files.add(
            await http.MultipartFile.fromPath(
              'file',
              _selectedFile!.path!,
              filename: _selectedFile!.name,
            ),
          );
        }
      }

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        if (mounted) {
          setState(() => _uploadedFileUrl = responseData['file_url']);
        }
        _showSnackBar(
          "Upload to Cloud Successful",
          backgroundColor: Colors.green,
        );
      } else {
        _showSnackBar(
          "Server rejected file structure.",
          backgroundColor: AppColors.mainRed,
        );
      }
    } catch (e) {
      debugPrint("Network Error while uploading: $e");
      _showSnackBar(
        "Upload failed: ${e.toString()}",
        backgroundColor: AppColors.mainRed,
      );
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _fetchUserData() async {
    try {
      final userId = await storage.read(key: 'user_id');

      if (userId == null || userId == "null") {
        debugPrint("Error: No User ID found in storage!");
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      SocketService().connect(userId);
      SocketService().onMessageReceived = (data) {
        final String? incomingRoomId = data["room_id"]?.toString();

        if (CurrentScreenTracker.activeRoomId == incomingRoomId &&
            incomingRoomId != null) {
          debugPrint(
            "Chat room matching active tracker state. Suppressing banner.",
          );
          return;
        }

        _showNotificationBanner(
          data["sender_name"] ?? "New Message",
          data["content"] ?? "",
        );
      };

      final response = await http.get(
        Uri.parse("${API.baseUrl}/profile/$userId"),
      );

      if (!mounted) return;
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _name = data['user_name'] ?? "No Name";
          _role = data['role'] ?? "user";
          _isLoading = false;
        });
      } else {
        debugPrint("Server Error: ${response.statusCode}");
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint("Fetch Error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickResume() async {
    try {
      final FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final pickedFile = result.files.first;
      if (!mounted) return;

      setState(() => _selectedFile = pickedFile);
      _showSnackBar("Target selected: ${pickedFile.name}");
    } catch (e) {
      debugPrint("Error picking file: $e");
    }
  }

  Future<void> _submitToDatabase(String expertId) async {
    if (_uploadedFileUrl == null) {
      _showSnackBar("Warning: Please upload your resume to the vault first");
      return;
    }

    try {
      final userId = await storage.read(key: 'user_id');

      final response = await http.post(
        Uri.parse("${API.baseUrl}/submit-cv"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "student_id": userId,
          "expert_id": expertId,
          "file_url": _uploadedFileUrl,
        }),
      );

      if (response.statusCode == 200) {
        _showSnackBar("Submission is sent!", backgroundColor: Colors.green);
      } else {
        debugPrint("DB Submission Failed: ${response.body}");
        _showSnackBar("Failed to Submit", backgroundColor: Colors.red);
      }
    } catch (e) {
      debugPrint("Error executing database submit bridge: $e");
    }
  }

  Future<void> _fetchExperts() async {
    try {
      final response = await http.get(Uri.parse("${API.baseUrl}/experts"));

      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() {
          _experts = jsonDecode(response.body);
          _isLoadingExperts = false;
        });
      } else {
        debugPrint("Failed to load experts: ${response.statusCode}");
        setState(() => _isLoadingExperts = false);
      }
    } catch (e) {
      debugPrint("Error fetching expert list: $e");
      if (mounted) setState(() => _isLoadingExperts = false);
    }
  }

  Future<void> _openExpertChat(Map<String, dynamic> expert) async {
    final userId = await storage.read(key: 'user_id');
    if (userId == null) {
      return;
    }

    try {
      final response = await http.post(
        Uri.parse("${API.baseUrl}/chat-rooms"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "student_id": userId,
          "expert_id": expert['id'].toString(),
          "file_url": _uploadedFileUrl,
        }),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final roomData = jsonDecode(response.body);
        final String realRoomId = roomData['room_id'];

        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatScreen(
                roomId: realRoomId,
                expertName: expert['name'] ?? "Expert Mentor",
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint("Error initiating chat room: $e");
    }
  }

  Widget _buildUploadCard() {
    return Card(
      elevation: 0,
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: AppColors.mainRed, width: 0.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Submit your CV for Review!",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.mainRed,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "Upload your resume in PDF format. An expert will review your profile and give you feedback and critique.",
              style: TextStyle(color: AppColors.textMuted, fontSize: 14),
            ),
            const SizedBox(height: 16),
            if (_selectedFile != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.bgBlue,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.picture_as_pdf, color: AppColors.mainRed),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _selectedFile!.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Text(
                      "${(_selectedFile!.size / (1024 * 1024)).toStringAsFixed(2)} MB",
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            _buildUploadActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadActions() {
    if (_isUploading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 10),
          child: CircularProgressIndicator(color: AppColors.mainRed),
        ),
      );
    }

    if (_uploadedFileUrl != null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.successGreen.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.successGreen),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, color: AppColors.successGreen),
            SizedBox(width: 8),
            Text(
              "CV Saved! Select an Expert Below",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    if (_selectedFile == null) {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton.icon(
          onPressed: _pickResume,
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.mainRed),
          icon: const Icon(Icons.upload_file),
          label: const Text("Select PDF Resume"),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _pickResume,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white24),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text("Change"),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _uploadResume,
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
              icon: const Icon(Icons.cloud_upload),
              label: const Text("Upload Vault"),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildExpertsSection() {
    if (_isLoadingExperts) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20.0),
          child: CircularProgressIndicator(color: AppColors.mainRed),
        ),
      );
    }

    if (_experts.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            "No experts available right now.",
            style: TextStyle(color: AppColors.textMuted),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _experts.length,
      itemBuilder: (context, index) {
        final expert = Map<String, dynamic>.from(_experts[index]);
        return _ExpertCard(
          expert: expert,
          hasUploadedCv: _uploadedFileUrl != null,
          onChatPressed: () => _openExpertChat(expert),
          onReviewRequested: () => _submitToDatabase(expert['id'].toString()),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgBlue,
      appBar: AppBar(
        backgroundColor: AppColors.bgBlue,
        elevation: 0,
        centerTitle: true,
        title: Text(
          "REDLINE ${_role.toUpperCase()}",
          style: const TextStyle(
            color: AppColors.mainRed,
            fontWeight: FontWeight.bold,
            fontSize: 18,
            letterSpacing: 1,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.mainRed),
            )
          : SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Hello, $_name!",
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Logged in as: $_role",
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 16,
                      ),
                    ),
                    const Divider(height: 40, color: Colors.white10),
                    if (_role == "expert") ...[
                      const Text(
                        "Active Consultations & Rooms",
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const ExpertInboxWidget(),
                    ] else ...[
                      _buildUploadCard(),
                      const SizedBox(height: 25),
                      const Text(
                        "Available Experts",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildExpertsSection(),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}

class _ExpertCard extends StatelessWidget {
  final Map<String, dynamic> expert;
  final bool hasUploadedCv;
  final VoidCallback onChatPressed;
  final VoidCallback onReviewRequested;

  const _ExpertCard({
    required this.expert,
    required this.hasUploadedCv,
    required this.onChatPressed,
    required this.onReviewRequested,
  });

  @override
  Widget build(BuildContext context) {
    final String name = (expert['name'] ?? "Anonymous Expert").toString();
    final String avatarLetter = name.isNotEmpty ? name[0].toUpperCase() : 'E';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Colors.white10, width: 0.5),
      ),
      color: AppColors.surfaceCard,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.mainRed.withValues(alpha: 0.1),
              child: Text(
                avatarLetter,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.mainRed,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    expert['current_company'] ?? "Independent Mentor",
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bgBlue,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      expert['specialization'] ?? "General Reviewer",
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.chat_bubble_outline,
                          color: hasUploadedCv
                              ? AppColors.mainRed
                              : Colors.white24,
                        ),
                        onPressed: hasUploadedCv ? onChatPressed : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 36,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: hasUploadedCv
                                  ? AppColors.mainRed
                                  : Colors.white12,
                              disabledBackgroundColor: Colors.white12,
                              foregroundColor: hasUploadedCv
                                  ? Colors.white
                                  : Colors.white38,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                            onPressed: hasUploadedCv ? onReviewRequested : null,
                            child: Text(
                              hasUploadedCv
                                  ? "Request Review"
                                  : "Upload CV First",
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
