import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../constants.dart';
import 'login_screen.dart';
import 'admin_register_student_screen.dart';

class AdminDashboard extends StatefulWidget {
  final String adminUsername;

  const AdminDashboard({super.key, required this.adminUsername});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final String backendUrl = AppConfig.backendUrl;
  final TextEditingController _searchController = TextEditingController();

  List<dynamic> allStudents = [];
  List<dynamic> allCourses = [];
  bool isLoading = true;
  String searchQuery = '';

  @override
  void initState() {
    super.initState();
    fetchDashboardData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> fetchDashboardData() async {
    try {
      final results = await Future.wait([
        http.get(Uri.parse('$backendUrl/admin/all-students-info/')),
        http.get(Uri.parse('$backendUrl/admin/courses')),
      ]);

      if (!mounted) return;

      List<dynamic> loadedStudents = allStudents;
      List<dynamic> loadedCourses = allCourses;

      if (results[0].statusCode == 200) {
        final data = jsonDecode(results[0].body);
        if (data['status'].toString().toLowerCase() == 'success') {
          loadedStudents = data['data'] ?? [];
        }
      }

      if (results[1].statusCode == 200) {
        final data = jsonDecode(results[1].body);
        if (data['status'].toString().toLowerCase() == 'success') {
          loadedCourses = data['courses'] ?? [];
        }
      }

      setState(() {
        allStudents = loadedStudents;
        allCourses = loadedCourses;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error loading data: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _openRegistrationScreen({
    String? initialName,
    String? initialRollNumber,
    List<String> initialCourses = const [],
    bool isEditingExisting = false,
  }) async {
    final registered = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AdminRegisterStudentScreen(
          adminUsername: widget.adminUsername,
          initialName: initialName,
          initialRollNumber: initialRollNumber,
          initialCourses: initialCourses,
          isEditingExisting: isEditingExisting,
        ),
      ),
    );

    if (registered == true && mounted) {
      fetchDashboardData();
    }
  }

  Future<void> _showEnrollCourseDialog(dynamic student) async {
    final enrollments = (student['enrollments'] as List<dynamic>? ?? []);
    final alreadyEnrolled = enrollments
        .map((e) => (e['course_name'] ?? '').toString().trim())
        .toSet();

    final availableCourses = allCourses
        .map((c) => (c['course_name'] ?? '').toString().trim())
        .where((c) => c.isNotEmpty && !alreadyEnrolled.contains(c))
        .toList();

    if (availableCourses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("No more available courses to enroll."),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    String selectedCourse = availableCourses.first;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          title: Text("Enroll ${student['name']}"),
          content: DropdownButtonFormField<String>(
            value: selectedCourse,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: "Select Course",
              border: OutlineInputBorder(),
            ),
            items: availableCourses
                .map(
                  (c) => DropdownMenuItem<String>(value: c, child: Text(c)),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) {
                setDialogState(() => selectedCourse = val);
              }
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);
                await _enrollExistingStudent(
                  student['name'].toString(),
                  student['roll_number'].toString(),
                  selectedCourse,
                );
              },
              child: const Text(
                "Enroll",
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _enrollExistingStudent(
    String name,
    String rollNumber,
    String courseName,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$backendUrl/admin/add-student/'),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "name": name,
          "roll_number": rollNumber,
          "course_name": courseName,
          "admin_username": widget.adminUsername,
        }),
      );

      if (!mounted) return;
      final data = jsonDecode(response.body);
      final ok =
          response.statusCode == 200 &&
          data['status'].toString().toLowerCase() == 'success';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            data['message'] ?? data['detail'] ?? (ok ? "Enrolled!" : "Failed"),
          ),
          backgroundColor: ok ? Colors.green : Colors.red,
        ),
      );

      if (ok) {
        fetchDashboardData();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Widget _buildStatCard(String title, String count, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(height: 4),
            Text(
              count,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingStudents = allStudents.where((s) {
      final status = (s['face_status'] ?? 'Pending').toString().toLowerCase();
      return status == 'pending';
    }).toList();

    final registeredCount = allStudents.length - pendingStudents.length;

    final filteredStudents = allStudents.where((s) {
      if (searchQuery.isEmpty) return true;
      final q = searchQuery.toLowerCase();
      final name = (s['name'] ?? '').toString().toLowerCase();
      final roll = (s['roll_number'] ?? '').toString().toLowerCase();
      return name.contains(q) || roll.contains(q);
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.grey[100],
        appBar: AppBar(
          title: const Text(
            'Admin Panel',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: Colors.blueAccent,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: fetchDashboardData,
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              decoration: const BoxDecoration(
                color: Colors.blueAccent,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(22),
                  bottomRight: Radius.circular(22),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Admin: ${widget.adminUsername}",
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildStatCard(
                        "Total",
                        "${allStudents.length}",
                        Icons.people,
                      ),
                      const SizedBox(width: 8),
                      _buildStatCard(
                        "Registered",
                        "$registeredCount",
                        Icons.verified_user,
                      ),
                      const SizedBox(width: 8),
                      _buildStatCard(
                        "Pending",
                        "${pendingStudents.length}",
                        Icons.pending_actions,
                      ),
                      const SizedBox(width: 8),
                      _buildStatCard(
                        "Courses",
                        "${allCourses.length}",
                        Icons.class_,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              color: Colors.white,
              child: TabBar(
                labelColor: Colors.blueAccent,
                unselectedLabelColor: Colors.grey,
                indicatorColor: Colors.blueAccent,
                tabs: [
                  Tab(
                    icon: const Icon(Icons.face_retouching_natural),
                    text: "Pending (${pendingStudents.length})",
                  ),
                  Tab(
                    icon: const Icon(Icons.groups),
                    text: "All Students (${allStudents.length})",
                  ),
                ],
              ),
            ),
            Expanded(
              child: isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      children: [
                        // Tab 1: Pending Students
                        RefreshIndicator(
                          onRefresh: fetchDashboardData,
                          child: pendingStudents.isEmpty
                              ? ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  children: const [
                                    SizedBox(height: 100),
                                    Icon(
                                      Icons.check_circle_outline,
                                      size: 70,
                                      color: Colors.green,
                                    ),
                                    SizedBox(height: 12),
                                    Center(
                                      child: Text(
                                        "No pending face registrations!",
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.all(12),
                                  itemCount: pendingStudents.length,
                                  itemBuilder: (context, index) {
                                    final student = pendingStudents[index];
                                    final enrolledCourses =
                                        (student['enrollments']
                                                    as List<dynamic>? ??
                                                [])
                                            .map(
                                              (e) => (e['course_name'] ?? '')
                                                  .toString()
                                                  .trim(),
                                            )
                                            .where((c) => c.isNotEmpty)
                                            .toList();

                                    return Card(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: ListTile(
                                        leading: CircleAvatar(
                                          backgroundColor: Colors.orange
                                              .withValues(alpha: 0.15),
                                          child: const Icon(
                                            Icons.person_outline,
                                            color: Colors.orange,
                                          ),
                                        ),
                                        title: Text(
                                          student['name'] ?? '',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        subtitle: Text(
                                          "Roll: ${student['roll_number']}\nCourses: ${enrolledCourses.isEmpty ? 'None' : enrolledCourses.join(', ')}",
                                        ),
                                        isThreeLine: true,
                                        trailing: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.green,
                                          ),
                                          onPressed: () =>
                                              _openRegistrationScreen(
                                                initialName:
                                                    student['name']?.toString(),
                                                initialRollNumber:
                                                    student['roll_number']
                                                        ?.toString(),
                                                initialCourses: enrolledCourses,
                                                isEditingExisting: true,
                                              ),
                                          child: const Text(
                                            "Scan 5 Faces",
                                            style: TextStyle(
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),

                        // Tab 2: All Students (Search + Enroll + Re-scan)
                        Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                              child: TextField(
                                controller: _searchController,
                                onChanged: (val) =>
                                    setState(() => searchQuery = val.trim()),
                                decoration: InputDecoration(
                                  hintText: "Search by name or roll number...",
                                  prefixIcon: const Icon(Icons.search),
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 0,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: RefreshIndicator(
                                onRefresh: fetchDashboardData,
                                child: filteredStudents.isEmpty
                                    ? ListView(
                                        physics:
                                            const AlwaysScrollableScrollPhysics(),
                                        children: const [
                                          SizedBox(height: 80),
                                          Center(
                                            child: Text(
                                              "No students found.",
                                              style: TextStyle(
                                                color: Colors.grey,
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                    : ListView.builder(
                                        padding: const EdgeInsets.all(12),
                                        itemCount: filteredStudents.length,
                                        itemBuilder: (context, index) {
                                          final student =
                                              filteredStudents[index];
                                          final enrollments =
                                              (student['enrollments']
                                                  as List<dynamic>? ??
                                              []);
                                          final courseNames = enrollments
                                              .map(
                                                (e) => (e['course_name'] ?? '')
                                                    .toString()
                                                    .trim(),
                                              )
                                              .where((c) => c.isNotEmpty)
                                              .toList();
                                          final faceStatus =
                                              (student['face_status'] ??
                                                      'Pending')
                                                  .toString();
                                          final isPending =
                                              faceStatus.toLowerCase() ==
                                              'pending';

                                          return Card(
                                            margin: const EdgeInsets.only(
                                              bottom: 8,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: ExpansionTile(
                                              leading: CircleAvatar(
                                                backgroundColor:
                                                    (isPending
                                                            ? Colors.orange
                                                            : Colors.green)
                                                        .withValues(
                                                          alpha: 0.15,
                                                        ),
                                                child: Icon(
                                                  isPending
                                                      ? Icons.warning_amber
                                                      : Icons.check_circle,
                                                  color: isPending
                                                      ? Colors.orange
                                                      : Colors.green,
                                                ),
                                              ),
                                              title: Text(
                                                student['name'] ?? '',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              subtitle: Text(
                                                "Roll: ${student['roll_number']}  •  $faceStatus",
                                              ),
                                              children: [
                                                const Divider(height: 1),
                                                if (enrollments.isEmpty)
                                                  const Padding(
                                                    padding: EdgeInsets.all(12),
                                                    child: Text(
                                                      "Not enrolled in any course yet.",
                                                      style: TextStyle(
                                                        color: Colors.redAccent,
                                                      ),
                                                    ),
                                                  )
                                                else
                                                  ...enrollments.map(
                                                    (c) => ListTile(
                                                      dense: true,
                                                      leading: const Icon(
                                                        Icons.menu_book,
                                                        color:
                                                            Colors.blueAccent,
                                                        size: 18,
                                                      ),
                                                      title: Text(
                                                        (c['course_name'] ?? '')
                                                            .toString(),
                                                      ),
                                                      subtitle: Text(
                                                        "Teacher: ${c['teacher'] ?? 'Unassigned'}",
                                                      ),
                                                    ),
                                                  ),
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.fromLTRB(
                                                        12,
                                                        4,
                                                        12,
                                                        12,
                                                      ),
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child:
                                                            OutlinedButton.icon(
                                                              onPressed: () =>
                                                                  _showEnrollCourseDialog(
                                                                    student,
                                                                  ),
                                                              icon: const Icon(
                                                                Icons
                                                                    .add_circle_outline,
                                                                size: 18,
                                                              ),
                                                              label: const Text(
                                                                "Add Course",
                                                              ),
                                                            ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child:
                                                            ElevatedButton.icon(
                                                              style: ElevatedButton.styleFrom(
                                                                backgroundColor:
                                                                    Colors
                                                                        .green,
                                                              ),
                                                              onPressed: () =>
                                                                  _openRegistrationScreen(
                                                                    initialName:
                                                                        student['name']
                                                                            ?.toString(),
                                                                    initialRollNumber:
                                                                        student['roll_number']
                                                                            ?.toString(),
                                                                    initialCourses:
                                                                        courseNames,
                                                                    isEditingExisting:
                                                                        true,
                                                                  ),
                                                              icon: const Icon(
                                                                Icons
                                                                    .camera_alt,
                                                                size: 18,
                                                                color: Colors
                                                                    .white,
                                                              ),
                                                              label: Text(
                                                                isPending
                                                                    ? "Scan Faces"
                                                                    : "Update Faces",
                                                                style:
                                                                    const TextStyle(
                                                                      color: Colors
                                                                          .white,
                                                                    ),
                                                              ),
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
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
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openRegistrationScreen(),
          backgroundColor: Colors.blueAccent,
          icon: const Icon(Icons.person_add, color: Colors.white),
          label: const Text(
            "Register Student",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}