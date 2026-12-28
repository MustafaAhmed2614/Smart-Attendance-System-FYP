import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import '../constants.dart';

class CourseAttendanceScreen extends StatefulWidget {
  final String courseName;
  final String teacherUsername;
  final String date;

  const CourseAttendanceScreen({
    super.key,
    required this.courseName,
    required this.teacherUsername,
    required this.date,
  });

  @override
  State<CourseAttendanceScreen> createState() => _CourseAttendanceScreenState();
}

class _CourseAttendanceScreenState extends State<CourseAttendanceScreen> {
  final String backendUrl = AppConfig.backendUrl;

  List<dynamic> todayAttendanceList = [];
  bool isLoadingAttendance = true;
  String todayDate = "";
  bool isScanning = false;

  @override
  void initState() {
    super.initState();
    todayDate = widget.date;
    fetchTodayAttendance();
  }

  Future<void> fetchTodayAttendance() async {
    try {
      final response = await http.get(
        Uri.parse(
          '$backendUrl/attendance-by-date/${Uri.encodeComponent(widget.courseName)}/${widget.date}',
        ),
      );
      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'Success') {
          setState(() {
            todayAttendanceList = data['attendance_list'] ?? [];
            todayDate = (data['date'] ?? widget.date).toString();
            isLoadingAttendance = false;
          });
          return;
        }
      }
      setState(() => isLoadingAttendance = false);
    } catch (e) {
      if (mounted) {
        setState(() => isLoadingAttendance = false);
      }
    }
  }

  Future<void> toggleManualAttendance(
    String rollNumber,
    String currentStatus,
  ) async {
    final newStatus = currentStatus == "Present" ? "Absent" : "Present";

    setState(() {
      for (final student in todayAttendanceList) {
        if (student['roll_number'] == rollNumber) {
          student['status'] = newStatus;
        }
      }
    });

    try {
      final response = await http.post(
        Uri.parse('$backendUrl/toggle-attendance/'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "roll_number": rollNumber,
          "course_name": widget.courseName,
          "status": newStatus,
          "date": widget.date,
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'Success') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(data['message']),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 1),
            ),
          );
          return;
        }
      }
      fetchTodayAttendance();
    } catch (_) {
      if (mounted) {
        fetchTodayAttendance();
      }
    }
  }

  Future<void> markAttendance() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
      imageQuality: 100,
      maxWidth: 1920,
    );
    if (image == null) return;

    setState(() => isScanning = true);

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$backendUrl/detect-attendance/'),
      );
      request.fields['course_name'] = widget.courseName;
      request.files.add(await http.MultipartFile.fromPath('file', image.path));

      final response = await request.send();
      final responseData = await response.stream.bytesToString();
      if (!mounted) return;

      final data = jsonDecode(responseData);
      setState(() => isScanning = false);

      if (response.statusCode == 200 && data['status'] == 'Success') {
        final List<dynamic> recognizedStudents =
            data['recognized_students'] ?? [];
        Uint8List? annotatedImageBytes;
        if (data['image'] != null) {
          annotatedImageBytes = base64Decode(data['image']);
        }

        if (recognizedStudents.isNotEmpty) {
          final count = recognizedStudents.length;
          final namesList = recognizedStudents.join('\n• ');

          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              title: Text(
                "$count Students Marked!",
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.green,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (annotatedImageBytes != null)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.memory(
                          annotatedImageBytes,
                          fit: BoxFit.cover,
                        ),
                      ),
                    const SizedBox(height: 15),
                    Text(
                      "Successfully marked present:\n\n• $namesList",
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
              actions: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        fetchTodayAttendance();
                        markAttendance();
                      },
                      icon: const Icon(
                        Icons.camera_alt,
                        color: Colors.blueAccent,
                      ),
                      label: const Text(
                        "Scan More",
                        style: TextStyle(
                          color: Colors.blueAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        fetchTodayAttendance();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                      child: const Text(
                        "Finish",
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        } else {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              icon: const Icon(Icons.error, color: Colors.red, size: 60),
              title: const Text(
                "No Faces Recognized",
                textAlign: TextAlign.center,
              ),
              content: const Text(
                "The AI could not recognize any registered students.",
              ),
              actions: [
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Try Again"),
                  ),
                ),
              ],
            ),
          );
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Error: ${data['message']}"),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isScanning = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildStatColumn(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.grey,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalStudents = todayAttendanceList.length;
    final presentCount = todayAttendanceList
        .where((student) => student['status'] == "Present")
        .length;
    final absentCount = totalStudents - presentCount;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.courseName),
        backgroundColor: Colors.blueAccent,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: fetchTodayAttendance,
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(15),
            width: double.infinity,
            color: Colors.blue[50],
            child: ElevatedButton.icon(
              onPressed: isScanning ? null : markAttendance,
              icon: isScanning
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.camera_alt, color: Colors.white),
              label: Text(
                isScanning
                    ? "Scanning Faces... Please wait"
                    : "Scan Class for Attendance",
                style: const TextStyle(fontSize: 16, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 15),
                backgroundColor: isScanning ? Colors.grey : Colors.blueAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Today's Roster",
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  todayDate,
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          if (!isLoadingAttendance && todayAttendanceList.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 15),
              margin: const EdgeInsets.fromLTRB(15, 10, 15, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withValues(alpha: 0.15),
                    spreadRadius: 2,
                    blurRadius: 5,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatColumn("Total", totalStudents, Colors.blueAccent),
                  Container(height: 40, width: 1, color: Colors.grey[300]),
                  _buildStatColumn("Present", presentCount, Colors.green),
                  Container(height: 40, width: 1, color: Colors.grey[300]),
                  _buildStatColumn("Absent", absentCount, Colors.redAccent),
                ],
              ),
            ),

          Expanded(
            child: isLoadingAttendance
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: fetchTodayAttendance,
                    child: todayAttendanceList.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 100),
                              Icon(
                                Icons.group_off,
                                size: 60,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 10),
                              const Center(
                                child: Text(
                                  "No registered students enrolled yet.\nAsk Admin to register students.\n(Pull down to refresh)",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: todayAttendanceList.length,
                            itemBuilder: (context, index) {
                              final student = todayAttendanceList[index];
                              final isPresent = student['status'] == "Present";

                              return Card(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                shape: RoundedRectangleBorder(
                                  side: BorderSide(
                                    color: isPresent
                                        ? Colors.green.shade200
                                        : Colors.red.shade200,
                                    width: 1,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: isPresent
                                        ? Colors.green[100]
                                        : Colors.red[100],
                                    child: Icon(
                                      isPresent ? Icons.check : Icons.close,
                                      color: isPresent
                                          ? Colors.green[800]
                                          : Colors.red[800],
                                    ),
                                  ),
                                  title: Text(
                                    student['name'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    "Roll No: ${student['roll_number']}",
                                  ),
                                  trailing: GestureDetector(
                                    onTap: () {
                                      toggleManualAttendance(
                                        student['roll_number'],
                                        student['status'],
                                      );
                                    },
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 300,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isPresent
                                            ? Colors.green
                                            : Colors.red,
                                        borderRadius: BorderRadius.circular(20),
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                (isPresent
                                                        ? Colors.green
                                                        : Colors.red)
                                                    .withValues(alpha: 0.3),
                                            blurRadius: 4,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            student['status'],
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          const Icon(
                                            Icons.touch_app,
                                            color: Colors.white,
                                            size: 15,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}