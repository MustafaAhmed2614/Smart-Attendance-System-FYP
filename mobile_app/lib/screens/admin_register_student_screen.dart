import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../constants.dart';

class AdminRegisterStudentScreen extends StatefulWidget {
  final String adminUsername;
  final String? initialName;
  final String? initialRollNumber;
  final List<String> initialCourses;
  final bool isEditingExisting;

  const AdminRegisterStudentScreen({
    super.key,
    required this.adminUsername,
    this.initialName,
    this.initialRollNumber,
    this.initialCourses = const [],
    this.isEditingExisting = false,
  });

  @override
  State<AdminRegisterStudentScreen> createState() =>
      _AdminRegisterStudentScreenState();
}

class _AdminRegisterStudentScreenState
    extends State<AdminRegisterStudentScreen> {
  final String backendUrl = AppConfig.backendUrl;
  final ImagePicker _picker = ImagePicker();

  late final TextEditingController _nameController;
  late final TextEditingController _rollNoController;

  List<dynamic> _availableCourses = [];
  bool _isLoadingCourses = true;
  final Set<String> _selectedCourses = {};
  final Set<String> _alreadyEnrolledCourses = {};

  File? _frontImage;
  File? _leftImage;
  File? _rightImage;
  File? _upImage;
  File? _smileImage;

  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _rollNoController = TextEditingController(
      text: widget.initialRollNumber ?? '',
    );

    for (final c in widget.initialCourses) {
      final clean = c.trim();
      if (clean.isNotEmpty) {
        _selectedCourses.add(clean);
        if (widget.isEditingExisting) {
          _alreadyEnrolledCourses.add(clean);
        }
      }
    }

    _fetchCourses();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _rollNoController.dispose();
    super.dispose();
  }

  Future<void> _fetchCourses() async {
    try {
      final response = await http.get(Uri.parse('$backendUrl/admin/courses'));
      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'].toString().toLowerCase() == 'success') {
          setState(() {
            _availableCourses = data['courses'] ?? [];
            _isLoadingCourses = false;
          });
          return;
        }
      }
      setState(() => _isLoadingCourses = false);
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingCourses = false);
      }
    }
  }

  Future<void> _captureImage(String angle) async {
    final pic = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
      imageQuality: 85,
      maxWidth: 1280,
    );
    if (pic == null) return;

    final file = File(pic.path);
    final size = await file.length();
    if (!mounted) return;

    if (size == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Captured photo is empty. Please retake."),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      switch (angle) {
        case 'front':
          _frontImage = file;
          break;
        case 'left':
          _leftImage = file;
          break;
        case 'right':
          _rightImage = file;
          break;
        case 'up':
          _upImage = file;
          break;
        case 'smile':
          _smileImage = file;
          break;
      }
    });
  }

  bool get _allFiveCaptured =>
      _frontImage != null &&
      _leftImage != null &&
      _rightImage != null &&
      _upImage != null &&
      _smileImage != null;

  Future<void> _submitRegistration() async {
    final name = _nameController.text.trim();
    final rollNo = _rollNoController.text.trim();

    if (name.isEmpty || rollNo.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Student Name and Roll Number are required!"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedCourses.isEmpty && !widget.isEditingExisting) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Select at least 1 course so the student appears for that teacher.",
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (!_allFiveCaptured) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please capture all 5 face angles first!"),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isUploading = true);

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$backendUrl/register'),
      );

      request.fields['admin_username'] = widget.adminUsername;
      request.fields['name'] = name;
      request.fields['roll_number'] = rollNo;
      request.fields['course_names'] = jsonEncode(_selectedCourses.toList());

      request.files.add(
        await http.MultipartFile.fromPath('front_image', _frontImage!.path),
      );
      request.files.add(
        await http.MultipartFile.fromPath('left_image', _leftImage!.path),
      );
      request.files.add(
        await http.MultipartFile.fromPath('right_image', _rightImage!.path),
      );
      request.files.add(
        await http.MultipartFile.fromPath('up_image', _upImage!.path),
      );
      request.files.add(
        await http.MultipartFile.fromPath('smile_image', _smileImage!.path),
      );

      final streamedResponse = await request.send();
      final body = await streamedResponse.stream.bytesToString();
      if (!mounted) return;

      final data = jsonDecode(body);
      final ok =
          streamedResponse.statusCode == 200 &&
          data['status'].toString().toLowerCase() == 'success';

      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              data['message'] ?? "$name registered & synced with teachers!",
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      } else {
        final errMsg =
            data['message'] ?? data['detail'] ?? "Registration failed.";
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text("Registration Failed"),
            content: Text(errMsg.toString()),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text("OK"),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Upload Error: $e"), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Widget _buildFaceTile(String title, String angle, File? image) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        tileColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: image != null ? Colors.green : Colors.grey.shade300,
          ),
        ),
        leading: image != null
            ? CircleAvatar(backgroundImage: FileImage(image))
            : CircleAvatar(
                backgroundColor: Colors.blue.withValues(alpha: 0.1),
                child: const Icon(Icons.face, color: Colors.blueAccent),
              ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          image != null ? "Captured — tap to retake" : "Tap to open camera",
          style: TextStyle(
            fontSize: 12,
            color: image != null ? Colors.green : Colors.grey,
          ),
        ),
        trailing: Icon(
          image != null ? Icons.check_circle : Icons.camera_alt,
          color: image != null ? Colors.green : Colors.grey,
        ),
        onTap: _isUploading ? null : () => _captureImage(angle),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isUploading,
      child: Scaffold(
        backgroundColor: Colors.grey[100],
        appBar: AppBar(
          title: Text(
            widget.isEditingExisting
                ? "Capture / Update Faces"
                : "Register New Student",
          ),
          backgroundColor: Colors.blueAccent,
        ),
        body: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Student Details",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: "Student Full Name",
                      prefixIcon: const Icon(Icons.person),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _rollNoController,
                    readOnly: widget.isEditingExisting,
                    decoration: InputDecoration(
                      labelText: "Roll Number (e.g. SP23-CS-001)",
                      prefixIcon: const Icon(Icons.badge),
                      filled: true,
                      fillColor: widget.isEditingExisting
                          ? Colors.grey[200]
                          : Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  const Text(
                    "Assign Courses (Teachers will see student immediately)",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: _isLoadingCourses
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : _availableCourses.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              "No courses found. Create a course first.",
                              style: TextStyle(color: Colors.grey),
                            ),
                          )
                        : Column(
                            children: _availableCourses.map((course) {
                              final courseName = (course['course_name'] ?? '')
                                  .toString()
                                  .trim();
                              final teacher =
                                  (course['teacher_username'] ?? 'Unassigned')
                                      .toString();
                              final isLocked = _alreadyEnrolledCourses.contains(
                                courseName,
                              );
                              final isChecked = _selectedCourses.contains(
                                courseName,
                              );

                              return CheckboxListTile(
                                value: isChecked,
                                activeColor: Colors.blueAccent,
                                title: Text(
                                  courseName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  isLocked
                                      ? "Already enrolled • Teacher: $teacher"
                                      : "Teacher: $teacher",
                                ),
                                onChanged: isLocked
                                    ? null
                                    : (val) {
                                        setState(() {
                                          if (val == true) {
                                            _selectedCourses.add(courseName);
                                          } else {
                                            _selectedCourses.remove(courseName);
                                          }
                                        });
                                      },
                              );
                            }).toList(),
                          ),
                  ),

                  const SizedBox(height: 20),
                  const Text(
                    "Capture All 5 Face Angles (Rear Camera)",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  _buildFaceTile("1. Front Face", "front", _frontImage),
                  _buildFaceTile("2. Left Profile", "left", _leftImage),
                  _buildFaceTile("3. Right Profile", "right", _rightImage),
                  _buildFaceTile("4. Look Slightly Up", "up", _upImage),
                  _buildFaceTile("5. Random / Smile", "smile", _smileImage),

                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isUploading ? null : _submitRegistration,
                      icon: const Icon(Icons.cloud_upload, color: Colors.white),
                      label: Text(
                        widget.isEditingExisting
                            ? "Save 5 Faces & Sync"
                            : "Register & Enroll Student",
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),

            if (_isUploading)
              Container(
                color: Colors.black.withValues(alpha: 0.6),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Colors.white),
                      SizedBox(height: 16),
                      Text(
                        "Uploading 5 images & training AI...\nPlease wait, do not close the app.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}